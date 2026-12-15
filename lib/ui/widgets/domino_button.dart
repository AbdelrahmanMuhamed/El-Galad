import 'package:flutter/material.dart';

import '../../theme.dart';

/// زرار على شكل قطعة دومينو: نص فاصل في النص ونُقَط على الجنبين.
class DominoButton extends StatelessWidget {
  const DominoButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.filled = true,
    this.height = 68,
    this.color,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool filled;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final base = color ?? AppColors.primary;
    final background = filled ? base : AppColors.surface;
    final foreground = filled ? AppColors.ivory : base;

    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: Ink(
            height: height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: filled ? AppColors.accent.withValues(alpha: 0.55) : base,
                width: 2,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // الخط الفاصل بتاع قطعة الدومينو
                Center(
                  child: Container(
                    width: 1.5,
                    height: height * 0.52,
                    color: foreground.withValues(alpha: 0.22),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, color: foreground, size: 22),
                      const SizedBox(width: 10),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: AppFonts.display,
                          fontSize: 22,
                          color: foreground,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// قطعة دومينو صغيرة للزينة.
class DominoChip extends StatelessWidget {
  const DominoChip({super.key, this.top = 3, this.bottom = 4, this.size = 34});

  final int top;
  final int bottom;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size * 1.9,
      decoration: BoxDecoration(
        color: AppColors.ivory,
        borderRadius: BorderRadius.circular(size * 0.18),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      child: Column(
        children: [
          Expanded(child: _Pips(count: top, color: AppColors.background)),
          Container(height: 2, color: AppColors.background.withValues(alpha: 0.75)),
          Expanded(child: _Pips(count: bottom, color: AppColors.primary)),
        ],
      ),
    );
  }
}

class _Pips extends StatelessWidget {
  const _Pips({required this.count, required this.color});

  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final r = constraints.maxWidth * 0.11;
        return Padding(
          padding: EdgeInsets.all(constraints.maxWidth * 0.14),
          child: GridView.count(
            crossAxisCount: count <= 1 ? 1 : 2,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var i = 0; i < count; i++)
                Center(
                  child: Container(
                    width: r * 2,
                    height: r * 2,
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
