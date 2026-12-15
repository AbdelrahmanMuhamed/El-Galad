import 'package:el_galad/data/match_repository.dart';
import 'package:el_galad/domain/match_state.dart';
import 'package:el_galad/domain/models.dart';
import 'package:el_galad/domain/weekly_report.dart';
import 'package:flutter_test/flutter_test.dart';

int _id = 0;

MatchRecord played({
  required String winner,
  required String loser,
  int winnerPoints = 151,
  int loserPoints = 0,
  DateTime? at,
}) {
  final state = MatchState(
    teamA: winner,
    teamB: loser,
    rounds: [
      Round(winner: TeamSide.a, points: winnerPoints),
      if (loserPoints > 0) Round(winner: TeamSide.b, points: loserPoints),
    ],
  );
  final when = at ?? DateTime(2026, 12, 14);
  return MatchRecord(
    id: _id++,
    teamA: winner,
    teamB: loser,
    state: state,
    startedAt: when,
    finishedAt: when,
    winner: TeamSide.a,
  );
}

void main() {
  group('بداية الأسبوع', () {
    test('الأسبوع بيبدأ السبت', () {
      // 12 ديسمبر 2026 = سبت
      expect(DateTime(2026, 12, 12).weekday, DateTime.saturday);
      expect(weekStartFor(DateTime(2026, 12, 12, 23, 59)), DateTime(2026, 12, 12));
      expect(weekStartFor(DateTime(2026, 12, 15, 10)), DateTime(2026, 12, 12));
      expect(weekStartFor(DateTime(2026, 12, 18, 23)), DateTime(2026, 12, 12),
          reason: 'الجمعة لسه في نفس الأسبوع');
      expect(weekStartFor(DateTime(2026, 12, 19)), DateTime(2026, 12, 19),
          reason: 'السبت الجديد بيبدأ تقرير جديد');
    });

    test('التقرير بيغطي 7 أيام من السبت للجمعة', () {
      final r = buildWeeklyReport(matches: const [], weekStart: DateTime(2026, 12, 12));
      expect(r.weekEnd, DateTime(2026, 12, 19));
      expect(r.weekEnd.difference(r.weekStart).inDays, 7);
      expect(r.isEmpty, isTrue);
      expect(r.champion, isNull);
      expect(r.punchingBag, isNull);
    });
  });

  group('الترتيب', () {
    test('الترتيب حسب عدد مرات الفوز', () {
      final r = buildWeeklyReport(
        weekStart: DateTime(2026, 12, 12),
        matches: [
          played(winner: 'الحيتان', loser: 'الأسود'),
          played(winner: 'الحيتان', loser: 'النمور'),
          played(winner: 'الأسود', loser: 'النمور'),
        ],
      );
      expect(r.standings.map((s) => s.name).toList(), ['الحيتان', 'الأسود', 'النمور']);
      expect(r.champion!.name, 'الحيتان');
      expect(r.champion!.wins, 2);
      expect(r.punchingBag!.name, 'النمور');
      expect(r.punchingBag!.losses, 2);
      expect(r.matchCount, 3);
    });

    test('عند تساوي مرات الفوز، الأعلى في فرق النقاط', () {
      final r = buildWeeklyReport(
        weekStart: DateTime(2026, 12, 12),
        matches: [
          played(winner: 'أ', loser: 'ج', winnerPoints: 151, loserPoints: 10),
          played(winner: 'ب', loser: 'د', winnerPoints: 151, loserPoints: 140),
        ],
      );
      expect(r.standings.first.name, 'أ', reason: 'فرق نقاطه أكبر');
      expect(r.standings.first.pointsDiff, 141);
    });

    test('إحصائيات كل فريق صح', () {
      final r = buildWeeklyReport(
        weekStart: DateTime(2026, 12, 12),
        matches: [
          played(winner: 'الحيتان', loser: 'الأسود', winnerPoints: 151, loserPoints: 100),
          played(winner: 'الأسود', loser: 'الحيتان', winnerPoints: 155, loserPoints: 60),
        ],
      );
      final whales = r.standings.firstWhere((s) => s.name == 'الحيتان');
      expect(whales.matches, 2);
      expect(whales.wins, 1);
      expect(whales.losses, 1);
      expect(whales.pointsFor, 151 + 60);
      expect(whales.pointsAgainst, 100 + 155);
      expect(whales.pointsDiff, -44);
    });

    test('نفس الفريق بكتابة مختلفة بيتحسب مرة واحدة', () {
      final r = buildWeeklyReport(
        weekStart: DateTime(2026, 12, 12),
        matches: [
          played(winner: 'الحيتان', loser: 'الأسود'),
          played(winner: ' الحِيتان ', loser: 'النمور'),
        ],
      );
      expect(r.standings.where((s) => s.name.contains('حيتان')).length, 1);
      expect(r.champion!.wins, 2);
    });

    test('فريق واحد بس: ياخد لقب الجلاد من غير زبون كرباج', () {
      final r = buildWeeklyReport(
        weekStart: DateTime(2026, 12, 12),
        matches: [played(winner: 'الحيتان', loser: 'الحيتان')],
      );
      expect(r.standings.length, 1);
      expect(r.champion, isNotNull);
      expect(r.punchingBag, isNull);
    });
  });

  test('صيغة عرض الأسبوع بالعربي', () {
    final r = buildWeeklyReport(matches: const [], weekStart: DateTime(2026, 12, 12));
    expect(formatWeekRange(r), 'من 12 ديسمبر 2026 لـ 18 ديسمبر 2026');
  });
}
