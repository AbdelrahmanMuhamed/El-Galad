import 'package:drift/native.dart';
import 'package:el_galad/data/database.dart';
import 'package:el_galad/data/match_repository.dart';
import 'package:el_galad/domain/match_state.dart';
import 'package:el_galad/domain/models.dart';
import 'package:el_galad/services/backup_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late MatchRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = MatchRepository(db);
  });

  tearDown(() => db.close());

  Future<void> play(String a, String b, TeamSide winner) async {
    var m = await repo.startMatch(teamAName: a, teamBName: b);
    m = m.recordRound(winner, 151);
    await repo.save(m);
  }

  List<BackupMatch> parse(String raw) =>
      (BackupService.parse(raw) as BackupValid).matches;

  group('استرجاع النسخة الاحتياطية', () {
    test('الرحلة كاملة: تصدير، مسح، استرجاع', () async {
      await play('الحيتان', 'الأسود', TeamSide.a);
      await play('النمور', 'الحيتان', TeamSide.b);

      final exported = BackupService.export(await repo.finishedMatches());
      await repo.clearHistory();
      expect(await repo.finishedMatches(), isEmpty);

      final added = await repo.importMatches(parse(exported));
      expect(added, 2);

      final restored = await repo.finishedMatches();
      expect(restored.length, 2);
      expect(
        restored.map((m) => m.state.nameOf(m.winner!)).toSet(),
        {'الحيتان'},
      );
      expect(restored.every((m) => m.state.rounds.isNotEmpty), isTrue);
    });

    test('الاسترجاع مرتين ما بيكررش الماتشات', () async {
      await play('الحيتان', 'الأسود', TeamSide.a);
      final exported = BackupService.export(await repo.finishedMatches());

      expect(await repo.importMatches(parse(exported)), 0,
          reason: 'الماتش لسه موجود');
      expect((await repo.finishedMatches()).length, 1);

      await repo.clearHistory();
      expect(await repo.importMatches(parse(exported)), 1);
      expect(await repo.importMatches(parse(exported)), 0);
      expect((await repo.finishedMatches()).length, 1);
    });

    test('الاسترجاع بيضيف من غير ما يمسح اللي موجود', () async {
      await play('الحيتان', 'الأسود', TeamSide.a);
      final exported = BackupService.export(await repo.finishedMatches());
      await repo.clearHistory();

      await play('النمور', 'الذئاب', TeamSide.a);
      final added = await repo.importMatches(parse(exported));

      expect(added, 1);
      expect((await repo.finishedMatches()).length, 2);
    });

    test('الأسماء المطبّعة ما بتعملش فرق جديدة', () async {
      await repo.ensureTeam('الحيتان');
      final before = (await repo.allTeams()).length;

      await repo.importMatches([
        BackupMatch(
          state: const MatchState(
            teamA: ' الحِيتان ',
            teamB: 'الأسود',
            rounds: [Round(winner: TeamSide.a, points: 151)],
          ),
          startedAt: DateTime(2026, 12, 10),
          finishedAt: DateTime(2026, 12, 10, 1),
        ),
      ]);

      // «الحيتان» اللي كان موجود + «الأسود» الجديد بس.
      expect((await repo.allTeams()).length, before + 1);
    });

    test('ماتش فيه نفس الفريق مرتين بيتسكّب بدل ما يكسر الاسترجاع', () async {
      final added = await repo.importMatches([
        BackupMatch(
          state: const MatchState(
            teamA: 'الحيتان',
            teamB: 'الحِيتان',
            rounds: [Round(winner: TeamSide.a, points: 151)],
          ),
          startedAt: DateTime(2026, 12, 10),
          finishedAt: DateTime(2026, 12, 10, 1),
        ),
      ]);
      expect(added, 0);
      expect(await repo.finishedMatches(), isEmpty);
    });

    test('ماتش من غير كسبان ما بيتسجلش كماتش خالص', () async {
      await repo.importMatches([
        BackupMatch(
          state: const MatchState(
            teamA: 'أ',
            teamB: 'ب',
            rounds: [Round(winner: TeamSide.a, points: 20)],
          ),
          startedAt: DateTime(2026, 12, 10),
          finishedAt: null,
        ),
      ]);
      expect(await repo.finishedMatches(), isEmpty);
    });
  });
}
