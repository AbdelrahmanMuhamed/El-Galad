import 'dart:convert';

import '../data/match_repository.dart';
import '../domain/match_state.dart';
import '../domain/models.dart';

/// صيغة ملف النسخة الاحتياطية. الرقم بيتغير لو الشكل اتغير،
/// عشان نسخة قديمة ما تتقريش غلط.
const int kBackupFormatVersion = 1;
const String kBackupMagic = 'el-galad-backup';

/// نتيجة فحص ملف مسترجع.
sealed class BackupParseResult {
  const BackupParseResult();
}

class BackupValid extends BackupParseResult {
  const BackupValid(this.matches);
  final List<BackupMatch> matches;
}

/// ملف بايظ أو متلعوب فيه — بيترفض من غير ما يكسر التطبيق.
class BackupInvalid extends BackupParseResult {
  const BackupInvalid(this.reason);
  final String reason;
}

/// ماتش جوه ملف النسخة الاحتياطية.
class BackupMatch {
  const BackupMatch({
    required this.state,
    required this.startedAt,
    required this.finishedAt,
  });

  final MatchState state;
  final DateTime startedAt;
  final DateTime? finishedAt;
}

abstract final class BackupService {
  /// بيصدّر كل النتايج في ملف JSON نصّي.
  static String export(List<MatchRecord> matches, {DateTime? now}) {
    return const JsonEncoder.withIndent('  ').convert({
      'magic': kBackupMagic,
      'version': kBackupFormatVersion,
      'exportedAt': (now ?? DateTime.now()).toIso8601String(),
      'matches': [
        for (final m in matches)
          {
            'teamA': m.teamA,
            'teamB': m.teamB,
            'winTarget': m.state.winTarget,
            'startedAt': m.startedAt.toIso8601String(),
            'finishedAt': m.finishedAt?.toIso8601String(),
            'rounds': m.state.rounds.map((r) => r.toJson()).toList(),
          },
      ],
    });
  }

  /// بيفحص الملف المسترجع بالكامل قبل ما يقبله.
  /// أي حاجة غلط بترجع [BackupInvalid] برسالة واضحة — من غير ما يترمي استثناء.
  static BackupParseResult parse(String raw) {
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return const BackupInvalid('الملف مش بصيغة صحيحة.');
    }

    if (decoded is! Map<String, Object?>) {
      return const BackupInvalid('الملف مش ملف نسخة احتياطية.');
    }
    if (decoded['magic'] != kBackupMagic) {
      return const BackupInvalid('الملف ده مش بتاع «جلاد الجلادين».');
    }
    final version = decoded['version'];
    if (version is! int) {
      return const BackupInvalid('نسخة الملف مش معروفة.');
    }
    if (version > kBackupFormatVersion) {
      return const BackupInvalid('الملف من نسخة أحدث من التطبيق — حدّث التطبيق الأول.');
    }

    final rawMatches = decoded['matches'];
    if (rawMatches is! List) {
      return const BackupInvalid('مفيش ماتشات في الملف.');
    }

    final out = <BackupMatch>[];
    for (var i = 0; i < rawMatches.length; i++) {
      final parsed = _parseMatch(rawMatches[i], i);
      if (parsed is BackupInvalid) return parsed;
      out.add((parsed as _ParsedMatch).match);
    }
    return BackupValid(out);
  }

  static Object _parseMatch(Object? raw, int index) {
    String bad(String why) => 'ماتش رقم ${index + 1}: $why';

    if (raw is! Map<String, Object?>) {
      return BackupInvalid(bad('الشكل غلط.'));
    }
    final teamA = raw['teamA'];
    final teamB = raw['teamB'];
    if (teamA is! String || teamA.trim().isEmpty ||
        teamB is! String || teamB.trim().isEmpty) {
      return BackupInvalid(bad('أسماء الفرق ناقصة.'));
    }
    if (teamA.length > kMaxTeamNameLength || teamB.length > kMaxTeamNameLength) {
      return BackupInvalid(bad('اسم فريق أطول من الحد.'));
    }

    final winTarget = raw['winTarget'];
    if (winTarget is! int || winTarget <= 0) {
      return BackupInvalid(bad('حد المكسب غلط.'));
    }

    final startedAt = DateTime.tryParse((raw['startedAt'] as String?) ?? '');
    if (startedAt == null) return BackupInvalid(bad('تاريخ البداية غلط.'));

    DateTime? finishedAt;
    final rawFinished = raw['finishedAt'];
    if (rawFinished != null) {
      if (rawFinished is! String) return BackupInvalid(bad('تاريخ النهاية غلط.'));
      finishedAt = DateTime.tryParse(rawFinished);
      if (finishedAt == null) return BackupInvalid(bad('تاريخ النهاية غلط.'));
    }

    final rawRounds = raw['rounds'];
    if (rawRounds is! List) return BackupInvalid(bad('الأدوار ناقصة.'));

    final rounds = <Round>[];
    for (final r in rawRounds) {
      if (r is! Map<String, Object?>) return BackupInvalid(bad('دور بشكل غلط.'));
      final side = r['winner'];
      final points = r['points'];
      if (side is! String || !TeamSide.values.any((s) => s.name == side)) {
        return BackupInvalid(bad('فريق الدور غير معروف.'));
      }
      if (points is! int || !MatchState.validatePoints(points).isValid) {
        return BackupInvalid(bad('نقاط الدور غلط.'));
      }
      rounds.add(Round(winner: TeamSide.values.byName(side), points: points));
    }

    return _ParsedMatch(BackupMatch(
      state: MatchState(
        teamA: teamA.trim(),
        teamB: teamB.trim(),
        winTarget: winTarget,
        startedAt: startedAt,
        rounds: rounds,
      ),
      startedAt: startedAt,
      finishedAt: finishedAt,
    ));
  }
}

class _ParsedMatch {
  const _ParsedMatch(this.match);
  final BackupMatch match;
}
