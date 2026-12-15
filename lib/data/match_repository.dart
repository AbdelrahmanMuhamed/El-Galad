import 'package:drift/drift.dart';

import '../domain/match_state.dart';
import '../domain/models.dart';
import '../services/backup_service.dart';
import 'database.dart';

/// ماتش خالص زي ما بيتقرا من السجل.
class MatchRecord {
  const MatchRecord({
    required this.id,
    required this.teamA,
    required this.teamB,
    required this.state,
    required this.startedAt,
    required this.finishedAt,
    required this.winner,
  });

  final int id;
  final String teamA;
  final String teamB;
  final MatchState state;
  final DateTime startedAt;
  final DateTime? finishedAt;
  final TeamSide? winner;

  int get winnerPoints => winner == null ? 0 : state.totalOf(winner!);
  int get loserPoints => winner == null ? 0 : state.totalOf(winner!.other);
}

/// بيطبّع اسم الفريق للمقارنة: مسافات زيادة، تشكيل، وصور الحروف المختلفة
/// (أ/إ/آ ← ا، ى ← ي، ة ← ه) عشان «الحيتان» و«الحِيتان » يبقوا فريق واحد.
String normalizeTeamName(String raw) {
  const diacritics = 'ًٌٍَُِّْٕٓٔـ';
  final buffer = StringBuffer();
  for (final rune in raw.trim().runes) {
    final ch = String.fromCharCode(rune);
    if (diacritics.contains(ch)) continue;
    buffer.write(switch (ch) {
      'أ' || 'إ' || 'آ' || 'ٱ' => 'ا',
      'ى' => 'ي',
      'ة' => 'ه',
      'ؤ' => 'و',
      'ئ' => 'ي',
      _ => ch,
    });
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
}

/// كل التعامل مع قاعدة البيانات بيمر من هنا.
class MatchRepository {
  MatchRepository(this.db);

  final AppDatabase db;

  // ── الفرق ────────────────────────────────────────────────────────────────

  Future<List<TeamRow>> allTeams() =>
      (db.select(db.teams)..orderBy([(t) => OrderingTerm(expression: t.name)])).get();

  /// بيرجّع الفريق الموجود بنفس الاسم المطبّع، أو بيعمل واحد جديد.
  Future<TeamRow> ensureTeam(String rawName) async {
    final name = rawName.trim();
    if (name.isEmpty) throw ArgumentError('اسم الفريق ما ينفعش يبقى فاضي.');
    if (name.length > kMaxTeamNameLength) {
      throw ArgumentError('اسم الفريق أقصاه $kMaxTeamNameLength حرف.');
    }
    final key = normalizeTeamName(name);
    final existing = await (db.select(db.teams)
          ..where((t) => t.normalized.equals(key))
          ..limit(1))
        .getSingleOrNull();
    if (existing != null) return existing;

    final id = await db.into(db.teams).insert(
          TeamsCompanion.insert(
            name: name,
            normalized: key,
            createdAt: DateTime.now(),
          ),
        );
    return (db.select(db.teams)..where((t) => t.id.equals(id))).getSingle();
  }

  // ── الماتش المفتوح ───────────────────────────────────────────────────────

  Future<MatchState?> openMatch() async {
    final row = await (db.select(db.matches)
          ..where((m) => m.finishedAt.isNull())
          ..orderBy([(m) => OrderingTerm.desc(m.startedAt)])
          ..limit(1))
        .getSingleOrNull();
    if (row == null) return null;
    return _hydrate(row);
  }

  /// بيبدأ ماتش جديد ويقفل أي ماتش مفتوح قديم (مفيش غير ماتش مفتوح واحد).
  Future<MatchState> startMatch({
    required String teamAName,
    required String teamBName,
    int winTarget = kDefaultWinTarget,
  }) async {
    final a = await ensureTeam(teamAName);
    final b = await ensureTeam(teamBName);
    if (a.id == b.id) {
      throw ArgumentError('لازم فريقين مختلفين.');
    }
    await discardOpenMatch();

    final startedAt = DateTime.now();
    final id = await db.into(db.matches).insert(
          MatchesCompanion.insert(
            teamAId: a.id,
            teamBId: b.id,
            winTarget: Value(winTarget),
            startedAt: startedAt,
          ),
        );
    return MatchState(
      id: id,
      teamA: a.name,
      teamB: b.name,
      winTarget: winTarget,
      startedAt: startedAt,
    );
  }

  /// بيحفظ حالة الماتش بالكامل — بيتنادى بعد كل تسجيل أو تراجع.
  /// بيكتب الأدوار من جديد في معاملة واحدة، فالمحفوظ دايمًا متسق مع المعروض.
  Future<void> save(MatchState state) async {
    final id = state.id;
    if (id == null) throw StateError('الماتش ده لسه ما اتحفظش.');

    await db.transaction(() async {
      await (db.delete(db.rounds)..where((r) => r.matchId.equals(id))).go();
      for (var i = 0; i < state.rounds.length; i++) {
        final r = state.rounds[i];
        await db.into(db.rounds).insert(
              RoundsCompanion.insert(
                matchId: id,
                position: i,
                winnerSide: r.winner.name,
                points: r.points,
              ),
            );
      }
      final winner = state.winner;

      // الماتش يتقفل ساعة ما يبقى له كسبان، ويترجع مفتوح لو اتراجعنا.
      // وقت النهاية بيتسجل مرة واحدة بس: لو عدّلنا دور في ماتش خالص،
      // الوقت ما يتغيرش، وإلا الماتش ممكن ينط لأسبوع تاني في التقرير.
      final existing = await (db.select(db.matches)
            ..where((m) => m.id.equals(id)))
          .getSingle();
      final finishedAt = winner == null
          ? null
          : (existing.finishedAt ?? DateTime.now());

      await (db.update(db.matches)..where((m) => m.id.equals(id))).write(
        MatchesCompanion(
          winTarget: Value(state.winTarget),
          winnerSide: Value(winner?.name),
          finishedAt: Value(finishedAt),
        ),
      );
    });
  }

  Future<void> discardOpenMatch() async {
    final row = await (db.select(db.matches)
          ..where((m) => m.finishedAt.isNull()))
        .get();
    for (final m in row) {
      await (db.delete(db.rounds)..where((r) => r.matchId.equals(m.id))).go();
      await (db.delete(db.matches)..where((x) => x.id.equals(m.id))).go();
    }
  }

  // ── السجل ────────────────────────────────────────────────────────────────

  Future<List<MatchRecord>> finishedMatches({int? limit}) async {
    final query = db.select(db.matches)
      ..where((m) => m.finishedAt.isNotNull())
      ..orderBy([(m) => OrderingTerm.desc(m.finishedAt)]);
    if (limit != null) query.limit(limit);

    final rows = await query.get();
    return Future.wait(rows.map(_toRecord));
  }

  /// ماتشات خلصت في فترة معيّنة — أساس التقرير الأسبوعي.
  Future<List<MatchRecord>> matchesBetween(DateTime from, DateTime to) async {
    final rows = await (db.select(db.matches)
          ..where((m) =>
              m.finishedAt.isNotNull() &
              m.finishedAt.isBiggerOrEqualValue(from) &
              m.finishedAt.isSmallerThanValue(to))
          ..orderBy([(m) => OrderingTerm.desc(m.finishedAt)]))
        .get();
    return Future.wait(rows.map(_toRecord));
  }

  Future<void> deleteMatch(int id) async {
    await db.transaction(() async {
      await (db.delete(db.rounds)..where((r) => r.matchId.equals(id))).go();
      await (db.delete(db.matches)..where((m) => m.id.equals(id))).go();
    });
  }

  /// بيمسح كل النتايج — بيتنادى بعد تأكيد صريح من المستخدم.
  Future<void> clearHistory() async {
    await db.transaction(() async {
      await db.delete(db.rounds).go();
      await db.delete(db.matches).go();
    });
  }

  /// بيضيف ماتشات من نسخة احتياطية للسجل، من غير ما يمسح اللي موجود.
  /// الماتش المكرر (نفس الفريقين ونفس وقت البداية) بيتسكّب.
  /// بيرجّع عدد اللي اتضاف فعلًا.
  Future<int> importMatches(List<BackupMatch> incoming) async {
    var added = 0;

    await db.transaction(() async {
      for (final item in incoming) {
        final a = await ensureTeam(item.state.teamA);
        final b = await ensureTeam(item.state.teamB);
        if (a.id == b.id) continue; // ملف فيه نفس الفريق مرتين: بنتجاهله

        final duplicate = await (db.select(db.matches)
              ..where((m) =>
                  m.teamAId.equals(a.id) &
                  m.teamBId.equals(b.id) &
                  m.startedAt.equals(item.startedAt))
              ..limit(1))
            .getSingleOrNull();
        if (duplicate != null) continue;

        final winner = item.state.winner;
        final id = await db.into(db.matches).insert(
              MatchesCompanion.insert(
                teamAId: a.id,
                teamBId: b.id,
                winTarget: Value(item.state.winTarget),
                startedAt: item.startedAt,
                // ماتش مفتوح في الملف بيترجع كماتش خالص بس لو له كسبان،
                // عشان ما نخلقش ماتشين مفتوحين في نفس الوقت.
                finishedAt: Value(
                  winner == null ? null : (item.finishedAt ?? item.startedAt),
                ),
                winnerSide: Value(winner?.name),
              ),
            );

        for (var i = 0; i < item.state.rounds.length; i++) {
          final r = item.state.rounds[i];
          await db.into(db.rounds).insert(
                RoundsCompanion.insert(
                  matchId: id,
                  position: i,
                  winnerSide: r.winner.name,
                  points: r.points,
                ),
              );
        }
        added++;
      }
    });

    return added;
  }

  /// عدد مرات فوز كل فريق على التاني — «ماتش التار».
  Future<({int aWins, int bWins})> headToHead(String teamA, String teamB) async {
    final keyA = normalizeTeamName(teamA);
    final keyB = normalizeTeamName(teamB);
    var aWins = 0;
    var bWins = 0;
    for (final m in await finishedMatches()) {
      final ka = normalizeTeamName(m.teamA);
      final kb = normalizeTeamName(m.teamB);
      final samePair = (ka == keyA && kb == keyB) || (ka == keyB && kb == keyA);
      if (!samePair || m.winner == null) continue;
      final winnerKey = normalizeTeamName(m.state.nameOf(m.winner!));
      if (winnerKey == keyA) {
        aWins++;
      } else {
        bWins++;
      }
    }
    return (aWins: aWins, bWins: bWins);
  }

  // ── مساعدات ──────────────────────────────────────────────────────────────

  Future<MatchState> _hydrate(MatchRow row) async {
    final teams = await (db.select(db.teams)
          ..where((t) => t.id.isIn([row.teamAId, row.teamBId])))
        .get();
    final byId = {for (final t in teams) t.id: t.name};
    final rounds = await (db.select(db.rounds)
          ..where((r) => r.matchId.equals(row.id))
          ..orderBy([(r) => OrderingTerm(expression: r.position)]))
        .get();

    return MatchState(
      id: row.id,
      teamA: byId[row.teamAId] ?? '؟',
      teamB: byId[row.teamBId] ?? '؟',
      winTarget: row.winTarget,
      startedAt: row.startedAt,
      rounds: [
        for (final r in rounds)
          Round(winner: TeamSide.values.byName(r.winnerSide), points: r.points),
      ],
    );
  }

  Future<MatchRecord> _toRecord(MatchRow row) async {
    final state = await _hydrate(row);
    return MatchRecord(
      id: row.id,
      teamA: state.teamA,
      teamB: state.teamB,
      state: state,
      startedAt: row.startedAt,
      finishedAt: row.finishedAt,
      winner: row.winnerSide == null
          ? null
          : TeamSide.values.byName(row.winnerSide!),
    );
  }
}
