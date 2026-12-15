import 'package:meta/meta.dart';

import 'models.dart';

/// حد أقصى منطقي لنقاط الدور الواحد، عشان يمسك غلطات الكتابة (1510 بدل 15).
const int kMaxRoundPoints = 999;

/// حالة ماتش كاملة. غير قابلة للتعديل: كل عملية بترجع نسخة جديدة،
/// والمجموع دايمًا محسوب من الأدوار، فمستحيل يختلف المجموع عن السجل.
@immutable
class MatchState {
  const MatchState({
    required this.teamA,
    required this.teamB,
    this.rounds = const [],
    this.winTarget = kDefaultWinTarget,
    this.id,
    this.startedAt,
  });

  final String teamA;
  final String teamB;
  final List<Round> rounds;
  final int winTarget;

  /// معرّف الماتش في قاعدة البيانات، لو كان محفوظ.
  final int? id;
  final DateTime? startedAt;

  String nameOf(TeamSide side) => side == TeamSide.a ? teamA : teamB;

  int totalOf(TeamSide side) => rounds
      .where((r) => r.winner == side)
      .fold(0, (sum, r) => sum + r.points);

  /// الباقي للفريق على حد المكسب. صفر يعني وصل أو عدّى.
  int remainingFor(TeamSide side) {
    final left = winTarget - totalOf(side);
    return left < 0 ? 0 : left;
  }

  /// نسبة التقدم من 0 لـ 1 — بيستخدمها شريط الكرباج.
  double progressOf(TeamSide side) {
    if (winTarget <= 0) return 1;
    final p = totalOf(side) / winTarget;
    return p.clamp(0.0, 1.0);
  }

  /// الفريق الكسبان، أو null لو الماتش لسه شغال.
  /// لو الاتنين عدّوا الحد (ممكن يحصل بعد تعديل دور)، الأعلى مجموعًا هو الكسبان.
  TeamSide? get winner {
    final a = totalOf(TeamSide.a);
    final b = totalOf(TeamSide.b);
    final aWon = a >= winTarget;
    final bWon = b >= winTarget;
    if (!aWon && !bWon) return null;
    if (aWon && !bWon) return TeamSide.a;
    if (bWon && !aWon) return TeamSide.b;
    if (a == b) return null; // تعادل فوق الحد: الماتش يكمل لحد ما حد يتقدم
    return a > b ? TeamSide.a : TeamSide.b;
  }

  bool get isFinished => winner != null;

  /// التسجيل بيتقفل بعد المكسب لحد ما تتراجع أو تبدأ ماتش جديد.
  bool get canRecord => !isFinished;

  TeamSide? get loser => winner?.other;

  /// «الفضيحة الكبرى»: الخسران مجموعه صفر.
  bool get isCleanSweep {
    final l = loser;
    return l != null && totalOf(l) == 0;
  }

  /// بيتحقق من رقم النقاط قبل التسجيل.
  static PointsValidation validatePoints(int? points) {
    if (points == null) return const InvalidPoints('اكتب عدد النقاط الأول.');
    if (points <= 0) return const InvalidPoints('النقاط لازم تكون أكبر من صفر.');
    if (points > kMaxRoundPoints) {
      return const InvalidPoints('الرقم كبير أوي — متأكد؟ أقصى حد $kMaxRoundPoints.');
    }
    return ValidPoints(points);
  }

  /// بيسجّل دور جديد. بيرمي [StateError] لو الماتش خلص أو الرقم غلط،
  /// فالواجهة لازم تتحقق بـ[validatePoints] و[canRecord] الأول.
  MatchState recordRound(TeamSide winner, int points) {
    if (!canRecord) {
      throw StateError('الماتش خلص — ابدأ ماتش جديد أو اتراجع عن آخر دور.');
    }
    final check = validatePoints(points);
    if (check is InvalidPoints) throw StateError(check.reason);
    return copyWith(rounds: [...rounds, Round(winner: winner, points: points)]);
  }

  /// بيتراجع عن آخر دور. لو مفيش أدوار بيرجع نفس الحالة.
  MatchState undoLastRound() {
    if (rounds.isEmpty) return this;
    return copyWith(rounds: rounds.sublist(0, rounds.length - 1));
  }

  /// بيمسح أي دور من السجل والمجموع يتحسب من جديد.
  MatchState removeRoundAt(int index) {
    _checkIndex(index);
    final next = [...rounds]..removeAt(index);
    return copyWith(rounds: next);
  }

  /// بيعدّل أي دور — الكسبان و/أو النقاط — والمجموع والفائز يتحسبوا من جديد.
  MatchState editRoundAt(int index, {TeamSide? winner, int? points}) {
    _checkIndex(index);
    if (points != null) {
      final check = validatePoints(points);
      if (check is InvalidPoints) throw StateError(check.reason);
    }
    final next = [...rounds];
    next[index] = next[index].copyWith(winner: winner, points: points);
    return copyWith(rounds: next);
  }

  void _checkIndex(int index) {
    if (index < 0 || index >= rounds.length) {
      throw RangeError.index(index, rounds, 'index', 'مفيش دور بالرقم ده.');
    }
  }

  MatchState copyWith({
    String? teamA,
    String? teamB,
    List<Round>? rounds,
    int? winTarget,
    int? id,
    DateTime? startedAt,
  }) =>
      MatchState(
        teamA: teamA ?? this.teamA,
        teamB: teamB ?? this.teamB,
        rounds: rounds ?? this.rounds,
        winTarget: winTarget ?? this.winTarget,
        id: id ?? this.id,
        startedAt: startedAt ?? this.startedAt,
      );

  Map<String, Object?> toJson() => {
        'teamA': teamA,
        'teamB': teamB,
        'winTarget': winTarget,
        'startedAt': (startedAt ?? DateTime.now()).toIso8601String(),
        'rounds': rounds.map((r) => r.toJson()).toList(),
      };

  static MatchState fromJson(Map<String, Object?> json, {int? id}) => MatchState(
        id: id,
        teamA: json['teamA'] as String,
        teamB: json['teamB'] as String,
        winTarget: (json['winTarget'] as int?) ?? kDefaultWinTarget,
        startedAt: DateTime.tryParse((json['startedAt'] as String?) ?? ''),
        rounds: ((json['rounds'] as List?) ?? const [])
            .cast<Map<String, Object?>>()
            .map(Round.fromJson)
            .toList(),
      );
}
