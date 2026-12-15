import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../domain/match_state.dart';
import '../../domain/models.dart';
import '../../services/feedback_service.dart';
import '../../services/lock_gate.dart';
import '../../state/providers.dart';
import '../../theme.dart';
import '../widgets/domino_button.dart';
import '../widgets/whip_progress.dart';
import 'celebration_screen.dart';
import 'lock_prompt.dart';
import 'score_entry_sheet.dart';

class MatchScreen extends ConsumerStatefulWidget {
  const MatchScreen({super.key});

  @override
  ConsumerState<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends ConsumerState<MatchScreen> {
  FeedbackService? _feedback;

  /// عشان الاحتفال ما يتعرضش مرتين لنفس المكسب.
  bool _celebrating = false;

  @override
  void initState() {
    super.initState();
    // الشاشة ما تطفيش أثناء الماتش.
    WakelockPlus.enable();
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    _feedback?.dispose();
    super.dispose();
  }

  FeedbackService _feedbackService() {
    final settings = ref.read(settingsProvider);
    final existing = _feedback;
    if (existing != null) {
      existing
        ..soundOn = settings.soundOn
        ..vibrationOn = settings.vibrationOn;
      return existing;
    }
    return _feedback = FeedbackService(
      soundOn: settings.soundOn,
      vibrationOn: settings.vibrationOn,
    );
  }

  // ── الأفعال ──────────────────────────────────────────────────────────────

  Future<void> _recordFor(TeamSide side, MatchState match) async {
    final points = await showScoreEntry(
      context: context,
      teamName: match.nameOf(side),
      feedback: _feedbackService(),
    );
    if (points == null || !mounted) return;

    await ref.read(matchProvider.notifier).record(side, points);
    if (!mounted) return;

    final state = ref.read(matchProvider);
    if (state.hasError) {
      _say('${state.error}');
      return;
    }
    await _feedbackService().confirm();
  }

  Future<void> _undo(MatchState match) async {
    if (match.rounds.isEmpty) {
      _say('مفيش أدوار تتراجع عنها.');
      return;
    }
    final last = match.rounds.last;
    final confirmed = await _confirm(
      title: 'تراجع عن آخر دور؟',
      body: '${match.nameOf(last.winner)} — ${last.points} نقطة',
      action: 'اتراجع',
    );
    if (!confirmed || !mounted) return;

    await ref.read(matchProvider.notifier).undo();
    if (mounted) await _feedbackService().tap();
  }

  /// الأفعال الحسّاسة بس هي اللي القفل بيحميها —
  /// التسجيل العادي بيفضل مفتوح عشان ما يبطّأش اللعب.
  Future<bool> _authorize(ProtectedAction action) async {
    final settings = ref.read(settingsProvider);
    if (!settings.lockReady) return true;
    if (!mounted) return false;
    return askForUnlock(
      context: context,
      action: action,
      settings: settings,
      gate: ref.read(lockGateProvider),
    );
  }

  Future<void> _editRound(int index, MatchState match) async {
    if (!await _authorize(ProtectedAction.editRound)) return;
    if (!mounted) return;

    final round = match.rounds[index];
    final points = await showScoreEntry(
      context: context,
      teamName: match.nameOf(round.winner),
      feedback: _feedbackService(),
      initial: round.points,
      title: 'تعديل الدور ${index + 1}',
    );
    if (points == null || !mounted) return;

    await ref.read(matchProvider.notifier).editRound(index, points: points);
    if (mounted && ref.read(matchProvider).hasError) {
      _say('${ref.read(matchProvider).error}');
    }
  }

  Future<void> _switchRoundWinner(int index, MatchState match) async {
    if (!await _authorize(ProtectedAction.editRound)) return;
    final round = match.rounds[index];
    await ref
        .read(matchProvider.notifier)
        .editRound(index, winner: round.winner.other);
  }

  Future<void> _deleteRound(int index, MatchState match) async {
    if (!await _authorize(ProtectedAction.deleteRound)) return;
    if (!mounted) return;

    final round = match.rounds[index];
    final confirmed = await _confirm(
      title: 'مسح الدور ${index + 1}؟',
      body: '${match.nameOf(round.winner)} — ${round.points} نقطة.\n'
          'المجموع والفائز هيتحسبوا من جديد.',
      action: 'امسح',
      danger: true,
    );
    if (!confirmed || !mounted) return;
    await ref.read(matchProvider.notifier).removeRound(index);
  }

  Future<bool> _confirm({
    required String title,
    required String body,
    required String action,
    bool danger = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(title,
            style: const TextStyle(fontFamily: AppFonts.display, fontSize: 22)),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('بلاش', style: TextStyle(color: AppColors.ivoryDim)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: danger ? AppColors.danger : AppColors.primary,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _celebrate(MatchState match) async {
    _celebrating = true;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => CelebrationScreen(
          match: match,
          feedback: _feedbackService(),
        ),
      ),
    );
    _celebrating = false;
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(matchProvider);

    // لما الماتش يخلص، الاحتفال يظهر فورًا.
    ref.listen(matchProvider, (previous, next) {
      final match = next.valueOrNull;
      if (match == null || !match.isFinished || _celebrating) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_celebrating) _celebrate(match);
      });
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('الماتش'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_forward),
          tooltip: 'رجوع',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: switch (async) {
        AsyncLoading() => const Center(
            child: CircularProgressIndicator(color: AppColors.accent),
          ),
        AsyncValue(value: null) => const _NoMatch(),
        AsyncValue(:final value?) => _MatchBody(
            match: value,
            onRecord: (side) => _recordFor(side, value),
            onUndo: () => _undo(value),
            onEditRound: (i) => _editRound(i, value),
            onSwitchWinner: (i) => _switchRoundWinner(i, value),
            onDeleteRound: (i) => _deleteRound(i, value),
          ),
      },
    );
  }
}

class _NoMatch extends StatelessWidget {
  const _NoMatch();

  @override
  Widget build(BuildContext context) => const Center(
        child: Text(
          'مفيش ماتش شغال.',
          style: TextStyle(color: AppColors.ivoryDim, fontSize: 17),
        ),
      );
}

class _MatchBody extends StatelessWidget {
  const _MatchBody({
    required this.match,
    required this.onRecord,
    required this.onUndo,
    required this.onEditRound,
    required this.onSwitchWinner,
    required this.onDeleteRound,
  });

  final MatchState match;
  final void Function(TeamSide side) onRecord;
  final VoidCallback onUndo;
  final void Function(int index) onEditRound;
  final void Function(int index) onSwitchWinner;
  final void Function(int index) onDeleteRound;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _TeamColumn(
                  match: match,
                  side: TeamSide.a,
                  onRecord: () => onRecord(TeamSide.a),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _TeamColumn(
                  match: match,
                  side: TeamSide.b,
                  onRecord: () => onRecord(TeamSide.b),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Expanded(
                child: DominoButton(
                  label: 'تراجع',
                  icon: Icons.undo,
                  filled: false,
                  color: AppColors.ivoryDim,
                  height: 56,
                  onPressed: match.rounds.isEmpty ? null : onUndo,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: _RoundsLog(
            match: match,
            onEdit: onEditRound,
            onSwitchWinner: onSwitchWinner,
            onDelete: onDeleteRound,
          ),
        ),
      ],
    );
  }
}

class _TeamColumn extends StatelessWidget {
  const _TeamColumn({
    required this.match,
    required this.side,
    required this.onRecord,
  });

  final MatchState match;
  final TeamSide side;
  final VoidCallback onRecord;

  @override
  Widget build(BuildContext context) {
    final total = match.totalOf(side);
    final remaining = match.remainingFor(side);
    final isWinner = match.winner == side;
    final color = side == TeamSide.a ? AppColors.accent : AppColors.primary;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isWinner ? AppColors.accent : AppColors.surfaceHigh,
          width: isWinner ? 2.4 : 1,
        ),
      ),
      child: Column(
        children: [
          // الأسماء الطويلة بتتصغّر بدل ما تكسر التصميم.
          SizedBox(
            height: 30,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                match.nameOf(side),
                maxLines: 1,
                style: TextStyle(
                  fontFamily: AppFonts.display,
                  fontSize: 24,
                  color: color,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          // المجموع بخط ضخم يتقري من بعيد.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$total',
              style: const TextStyle(
                fontFamily: AppFonts.display,
                fontSize: 86,
                height: 1,
                color: AppColors.ivory,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            remaining == 0 ? 'وصل!' : 'باقي له $remaining',
            style: const TextStyle(color: AppColors.ivoryDim, fontSize: 13),
          ),
          const SizedBox(height: 10),
          WhipProgress(progress: match.progressOf(side), color: color),
          const SizedBox(height: 12),
          DominoButton(
            label: 'كسب الدور',
            height: 54,
            color: color,
            filled: false,
            onPressed: match.canRecord ? onRecord : null,
          ),
        ],
      ),
    );
  }
}

class _RoundsLog extends StatelessWidget {
  const _RoundsLog({
    required this.match,
    required this.onEdit,
    required this.onSwitchWinner,
    required this.onDelete,
  });

  final MatchState match;
  final void Function(int index) onEdit;
  final void Function(int index) onSwitchWinner;
  final void Function(int index) onDelete;

  @override
  Widget build(BuildContext context) {
    if (match.rounds.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'لسه مفيش أدوار.\nاضغط «كسب الدور» على الفريق اللي كسب.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.ivoryDim, fontSize: 15, height: 1.6),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 6),
          child: Text(
            'سجل الأدوار',
            style: TextStyle(fontFamily: AppFonts.display, fontSize: 18),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
            // الأحدث فوق.
            itemCount: match.rounds.length,
            itemBuilder: (context, i) {
              final index = match.rounds.length - 1 - i;
              final round = match.rounds[index];
              final color = round.winner == TeamSide.a
                  ? AppColors.accent
                  : AppColors.primary;

              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                color: AppColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  dense: true,
                  leading: CircleAvatar(
                    radius: 16,
                    backgroundColor: AppColors.surfaceHigh,
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.ivoryDim,
                      ),
                    ),
                  ),
                  title: Text(
                    match.nameOf(round.winner),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    '${round.points} نقطة',
                    style: const TextStyle(color: AppColors.ivoryDim),
                  ),
                  trailing: PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert, color: AppColors.ivoryDim),
                    color: AppColors.surfaceHigh,
                    onSelected: (value) => switch (value) {
                      'edit' => onEdit(index),
                      'switch' => onSwitchWinner(index),
                      'delete' => onDelete(index),
                      _ => null,
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'edit', child: Text('تعديل النقاط')),
                      PopupMenuItem(value: 'switch', child: Text('غيّر الفريق الكسبان')),
                      PopupMenuItem(value: 'delete', child: Text('مسح الدور')),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
