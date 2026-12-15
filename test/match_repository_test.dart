import 'package:drift/native.dart';
import 'package:el_galad/data/database.dart';
import 'package:el_galad/data/match_repository.dart';
import 'package:el_galad/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late MatchRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = MatchRepository(db);
  });

  tearDown(() => db.close());

  group('تطبيع أسماء الفرق', () {
    test('المسافات والتشكيل وصور الحروف ما تعملش فريق جديد', () {
      expect(normalizeTeamName('  الحيتان '), normalizeTeamName('الحيتان'));
      expect(normalizeTeamName('الحِيتَان'), normalizeTeamName('الحيتان'));
      expect(normalizeTeamName('الأسود'), normalizeTeamName('الاسود'));
      expect(normalizeTeamName('مصطفى'), normalizeTeamName('مصطفي'));
      expect(normalizeTeamName('الحيتان   الكبار'), 'الحيتان الكبار');
    });

    test('أسماء مختلفة فعلًا تفضل مختلفة', () {
      expect(normalizeTeamName('الحيتان') == normalizeTeamName('الأسود'), isFalse);
    });

    test('نفس الفريق ما يتسجلش مرتين', () async {
      final a = await repo.ensureTeam('الحيتان');
      final b = await repo.ensureTeam(' الحِيتان ');
      expect(a.id, b.id);
      expect((await repo.allTeams()).length, 1);
    });

    test('اسم فاضي أو أطول من الحد بيترفض', () async {
      await expectLater(repo.ensureTeam('   '), throwsArgumentError);
      await expectLater(
        repo.ensureTeam('ا' * (kMaxTeamNameLength + 1)),
        throwsArgumentError,
      );
      final ok = await repo.ensureTeam('ا' * kMaxTeamNameLength);
      expect(ok.name.length, kMaxTeamNameLength);
    });
  });

  group('الماتش المفتوح', () {
    test('مفيش ماتش مفتوح في الأول', () async {
      expect(await repo.openMatch(), isNull);
    });

    test('معيار القبول: قفل التطبيق وفتحه ما يضيّعش أي نقطة', () async {
      var match = await repo.startMatch(teamAName: 'الحيتان', teamBName: 'الأسود');
      match = match.recordRound(TeamSide.a, 30);
      await repo.save(match);
      match = match.recordRound(TeamSide.b, 45);
      await repo.save(match);
      match = match.recordRound(TeamSide.a, 12);
      await repo.save(match);

      // «قفل التطبيق وفتحه»: اتصال جديد على نفس الملف.
      final restored = await repo.openMatch();
      expect(restored, isNotNull);
      expect(restored!.teamA, 'الحيتان');
      expect(restored.teamB, 'الأسود');
      expect(restored.rounds.length, 3);
      expect(restored.totalOf(TeamSide.a), 42);
      expect(restored.totalOf(TeamSide.b), 45);
      expect(restored.rounds, match.rounds);
    });

    test('الترتيب بيتحفظ زي ما هو', () async {
      var match = await repo.startMatch(teamAName: 'أ', teamBName: 'ب');
      for (final p in [5, 10, 15, 20]) {
        match = match.recordRound(TeamSide.a, p);
        await repo.save(match);
      }
      final restored = await repo.openMatch();
      expect(restored!.rounds.map((r) => r.points).toList(), [5, 10, 15, 20]);
    });

    test('التراجع بيتحفظ كمان', () async {
      var match = await repo.startMatch(teamAName: 'أ', teamBName: 'ب');
      match = match.recordRound(TeamSide.a, 50).recordRound(TeamSide.b, 20);
      await repo.save(match);
      match = match.undoLastRound();
      await repo.save(match);

      final restored = await repo.openMatch();
      expect(restored!.rounds.length, 1);
      expect(restored.totalOf(TeamSide.b), 0);
    });

    test('لازم فريقين مختلفين', () async {
      await expectLater(
        repo.startMatch(teamAName: 'الحيتان', teamBName: 'الحِيتان'),
        throwsArgumentError,
      );
    });

    test('ماتش جديد بيلغي الماتش المفتوح القديم', () async {
      await repo.startMatch(teamAName: 'أ', teamBName: 'ب');
      await repo.startMatch(teamAName: 'ج', teamBName: 'د');
      final open = await repo.openMatch();
      expect(open!.teamA, 'ج');
      final all = await db.select(db.matches).get();
      expect(all.length, 1);
    });
  });

  group('قفل الماتش بعد المكسب', () {
    test('الماتش بيتقفل لما يبقى له كسبان ويترجع مفتوح بعد التراجع', () async {
      var match = await repo.startMatch(teamAName: 'الحيتان', teamBName: 'الأسود');
      match = match.recordRound(TeamSide.a, 140);
      await repo.save(match);
      expect(await repo.openMatch(), isNotNull);

      match = match.recordRound(TeamSide.a, 11);
      await repo.save(match);
      expect(await repo.openMatch(), isNull, reason: 'خلص، مابقاش مفتوح');
      expect((await repo.finishedMatches()).length, 1);

      // معيار القبول: التراجع بعد الاحتفال يرجّع الماتش مفتوح.
      match = match.undoLastRound();
      await repo.save(match);
      final reopened = await repo.openMatch();
      expect(reopened, isNotNull);
      expect(reopened!.totalOf(TeamSide.a), 140);
      expect(await repo.finishedMatches(), isEmpty);
    });
  });

  group('وقت نهاية الماتش', () {
    test('بيتسجل مرة واحدة وما بيتغيرش مع كل حفظ', () async {
      var match = await repo.startMatch(teamAName: 'أ', teamBName: 'ب');
      match = match.recordRound(TeamSide.a, 151);
      await repo.save(match);

      final first = (await repo.finishedMatches()).single.finishedAt;
      expect(first, isNotNull);

      // تعديل دور في ماتش خالص ما يحركش وقت النهاية،
      // وإلا الماتش ممكن ينط لأسبوع تاني في التقرير الأسبوعي.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await repo.save(match.editRoundAt(0, points: 160));

      expect((await repo.finishedMatches()).single.finishedAt, first);
    });

    test('التراجع بيشيل وقت النهاية، والمكسب تاني بيحط وقت جديد', () async {
      var match = await repo.startMatch(teamAName: 'أ', teamBName: 'ب');
      match = match.recordRound(TeamSide.a, 151);
      await repo.save(match);
      final first = (await repo.finishedMatches()).single.finishedAt;

      match = match.undoLastRound();
      await repo.save(match);
      expect(await repo.openMatch(), isNotNull);

      // drift بيخزّن الوقت بالثواني، فمحتاجين أكتر من ثانية عشان الفرق يبان.
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      match = match.recordRound(TeamSide.a, 151);
      await repo.save(match);

      final second = (await repo.finishedMatches()).single.finishedAt;
      expect(second, isNotNull);
      expect(second!.isAfter(first!), isTrue,
          reason: 'المكسب الجديد بياخد وقت جديد');
    });
  });

  group('السجل', () {
    Future<void> playMatch(String a, String b, TeamSide winner) async {
      var m = await repo.startMatch(teamAName: a, teamBName: b);
      m = m.recordRound(winner, 151);
      await repo.save(m);
    }

    test('الماتشات الخالصة بتتسجل بالنتيجة والكسبان', () async {
      await playMatch('الحيتان', 'الأسود', TeamSide.a);
      final history = await repo.finishedMatches();
      expect(history.length, 1);
      expect(history.first.winner, TeamSide.a);
      expect(history.first.winnerPoints, 151);
      expect(history.first.loserPoints, 0);
      expect(history.first.finishedAt, isNotNull);
    });

    test('عداد ماتش التار بين نفس الفريقين', () async {
      await playMatch('الحيتان', 'الأسود', TeamSide.a);
      await playMatch('الحيتان', 'الأسود', TeamSide.a);
      await playMatch('الأسود', 'الحيتان', TeamSide.a); // الأسود كسبوا
      await playMatch('الحيتان', 'النمور', TeamSide.b); // مش نفس الزوج

      final h2h = await repo.headToHead('الحيتان', 'الأسود');
      expect(h2h.aWins, 2);
      expect(h2h.bWins, 1);
    });

    test('مسح السجل بيمسح الأدوار كمان', () async {
      await playMatch('أ', 'ب', TeamSide.a);
      await repo.clearHistory();
      expect(await repo.finishedMatches(), isEmpty);
      expect(await db.select(db.rounds).get(), isEmpty);
      expect(await repo.allTeams(), isNotEmpty, reason: 'الأسماء المحفوظة بتفضل');
    });

    test('مسح ماتش واحد', () async {
      await playMatch('أ', 'ب', TeamSide.a);
      final id = (await repo.finishedMatches()).first.id;
      await repo.deleteMatch(id);
      expect(await repo.finishedMatches(), isEmpty);
    });

    test('فلترة بالفترة الزمنية', () async {
      await playMatch('أ', 'ب', TeamSide.a);
      final now = DateTime.now();
      expect(
        await repo.matchesBetween(now.subtract(const Duration(days: 1)), now.add(const Duration(days: 1))),
        hasLength(1),
      );
      expect(
        await repo.matchesBetween(now.add(const Duration(days: 1)), now.add(const Duration(days: 2))),
        isEmpty,
      );
    });
  });
}
