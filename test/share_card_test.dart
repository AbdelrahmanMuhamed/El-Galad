import 'package:el_galad/data/match_repository.dart';
import 'package:el_galad/domain/match_state.dart';
import 'package:el_galad/domain/models.dart';
import 'package:el_galad/domain/weekly_report.dart';
import 'package:el_galad/theme.dart';
import 'package:el_galad/ui/screens/share_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// الكروت بتتصوّر على 1080×1350، بس بتتبني هنا على مقاسات مختلفة كمان:
/// أي تجاوز في التخطيط (overflow) بيرمي استثناء في الاختبار، فالمقاسات الثابتة
/// اللي بتكسر الكارت بتتمسك هنا بدل ما تطلع صورة مقطوعة للمستخدم.
const _sizes = [
  Size(1080, 1350), // المقاس الحقيقي
  Size(540, 675), // النص
  Size(1080, 1080), // مربع
  Size(800, 1400), // أطول وأضيق
];

Future<void> pumpCard(WidgetTester tester, Widget card, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: SizedBox.fromSize(size: size, child: card),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  const match = MatchState(
    teamA: 'الحيتان',
    teamB: 'الأسود',
    rounds: [
      Round(winner: TeamSide.a, points: 100),
      Round(winner: TeamSide.b, points: 40),
      Round(winner: TeamSide.a, points: 51),
    ],
  );

  group('كارت الماتش', () {
    testWidgets('بيتبني على كل المقاسات من غير تجاوز', (tester) async {
      for (final size in _sizes) {
        await pumpCard(
          tester,
          matchCardForTest(match, 'تم الجلد بنجاح، والحساب على الخسران.'),
          size,
        );
        expect(tester.takeException(), isNull, reason: '$size');
      }
    });

    testWidgets('بيعرض الكسبان والنتيجة والجملة', (tester) async {
      await pumpCard(
        tester,
        matchCardForTest(match, 'الكرباج لسه سخن.. حد تاني عاوز؟'),
        _sizes.first,
      );
      expect(find.text('جلاد الجلادين'), findsOneWidget);
      expect(find.text('الحيتان  151   —   40  الأسود'), findsOneWidget);
      expect(find.text('الكرباج لسه سخن.. حد تاني عاوز؟'), findsOneWidget);
    });

    testWidgets('أطول اسم مسموح بيه ما يكسرش الكارت', (tester) async {
      final long = 'ا' * kMaxTeamNameLength;
      for (final size in _sizes) {
        await pumpCard(
          tester,
          matchCardForTest(
            MatchState(
              teamA: long,
              teamB: long.replaceAll('ا', 'ب'),
              rounds: const [Round(winner: TeamSide.a, points: 151)],
            ),
            'جملة طويلة شوية عشان نتأكد إن النص الكتير ما بيكسرش الكارت أبدًا.',
          ),
          size,
        );
        expect(tester.takeException(), isNull, reason: '$size');
      }
    });
  });

  group('كارت التقرير الأسبوعي', () {
    WeeklyReport reportWith(int teams) {
      final matches = <MatchRecord>[];
      for (var i = 0; i < teams; i++) {
        final state = MatchState(
          teamA: 'فريق رقم $i',
          teamB: 'فريق رقم ${i + 1}',
          rounds: const [Round(winner: TeamSide.a, points: 151)],
        );
        matches.add(
          MatchRecord(
            id: i,
            teamA: state.teamA,
            teamB: state.teamB,
            state: state,
            startedAt: DateTime(2026, 12, 14),
            finishedAt: DateTime(2026, 12, 14, 1),
            winner: TeamSide.a,
          ),
        );
      }
      return buildWeeklyReport(
        matches: matches,
        weekStart: DateTime(2026, 12, 12),
      );
    }

    testWidgets('بيتبني فاضي ومليان على كل المقاسات', (tester) async {
      for (final teams in [0, 2, 8, 20]) {
        for (final size in _sizes) {
          await pumpCard(tester, reportCardForTest(reportWith(teams)), size);
          expect(tester.takeException(), isNull,
              reason: '$teams فريق على $size');
        }
      }
    });

    testWidgets('بيعرض الألقاب والترتيب', (tester) async {
      await pumpCard(tester, reportCardForTest(reportWith(3)), _sizes.first);

      expect(find.text('تقرير الأسبوع'), findsOneWidget);
      expect(find.text('من 12 ديسمبر 2026 لـ 18 ديسمبر 2026'), findsOneWidget);
      expect(find.textContaining('جلاد الأسبوع:'), findsOneWidget);
      expect(find.textContaining('زبون الكرباج:'), findsOneWidget);
    });
  });
}
