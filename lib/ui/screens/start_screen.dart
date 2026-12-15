import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models.dart';
import '../../state/providers.dart';
import '../../theme.dart';
import '../widgets/domino_button.dart';
import 'history_screen.dart';
import 'match_screen.dart';
import 'settings_screen.dart';

class StartScreen extends ConsumerStatefulWidget {
  const StartScreen({super.key});

  @override
  ConsumerState<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends ConsumerState<StartScreen> {
  late final TextEditingController _teamA =
      TextEditingController(text: 'الحيتان');
  late final TextEditingController _teamB =
      TextEditingController(text: 'الأسود');

  @override
  void dispose() {
    _teamA.dispose();
    _teamB.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final a = _teamA.text.trim();
    final b = _teamB.text.trim();

    if (a.isEmpty || b.isEmpty) {
      _say('اكتب اسم الفريقين الأول.');
      return;
    }

    final target = ref.read(settingsProvider).winTarget;
    await ref.read(matchProvider.notifier).start(
          teamA: a,
          teamB: b,
          winTarget: target,
        );

    if (!mounted) return;
    final state = ref.read(matchProvider);
    if (state.hasError) {
      _say('${state.error}');
      return;
    }
    _openMatch();
  }

  void _openMatch() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const MatchScreen()),
    );
  }

  void _say(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final match = ref.watch(matchProvider);
    final openMatch = match.valueOrNull;
    final hasOpenMatch = openMatch != null && !openMatch.isFinished;
    final target = ref.watch(settingsProvider).winTarget;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    tooltip: 'الإعدادات',
                    icon: const Icon(Icons.settings, color: AppColors.ivoryDim),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SettingsScreen(),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'سجل الماتشات',
                    icon: const Icon(Icons.emoji_events_outlined,
                        color: AppColors.ivoryDim),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const HistoryScreen(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const _Logo(),
              const SizedBox(height: 26),
              _TeamField(
                label: 'الفريق الأول',
                controller: _teamA,
                icon: Icons.groups,
              ),
              const SizedBox(height: 14),
              _TeamField(
                label: 'الفريق التاني',
                controller: _teamB,
                icon: Icons.groups_2,
              ),
              const SizedBox(height: 10),
              _SavedTeams(
                onPick: (name, slot) {
                  setState(() {
                    (slot == 0 ? _teamA : _teamB).text = name;
                  });
                },
              ),
              const SizedBox(height: 18),
              Center(
                child: Text(
                  'المكسب عند $target نقطة',
                  style: const TextStyle(color: AppColors.ivoryDim, fontSize: 15),
                ),
              ),
              const SizedBox(height: 18),
              DominoButton(
                label: 'ابدأ الجلد',
                icon: Icons.sports_mma,
                onPressed: _start,
                height: 76,
              ),
              if (hasOpenMatch) ...[
                const SizedBox(height: 14),
                DominoButton(
                  label: 'كمّل الماتش',
                  icon: Icons.play_arrow_rounded,
                  filled: false,
                  color: AppColors.accent,
                  onPressed: _openMatch,
                ),
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    '${openMatch.teamA} ${openMatch.totalOf(TeamSide.a)} '
                    '— ${openMatch.totalOf(TeamSide.b)} ${openMatch.teamB}',
                    style: const TextStyle(color: AppColors.ivoryDim, fontSize: 14),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            DominoChip(top: 6, bottom: 1, size: 30),
            SizedBox(width: 8),
            DominoChip(top: 3, bottom: 4, size: 38),
            SizedBox(width: 8),
            DominoChip(top: 2, bottom: 5, size: 30),
          ],
        ),
        const SizedBox(height: 14),
        const Text(
          'جلاد الجلادين',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppFonts.display,
            fontSize: 44,
            color: AppColors.accent,
            height: 1.1,
          ),
        ),
        const Text(
          'الورقة والقلم خلاص راحوا',
          style: TextStyle(color: AppColors.ivoryDim, fontSize: 15),
        ),
      ],
    );
  }
}

class _TeamField extends StatelessWidget {
  const _TeamField({
    required this.label,
    required this.controller,
    required this.icon,
  });

  final String label;
  final TextEditingController controller;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      maxLength: kMaxTeamNameLength,
      textInputAction: TextInputAction.next,
      style: const TextStyle(fontSize: 19, fontFamily: AppFonts.body),
      decoration: InputDecoration(
        labelText: label,
        counterText: '',
        prefixIcon: Icon(icon, color: AppColors.accent),
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

/// الأسماء المحفوظة — الاختيار منها بيمنع تكرار نفس الفريق بكتابة مختلفة.
class _SavedTeams extends ConsumerWidget {
  const _SavedTeams({required this.onPick});

  final void Function(String name, int slot) onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teams = ref.watch(savedTeamsProvider).valueOrNull ?? const <String>[];
    if (teams.isEmpty) return const SizedBox.shrink();

    return Align(
      alignment: Alignment.centerRight,
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final name in teams.take(10))
            ActionChip(
              label: Text(name, style: const TextStyle(fontSize: 13)),
              backgroundColor: AppColors.surface,
              side: const BorderSide(color: AppColors.surfaceHigh),
              onPressed: () => _choose(context, name),
            ),
        ],
      ),
    );
  }

  Future<void> _choose(BuildContext context, String name) async {
    final slot = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'تحط «$name» فين؟',
                style: const TextStyle(fontFamily: AppFonts.display, fontSize: 20),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.groups, color: AppColors.accent),
              title: const Text('الفريق الأول'),
              onTap: () => Navigator.pop(context, 0),
            ),
            ListTile(
              leading: const Icon(Icons.groups_2, color: AppColors.accent),
              title: const Text('الفريق التاني'),
              onTap: () => Navigator.pop(context, 1),
            ),
          ],
        ),
      ),
    );
    if (slot != null) onPick(name, slot);
  }
}
