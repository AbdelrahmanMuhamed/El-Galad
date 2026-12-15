import 'package:drift/drift.dart';

import '../domain/models.dart';

part 'database.g.dart';

/// أسماء الفرق المحفوظة. الاسم بيتختار من القائمة دي عشان نفس الفريق
/// ما يتحسبش مرتين بسبب اختلاف الكتابة.
@DataClassName('TeamRow')
class Teams extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// الاسم زي ما المستخدم كتبه (بالتشكيل والمسافات بتاعته).
  TextColumn get name => text().withLength(min: 1, max: kMaxTeamNameLength)();

  /// نسخة مطبّعة للمقارنة — دي اللي عليها شرط التفرّد.
  TextColumn get normalized => text()();

  DateTimeColumn get createdAt => dateTime()();

  @override
  List<Set<Column>> get uniqueKeys => [
        {normalized},
      ];
}

/// ماتش: مفتوح (finishedAt فاضي) أو خالص.
@DataClassName('MatchRow')
class Matches extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get teamAId => integer().references(Teams, #id)();
  IntColumn get teamBId => integer().references(Teams, #id)();
  IntColumn get winTarget => integer().withDefault(const Constant(kDefaultWinTarget))();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get finishedAt => dateTime().nullable()();

  /// 'a' أو 'b' أو فاضي لو الماتش لسه شغال.
  TextColumn get winnerSide => text().nullable()();
}

/// أدوار الماتش بالترتيب.
@DataClassName('RoundRow')
class Rounds extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get matchId =>
      integer().references(Matches, #id, onDelete: KeyAction.cascade)();
  IntColumn get position => integer()();
  TextColumn get winnerSide => text()();
  IntColumn get points => integer()();
}

@DriftDatabase(tables: [Teams, Matches, Rounds])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
