import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme.dart';

/// شريط التقدم على شكل كرباج بيتفرد كل ما الفريق يقرّب من حد المكسب.
class WhipProgress extends StatelessWidget {
  const WhipProgress({
    super.key,
    required this.progress,
    this.color = AppColors.accent,
    this.height = 26,
  });

  /// من 0 لـ 1.
  final double progress;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: progress.clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) => CustomPaint(
          painter: _WhipPainter(progress: value, color: color),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _WhipPainter extends CustomPainter {
  _WhipPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.height / 2;

    // المسار الفاضي: خط باهت من اليمين للشمال (التطبيق عربي RTL).
    final track = Paint()
      ..color = AppColors.surfaceHigh
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(size.width, mid), Offset(0, mid), track);

    if (progress <= 0) {
      _drawHandle(canvas, size.width, mid);
      return;
    }

    // الكرباج بيبدأ من اليد على اليمين وبيتفرد ناحية الشمال.
    final travelled = size.width * progress;
    final tipX = size.width - travelled;

    final path = Path()..moveTo(size.width, mid);
    // الموجة بتهدى كل ما الكرباج يتفرد — شكل الحبل وهو بيتشد.
    final slack = (1 - progress) * size.height * 0.42;
    const waves = 2.2;
    const steps = 48;
    for (var i = 1; i <= steps; i++) {
      final t = i / steps;
      final x = size.width - travelled * t;
      final y = mid + math.sin(t * math.pi * waves) * slack * (1 - t * 0.35);
      path.lineTo(x, y);
    }

    final lash = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerRight,
        end: Alignment.centerLeft,
        colors: [color, color.withValues(alpha: 0.85)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, lash);

    // سن الكرباج
    canvas.drawCircle(
      Offset(tipX, mid + math.sin(math.pi * waves) * 0),
      3.4,
      Paint()..color = color,
    );

    _drawHandle(canvas, size.width, mid);
  }

  void _drawHandle(Canvas canvas, double x, double mid) {
    final handle = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(x - 7, mid), width: 16, height: 11),
      const Radius.circular(4),
    );
    canvas.drawRRect(handle, Paint()..color = AppColors.primary);
    canvas.drawRRect(
      handle,
      Paint()
        ..color = AppColors.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
  }

  @override
  bool shouldRepaint(_WhipPainter old) =>
      old.progress != progress || old.color != color;
}
