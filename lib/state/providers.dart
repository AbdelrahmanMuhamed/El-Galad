import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/connection.dart';
import '../data/database.dart';
import '../data/match_repository.dart';
import '../domain/match_state.dart';
import '../domain/models.dart';
import '../domain/weekly_report.dart';
import '../services/lock_gate.dart';
import '../services/settings_service.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase(openEncryptedDatabase());
  ref.onDispose(db.close);
  return db;
});

final repositoryProvider = Provider<MatchRepository>(
  (ref) => MatchRepository(ref.watch(databaseProvider)),
);

final settingsServiceProvider = FutureProvider<SettingsService>(
  (ref) => SettingsService.create(),
);

final lockGateProvider = Provider<LockGate>((ref) => LockGate());

/// الإعدادات الحالية، وأي تغيير بيتحفظ على طول.
class SettingsController extends StateNotifier<AppSettings> {
  SettingsController(this._service) : super(_service.load());

  final SettingsService _service;

  Future<void> update(AppSettings next) async {
    state = next;
    await _service.save(next);
  }

  Future<void> setSound(bool on) => update(state.copyWith(soundOn: on));
  Future<void> setVibration(bool on) => update(state.copyWith(vibrationOn: on));
  Future<void> setWinTarget(int target) =>
      update(state.copyWith(winTarget: target));
  Future<void> setLock(bool on) => update(state.copyWith(lockOn: on));
  Future<void> setBiometrics(bool on) =>
      update(state.copyWith(useBiometrics: on));
  Future<void> setWeeklyReminder(bool on) =>
      update(state.copyWith(weeklyReminderOn: on));
}

final settingsProvider =
    StateNotifierProvider<SettingsController, AppSettings>((ref) {
  final service = ref.watch(settingsServiceProvider).requireValue;
  return SettingsController(service);
});

/// حالة الماتش الحالي. كل تغيير بيتحفظ في القاعدة قبل ما يتعرض،
/// فمفيش فرق ممكن يحصل بين اللي متشاف واللي متحفظ.
class MatchController extends StateNotifier<AsyncValue<MatchState?>> {
  MatchController(this._repo) : super(const AsyncValue.loading()) {
    _restore();
  }

  final MatchRepository _repo;

  Future<void> _restore() async {
    state = await AsyncValue.guard(_repo.openMatch);
  }

  Future<void> start({
    required String teamA,
    required String teamB,
    required int winTarget,
  }) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(
      () => _repo.startMatch(
        teamAName: teamA,
        teamBName: teamB,
        winTarget: winTarget,
      ),
    );
  }

  Future<void> _mutate(MatchState Function(MatchState) change) async {
    final current = state.valueOrNull;
    if (current == null) return;

    final MatchState next;
    try {
      next = change(current);
    } on Object catch (e, st) {
      // غلطة في القواعد (نقاط غلط مثلًا): الحالة ما تتغيرش.
      state = AsyncValue<MatchState?>.error(e, st).copyWithPrevious(state);
      return;
    }

    state = AsyncValue.data(next);
    try {
      await _repo.save(next);
    } on Object catch (e, st) {
      // الحفظ فشل: نرجّع اللي كان متحفظ فعلًا بدل ما نعرض حاجة مش موجودة.
      debugPrint('فشل حفظ الماتش: $e');
      state = AsyncValue<MatchState?>.error(e, st)
          .copyWithPrevious(AsyncValue.data(current));
      await _restore();
    }
  }

  Future<void> record(TeamSide winner, int points) =>
      _mutate((m) => m.recordRound(winner, points));

  Future<void> undo() => _mutate((m) => m.undoLastRound());

  Future<void> editRound(int index, {TeamSide? winner, int? points}) =>
      _mutate((m) => m.editRoundAt(index, winner: winner, points: points));

  Future<void> removeRound(int index) => _mutate((m) => m.removeRoundAt(index));

  /// بينهي الماتش الحالي ويرجّع الشاشة للبداية.
  Future<void> closeMatch() async {
    final current = state.valueOrNull;
    if (current != null && !current.isFinished) {
      await _repo.discardOpenMatch();
    }
    state = const AsyncValue.data(null);
  }

  Future<void> refresh() => _restore();
}

final matchProvider =
    StateNotifierProvider<MatchController, AsyncValue<MatchState?>>(
  (ref) => MatchController(ref.watch(repositoryProvider)),
);

/// سجل الماتشات الخالصة.
final historyProvider = FutureProvider<List<MatchRecord>>((ref) async {
  ref.watch(matchProvider);
  return ref.watch(repositoryProvider).finishedMatches();
});

/// الأسماء المحفوظة عشان الاختيار منها بدل ما تتكتب كل مرة.
final savedTeamsProvider = FutureProvider<List<String>>((ref) async {
  ref.watch(matchProvider);
  final teams = await ref.watch(repositoryProvider).allTeams();
  return teams.map((t) => t.name).toList();
});

/// تقرير الأسبوع الحالي.
final currentWeekReportProvider = FutureProvider<WeeklyReport>((ref) async {
  ref.watch(matchProvider);
  final repo = ref.watch(repositoryProvider);
  final start = weekStartFor(DateTime.now());
  final matches =
      await repo.matchesBetween(start, start.add(const Duration(days: 7)));
  return buildWeeklyReport(matches: matches, weekStart: start);
});

/// تقارير الأسابيع اللي فاتت — بتتحفظ، ما بتتمسحش مع بداية أسبوع جديد.
final pastWeekReportsProvider = FutureProvider<List<WeeklyReport>>((ref) async {
  ref.watch(matchProvider);
  final repo = ref.watch(repositoryProvider);
  final all = await repo.finishedMatches();
  final thisWeek = weekStartFor(DateTime.now());

  final byWeek = <DateTime, List<MatchRecord>>{};
  for (final m in all) {
    final finished = m.finishedAt;
    if (finished == null) continue;
    final start = weekStartFor(finished);
    if (!start.isBefore(thisWeek)) continue;
    byWeek.putIfAbsent(start, () => []).add(m);
  }

  final weeks = byWeek.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final w in weeks) buildWeeklyReport(matches: byWeek[w]!, weekStart: w),
  ];
});

/// عداد «ماتش التار» بين الفريقين الحاليين.
final headToHeadProvider =
    FutureProvider.family<({int aWins, int bWins}), (String, String)>(
  (ref, pair) async {
    ref.watch(matchProvider);
    return ref.watch(repositoryProvider).headToHead(pair.$1, pair.$2);
  },
);
