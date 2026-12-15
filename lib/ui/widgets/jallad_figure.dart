import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme.dart';

/// شخصية الجلاد — مرسومة بالكامل بالكود، فمفيش ملفات صور ولا ترخيص.
/// شنب ضخم، قناع، عضلات منفوخة، وصديري مكتوب عليه اسم الفريق الكسبان.
///
/// [whipSwing] من 0 (الكرباج لسه فوق) لـ 1 (اللسعة خلصت).
class JalladFigure extends StatelessWidget {
  const JalladFigure({
    super.key,
    required this.teamName,
    this.whipSwing = 0,
    this.size = 260,
  });

  final String teamName;
  final double whipSwing;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 1.15,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size * 1.15),
            painter: _JalladPainter(whipSwing: whipSwing),
          ),
          // اسم الفريق على الصديري
          Positioned(
            top: size * 0.70,
            child: SizedBox(
              width: size * 0.46,
              child: FittedBox(
                child: Text(
                  teamName,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: AppFonts.display,
                    fontSize: 28,
                    color: AppColors.accent,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _JalladPainter extends CustomPainter {
  _JalladPainter({required this.whipSwing});

  final double whipSwing;

  static const _skin = Color(0xFFC98A52);
  static const _skinDark = Color(0xFFA86E3C);
  static const _mask = Color(0xFF23201E);
  static const _vest = Color(0xFF7E1A22);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;

    final skin = Paint()..color = _skin;
    final skinShade = Paint()..color = _skinDark;
    final mask = Paint()..color = _mask;

    // ── الرجلين ──
    final legs = Paint()..color = const Color(0xFF2E2825);
    for (final dx in [-0.11, 0.11]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx + w * dx, h * 0.90),
            width: w * 0.17,
            height: h * 0.22,
          ),
          Radius.circular(w * 0.05),
        ),
        legs,
      );
    }

    // ── الجذع والعضلات ──
    final torso = Path()
      ..moveTo(cx - w * 0.26, h * 0.52)
      ..quadraticBezierTo(cx - w * 0.30, h * 0.70, cx - w * 0.17, h * 0.82)
      ..lineTo(cx + w * 0.17, h * 0.82)
      ..quadraticBezierTo(cx + w * 0.30, h * 0.70, cx + w * 0.26, h * 0.52)
      ..quadraticBezierTo(cx, h * 0.46, cx - w * 0.26, h * 0.52)
      ..close();
    canvas.drawPath(torso, skin);

    // خط العضلات في النص
    canvas.drawLine(
      Offset(cx, h * 0.56),
      Offset(cx, h * 0.78),
      Paint()
        ..color = _skinDark.withValues(alpha: 0.6)
        ..strokeWidth = 2,
    );
    // الصدر
    for (final dx in [-0.12, 0.12]) {
      canvas.drawCircle(Offset(cx + w * dx, h * 0.58), w * 0.095, skinShade);
      canvas.drawCircle(Offset(cx + w * dx, h * 0.575), w * 0.085, skin);
    }

    // ── الصديري ──
    final vest = Path()
      ..moveTo(cx - w * 0.17, h * 0.63)
      ..lineTo(cx + w * 0.17, h * 0.63)
      ..lineTo(cx + w * 0.15, h * 0.84)
      ..lineTo(cx - w * 0.15, h * 0.84)
      ..close();
    canvas.drawPath(vest, Paint()..color = _vest);
    canvas.drawPath(
      vest,
      Paint()
        ..color = AppColors.accent.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );

    // ── الدراع الشمال (ثابت على الوسط) ──
    _arm(canvas, Offset(cx - w * 0.26, h * 0.56), Offset(cx - w * 0.34, h * 0.74),
        w, skin);

    // ── الدراع اليمين: بيتحرك مع لسعة الكرباج ──
    final swing = Curves.easeOutBack.transform(whipSwing.clamp(0.0, 1.0));
    final angle = math.pi * (-0.55 + 0.75 * swing);
    final shoulder = Offset(cx + w * 0.26, h * 0.56);
    final hand = shoulder + Offset(math.cos(angle) * w * 0.30, math.sin(angle) * w * 0.30);
    _arm(canvas, shoulder, hand, w, skin);

    // ── الكرباج ──
    _whip(canvas, hand, w, h, swing);

    // ── الرقبة والراس ──
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, h * 0.47), width: w * 0.13, height: h * 0.07),
        Radius.circular(w * 0.03),
      ),
      skinShade,
    );
    canvas.drawCircle(Offset(cx, h * 0.33), w * 0.165, skin);

    // القناع: بيغطي نص الوش الفوقاني
    final maskPath = Path()
      ..addArc(
        Rect.fromCircle(center: Offset(cx, h * 0.33), radius: w * 0.166),
        math.pi,
        math.pi,
      )
      ..lineTo(cx + w * 0.166, h * 0.355)
      ..lineTo(cx - w * 0.166, h * 0.355)
      ..close();
    canvas.drawPath(maskPath, mask);

    // فتحتين العينين
    for (final dx in [-0.062, 0.062]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx + w * dx, h * 0.315),
          width: w * 0.055,
          height: w * 0.032,
        ),
        Paint()..color = AppColors.ivory,
      );
      canvas.drawCircle(
        Offset(cx + w * dx, h * 0.315),
        w * 0.014,
        Paint()..color = AppColors.background,
      );
    }

    // ── الشنب الضخم ──
    final moustache = Path()
      ..moveTo(cx - w * 0.135, h * 0.368)
      ..quadraticBezierTo(cx - w * 0.07, h * 0.345, cx, h * 0.378)
      ..quadraticBezierTo(cx + w * 0.07, h * 0.345, cx + w * 0.135, h * 0.368)
      ..quadraticBezierTo(cx + w * 0.085, h * 0.425, cx, h * 0.405)
      ..quadraticBezierTo(cx - w * 0.085, h * 0.425, cx - w * 0.135, h * 0.368)
      ..close();
    canvas.drawPath(moustache, Paint()..color = const Color(0xFF17120F));
  }

  void _arm(Canvas canvas, Offset from, Offset to, double w, Paint skin) {
    canvas.drawLine(
      from,
      to,
      Paint()
        ..color = skin.color
        ..strokeWidth = w * 0.11
        ..strokeCap = StrokeCap.round,
    );
    // العضلة المنفوخة
    final biceps = Offset.lerp(from, to, 0.42)!;
    canvas.drawCircle(biceps, w * 0.075, skin);
    canvas.drawCircle(to, w * 0.055, Paint()..color = _skinDark);
  }

  void _whip(Canvas canvas, Offset hand, double w, double h, double swing) {
    // قبل اللسعة الكرباج ملفوف لفوق، وبعدها بيتفرد لتحت.
    final path = Path()..moveTo(hand.dx, hand.dy);
    const steps = 26;
    final reach = w * (0.30 + 0.45 * swing);
    for (var i = 1; i <= steps; i++) {
      final t = i / steps;
      final lift = (1 - swing) * -h * 0.30 * math.sin(t * math.pi);
      final drop = swing * h * 0.22 * t * t;
      final x = hand.dx + reach * t * (0.55 + 0.45 * swing);
      final y = hand.dy + lift + drop + math.sin(t * math.pi * 1.6) * h * 0.05 * (1 - swing);
      path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF6B4A2A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.022
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_JalladPainter old) => old.whipSwing != whipSwing;
}
