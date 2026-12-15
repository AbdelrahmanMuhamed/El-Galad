import 'package:meta/meta.dart';

import '../data/match_repository.dart';
import 'models.dart';

/// إحصائيات فريق واحد خلال الأسبوع.
@immutable
class TeamStanding {
  const TeamStanding({
    required this.name,
    required this.matches,
    required this.wins,
    required this.losses,
    required this.pointsFor,
    required this.pointsAgainst,
  });

  final String name;
  final int matches;
  final int wins;
  final int losses;
  final int pointsFor;
  final int pointsAgainst;

  /// فرق النقاط — بيفصل التعادل في الترتيب.
  int get pointsDiff => pointsFor - pointsAgainst;
}

/// تقرير أسبوع واحد، من السبت للجمعة.
@immutable
class WeeklyReport {
  const WeeklyReport({
    required this.weekStart,
    required this.weekEnd,
    required this.standings,
    required this.matchCount,
  });

  /// بداية الأسبوع: السبت الساعة 12 بالليل.
  final DateTime weekStart;

  /// نهايته: السبت اللي بعده (مش داخل في الحساب).
  final DateTime weekEnd;

  final List<TeamStanding> standings;
  final int matchCount;

  bool get isEmpty => matchCount == 0;

  /// «جلاد الأسبوع» — الأول في الترتيب.
  TeamStanding? get champion => standings.isEmpty ? null : standings.first;

  /// «زبون الكرباج» — الأخير. بيرجع null لو فيه فريق واحد بس،
  /// عشان ما نديش اللقبين لنفس الفريق.
  TeamStanding? get punchingBag =>
      standings.length < 2 ? null : standings.last;
}

/// بيحسب بداية أسبوع التقرير (أقرب سبت فات أو النهارده لو سبت) الساعة 12 بالليل.
DateTime weekStartFor(DateTime moment) {
  final day = DateTime(moment.year, moment.month, moment.day);
  // DateTime.saturday == 6
  final daysSinceSaturday = (day.weekday - DateTime.saturday + 7) % 7;
  return day.subtract(Duration(days: daysSinceSaturday));
}

/// بيبني التقرير من ماتشات خلصت في الفترة.
/// الترتيب: عدد مرات الفوز الأول، وعند التساوي الأعلى في فرق النقاط،
/// وبعدين الأكتر نقاطًا، وآخر حاجة الاسم عشان الترتيب يبقى ثابت.
WeeklyReport buildWeeklyReport({
  required List<MatchRecord> matches,
  required DateTime weekStart,
}) {
  final weekEnd = weekStart.add(const Duration(days: 7));

  final stats = <String, _Mutable>{};
  _Mutable entry(String name) =>
      stats.putIfAbsent(normalizeTeamName(name), () => _Mutable(name));

  for (final m in matches) {
    final winner = m.winner;
    if (winner == null) continue;

    final winnerName = m.state.nameOf(winner);
    final loserName = m.state.nameOf(winner.other);
    final winnerPoints = m.state.totalOf(winner);
    final loserPoints = m.state.totalOf(winner.other);

    entry(winnerName)
      ..matches += 1
      ..wins += 1
      ..pointsFor += winnerPoints
      ..pointsAgainst += loserPoints;

    entry(loserName)
      ..matches += 1
      ..losses += 1
      ..pointsFor += loserPoints
      ..pointsAgainst += winnerPoints;
  }

  final standings = stats.values
      .map((m) => TeamStanding(
            name: m.name,
            matches: m.matches,
            wins: m.wins,
            losses: m.losses,
            pointsFor: m.pointsFor,
            pointsAgainst: m.pointsAgainst,
          ))
      .toList()
    ..sort((a, b) {
      final byWins = b.wins.compareTo(a.wins);
      if (byWins != 0) return byWins;
      final byDiff = b.pointsDiff.compareTo(a.pointsDiff);
      if (byDiff != 0) return byDiff;
      final byPoints = b.pointsFor.compareTo(a.pointsFor);
      if (byPoints != 0) return byPoints;
      return a.name.compareTo(b.name);
    });

  return WeeklyReport(
    weekStart: weekStart,
    weekEnd: weekEnd,
    standings: standings,
    matchCount: matches.where((m) => m.winner != null).length,
  );
}

class _Mutable {
  _Mutable(this.name);
  final String name;
  int matches = 0;
  int wins = 0;
  int losses = 0;
  int pointsFor = 0;
  int pointsAgainst = 0;
}

/// أسماء الشهور بالعربي لعرض تاريخ الأسبوع.
const _months = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

String formatArabicDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

String formatWeekRange(WeeklyReport r) {
  final last = r.weekEnd.subtract(const Duration(days: 1));
  return 'من ${formatArabicDate(r.weekStart)} لـ ${formatArabicDate(last)}';
}
