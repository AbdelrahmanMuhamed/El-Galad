import 'package:drift/native.dart';
import 'package:el_galad/data/database.dart';
import 'package:el_galad/data/match_repository.dart';
import 'package:el_galad/domain/models.dart';
import 'package:el_galad/services/settings_service.dart';
import 'package:el_galad/state/providers.dart';
import 'package:el_galad/theme.dart';
import 'package:el_galad/ui/screens/match_screen.dart';
import 'package:el_galad/ui/widgets/jallad_figure.dart';
import 'package:el_galad/ui/widgets/whip_progress.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget wrap(Widget child, {List<Override> overrides = const []}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: buildTheme(),
      home: Directionality(textDirection: TextDirection.rtl, child: child),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('شريط الكرباج', () {
    testWidgets('بيترسم على أي نسبة من غير ما يرمي', (tester) async {
      for (final p in [0.0, 0.25, 0.6, 1.0, 1.4, -0.3]) {
        await tester.pumpWidget(wrap(
          Center(child: SizedBox(width: 200, child: WhipProgress(progress: p))),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'progress = $p');
      }
    });
  });

  group('شخصية الجلاد', () {
    testWidgets('بترسم في كل مراحل اللسعة', (tester) async {
      for (final swing in [0.0, 0.5, 1.0]) {
        await tester.pumpWidget(wrap(
          Center(child: JalladFigure(teamName: 'الحيتان', whipSwing: swing)),
        ));
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('معيار القبول: الأسماء الطويلة ما تكسرش التصميم',
        (tester) async {
      final longName = 'ا' * kMaxTeamNameLength;
      await tester.pumpWidget(wrap(
        Center(child: JalladFigure(teamName: longName, size: 220)),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text(longName), findsOneWidget);
    });
  });

  group('شاشة الماتش', () {
    late AppDatabase db;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      db = AppDatabase(NativeDatabase.memory());

      // إضافات الجهاز (منع إطفاء الشاشة) مش موجودة في بيئة الاختبار.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/wakelock'),
        (call) async => call.method == 'isEnabled' ? false : null,
      );
    });

    tearDown(() => db.close());

    Future<void> pumpMatch(WidgetTester tester) async {
      // في التطبيق الحقيقي شاشة البداية بتستنى الإعدادات تتحمّل قبل أي شاشة،
      // فهنا بنديها جاهزة بدل ما نستنى الـFuture.
      final settings = await SettingsService.create();
      final repo = MatchRepository(db);
      var match = await repo.startMatch(
        teamAName: 'الحيتان',
        teamBName: 'الأسود',
      );
      match = match.recordRound(TeamSide.a, 40).recordRound(TeamSide.b, 25);
      await repo.save(match);

      await tester.pumpWidget(wrap(
        const MatchScreen(),
        overrides: [
          databaseProvider.overrideWithValue(db),
          settingsServiceProvider.overrideWith((ref) => settings),
        ],
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('بتعرض الفريقين والمجاميع وسجل الأدوار', (tester) async {
      await pumpMatch(tester);

      expect(find.text('الحيتان'), findsWidgets);
      expect(find.text('الأسود'), findsWidgets);
      expect(find.text('40'), findsOneWidget);
      expect(find.text('25'), findsOneWidget);
      expect(find.text('باقي له 111'), findsOneWidget);
      expect(find.text('باقي له 126'), findsOneWidget);
      expect(find.text('سجل الأدوار'), findsOneWidget);
      expect(find.text('كسب الدور'), findsNWidgets(2));
    });

    testWidgets('زرار التراجع شغال لما يبقى فيه أدوار', (tester) async {
      await pumpMatch(tester);
      expect(find.text('تراجع'), findsOneWidget);

      await tester.tap(find.text('تراجع'));
      await tester.pumpAndSettle();
      expect(find.text('تراجع عن آخر دور؟'), findsOneWidget);

      await tester.tap(find.text('اتراجع'));
      await tester.pumpAndSettle();
      // الأسود رجعوا صفر بعد التراجع.
      expect(find.text('0'), findsOneWidget);
      expect(find.text('40'), findsOneWidget);
    });
  });
}
