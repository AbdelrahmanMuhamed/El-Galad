import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/match_state.dart';
import '../../domain/models.dart';
import '../../domain/taunts.dart';
import '../../services/feedback_service.dart';
import '../../state/providers.dart';
import '../../theme.dart';
import '../widgets/domino_button.dart';
import '../widgets/jallad_figure.dart';
import 'share_card.dart';

/// توقيت الاحتفال — حوالي 4 ثواني، وممكن يتخطى بلمسة.
abstract final class _Beat {
  static const enter = Duration(milliseconds: 900);
  static const whip = Duration(milliseconds: 1900);
  static const flee = Duration(milliseconds: 2250);
  static const line = Duration(milliseconds: 2700);
  static const buttons = Duration(milliseconds: 3600);
  static const total = Duration(milliseconds: 4000);
}

class CelebrationScreen extends ConsumerStatefulWidget {
  const CelebrationScreen({
    super.key,
    required this.match,
    required this.feedback,
  });

  final MatchState match;
  final FeedbackService feedback;

  @override
  ConsumerState<CelebrationScreen> createState() => _CelebrationScreenState();
}

class _CelebrationScreenState extends ConsumerState<CelebrationScreen>
    with TickerProviderStateMixin {
  late final AnimationController _timeline = AnimationController(
    vsync: this,
    duration: _Beat.total,
  );

  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  late final String _taunt;
  bool _skipped = false;
  bool _whipped = false;
  int _whipCount = 0;

  TeamSide get _winnerSide => widget.match.winner ?? TeamSide.a;
  String get _winnerName => widget.match.nameOf(_winnerSide);
  String get _loserName => widget.match.nameOf(_winnerSide.other);

  @override
  void initState() {
    super.initState();
    _taunt = Taunts.random$(
      winner: _winnerName,
      loser: _loserName,
      cleanSweep: widget.match.isCleanSweep,
    );

    _timeline.addListener(_onTick);
    _timeline.forward();
    widget.feedback.drumRoll();
  }

  void _onTick() {
    if (_skipped) return;
    final elapsed = _timeline.lastElapsedDuration ?? Duration.zero;
    if (!_whipped && elapsed >= _Beat.whip) {
      _whipped = true;
      _crack();
    }
  }

  Future<void> _crack() async {
    _whipCount++;
    await widget.feedback.whipCrack();
    if (!mounted) return;
    _shake.forward(from: 0);

    // الفضيحة الكبرى: الجلاد يلسع مرتين.
    if (widget.match.isCleanSweep && _whipCount == 1) {
      await Future<void>.delayed(const Duration(milliseconds: 560));
      if (mounted && !_skipped) await _crack();
    }
  }

  void _skip() {
    if (_timeline.isCompleted) return;
    setState(() => _skipped = true);
    _timeline.value = 1;
    _timeline.stop();
  }

  @override
  void dispose() {
    _timeline
      ..removeListener(_onTick)
      ..dispose();
    _shake.dispose();
    super.dispose();
  }

  double _phase(Duration from, Duration span) {
    final elapsed = _timeline.value * _Beat.total.inMilliseconds;
    final t = (elapsed - from.inMilliseconds) / span.inMilliseconds;
    return t.clamp(0.0, 1.0);
  }

  Future<void> _newMatch() async {
    await ref.read(matchProvider.notifier).closeMatch();
    if (!mounted) return;
    // رجوع للبداية: الاحتفال وشاشة الماتش الاتنين يقفلوا.
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _share() async {
    await shareMatchCard(
      context: context,
      match: widget.match,
      taunt: _taunt,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _skip,
        child: AnimatedBuilder(
          animation: Listenable.merge([_timeline, _shake]),
          builder: (context, _) {
            final enter = Curves.easeOutBack
                .transform(_phase(_Beat.enter, const Duration(milliseconds: 700)));
            final swing = _phase(_Beat.whip, const Duration(milliseconds: 420));
            final flee = _phase(_Beat.flee, const Duration(milliseconds: 900));
            final line = _phase(_Beat.line, const Duration(milliseconds: 500));
            final buttons =
                _phase(_Beat.buttons, const Duration(milliseconds: 400));

            // اهتزاز الشاشة مع اللسعة.
            final shake = _shake.isAnimating
                ? math.sin(_shake.value * math.pi * 7) * (1 - _shake.value) * 11
                : 0.0;

            return Transform.translate(
              offset: Offset(shake, shake * 0.4),
              child: Container(
                decoration: const BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(0, -0.25),
                    radius: 1.1,
                    colors: [Color(0xFF2A1416), AppColors.background],
                  ),
                ),
                child: SafeArea(
                  child: Column(
                    children: [
                      const SizedBox(height: 10),
                      Opacity(
                        opacity: line,
                        child: Text(
                          Taunts.format(
                            Taunts.headline,
                            winner: _winnerName,
                            loser: _loserName,
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: AppFonts.display,
                            fontSize: 30,
                            color: AppColors.accent,
                            height: 1.25,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // الجلاد داخل من تحت
                            Transform.translate(
                              offset: Offset(0, (1 - enter) * 260),
                              child: Opacity(
                                opacity: enter.clamp(0.0, 1.0),
                                child: JalladFigure(
                                  teamName: _winnerName,
                                  whipSwing: swing,
                                  size: MediaQuery.sizeOf(context).width * 0.62,
                                ),
                              ),
                            ),
                            // قطعة الدومينو الخسرانة بتجري مفزوعة
                            _FleeingDomino(progress: flee),
                            if (widget.match.isCleanSweep && line > 0.6)
                              Positioned(
                                bottom: 6,
                                child: Opacity(
                                  opacity: ((line - 0.6) / 0.4).clamp(0.0, 1.0),
                                  child: const _CleanSweepStamp(),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Opacity(
                          opacity: line,
                          child: Text(
                            _taunt,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 19,
                              color: AppColors.ivory,
                              height: 1.6,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Opacity(
                        opacity: line,
                        child: Text(
                          '${widget.match.totalOf(_winnerSide)}'
                          ' — '
                          '${widget.match.totalOf(_winnerSide.other)}',
                          style: const TextStyle(
                            fontFamily: AppFonts.display,
                            fontSize: 34,
                            color: AppColors.ivoryDim,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Opacity(
                        opacity: buttons,
                        child: IgnorePointer(
                          ignoring: buttons < 1,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                            child: Row(
                              children: [
                                Expanded(
                                  child: DominoButton(
                                    label: 'ماتش جديد',
                                    icon: Icons.refresh,
                                    height: 60,
                                    onPressed: _newMatch,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: DominoButton(
                                    label: 'شارك الفضيحة',
                                    icon: Icons.share,
                                    filled: false,
                                    color: AppColors.accent,
                                    height: 60,
                                    onPressed: _share,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (buttons < 1)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 18),
                          child: Text(
                            'المس الشاشة عشان تعدّي',
                            style: TextStyle(
                              color: AppColors.ivoryDim,
                              fontSize: 12,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// قطعة الدومينو اللي بتمثل الخسران: بتنط مفزوعة وتجري.
class _FleeingDomino extends StatelessWidget {
  const _FleeingDomino({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    if (progress <= 0 || progress >= 1) return const SizedBox.shrink();

    final width = MediaQuery.sizeOf(context).width;
    // بتجري ناحية الشمال (برّه الشاشة) وبتنط في الطريق.
    final dx = -width * 0.15 - progress * width * 0.75;
    final hop = math.sin(progress * math.pi * 3) * 26;

    return Transform.translate(
      offset: Offset(dx, 54 - hop),
      child: Transform.rotate(
        angle: math.sin(progress * math.pi * 4) * 0.5,
        child: Opacity(
          opacity: (1 - progress * 0.85).clamp(0.0, 1.0),
          child: const DominoChip(top: 1, bottom: 0, size: 26),
        ),
      ),
    );
  }
}

/// ختم «اتجلدتوا على نضيف» بتاع الفضيحة الكبرى.
class _CleanSweepStamp extends StatelessWidget {
  const _CleanSweepStamp();

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.14,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.danger, width: 3),
          borderRadius: BorderRadius.circular(8),
          color: AppColors.danger.withValues(alpha: 0.12),
        ),
        child: const Text(
          'اتجلدتوا على نضيف',
          style: TextStyle(
            fontFamily: AppFonts.display,
            fontSize: 24,
            color: AppColors.danger,
          ),
        ),
      ),
    );
  }
}
