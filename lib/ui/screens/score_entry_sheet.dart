import 'package:flutter/material.dart';

import '../../domain/match_state.dart';
import '../../domain/models.dart';
import '../../services/feedback_service.dart';
import '../../theme.dart';

/// لوحة أرقام كبيرة لإدخال نقاط الدور. بترجع الرقم، أو null لو اتلغت.
Future<int?> showScoreEntry({
  required BuildContext context,
  required String teamName,
  required FeedbackService feedback,
  int? initial,
  String? title,
}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => _ScoreEntrySheet(
      teamName: teamName,
      feedback: feedback,
      initial: initial,
      title: title,
    ),
  );
}

class _ScoreEntrySheet extends StatefulWidget {
  const _ScoreEntrySheet({
    required this.teamName,
    required this.feedback,
    this.initial,
    this.title,
  });

  final String teamName;
  final FeedbackService feedback;
  final int? initial;
  final String? title;

  @override
  State<_ScoreEntrySheet> createState() => _ScoreEntrySheetState();
}

class _ScoreEntrySheetState extends State<_ScoreEntrySheet> {
  late String _digits = widget.initial?.toString() ?? '';
  String? _error;

  int? get _value => _digits.isEmpty ? null : int.tryParse(_digits);

  void _press(String digit) {
    // أقصى 3 خانات — متوافق مع أقصى نقاط للدور.
    if (_digits.length >= 3) return;
    if (_digits.isEmpty && digit == '0') return; // مفيش دور بصفر
    setState(() {
      _digits += digit;
      _error = null;
    });
    widget.feedback.tap();
  }

  void _backspace() {
    if (_digits.isEmpty) return;
    setState(() {
      _digits = _digits.substring(0, _digits.length - 1);
      _error = null;
    });
    widget.feedback.tap();
  }

  void _clear() {
    setState(() {
      _digits = '';
      _error = null;
    });
    widget.feedback.tap();
  }

  void _confirm() {
    final check = MatchState.validatePoints(_value);
    switch (check) {
      case InvalidPoints(:final reason):
        setState(() => _error = reason);
      case ValidPoints(:final points):
        Navigator.pop(context, points);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                widget.title ?? 'نقاط ${widget.teamName}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: AppFonts.display,
                  fontSize: 24,
                  color: AppColors.accent,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                height: 84,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _error == null
                        ? AppColors.surfaceHigh
                        : AppColors.danger,
                    width: 1.6,
                  ),
                ),
                child: Text(
                  _digits.isEmpty ? '0' : _digits,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontFamily: AppFonts.display,
                    fontSize: 54,
                    color: _digits.isEmpty
                        ? AppColors.ivoryDim.withValues(alpha: 0.4)
                        : AppColors.ivory,
                  ),
                ),
              ),
              SizedBox(
                height: 26,
                child: _error == null
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            color: AppColors.danger,
                            fontSize: 13,
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 4),
              _Numpad(
                onDigit: _press,
                onBackspace: _backspace,
                onClear: _clear,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 60,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppColors.surfaceHigh),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => Navigator.pop(context),
                        child: const Text(
                          'إلغاء',
                          style: TextStyle(
                            color: AppColors.ivoryDim,
                            fontSize: 17,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 60,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _confirm,
                        icon: const Icon(Icons.check, size: 24),
                        label: const Text(
                          'تأكيد',
                          style: TextStyle(
                            fontFamily: AppFonts.display,
                            fontSize: 22,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Numpad extends StatelessWidget {
  const _Numpad({
    required this.onDigit,
    required this.onBackspace,
    required this.onClear,
  });

  final void Function(String digit) onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    // الأرقام تُرسم دائماً من الشمال لليمين، مهما كان اتجاه الواجهة.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
      children: [
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                for (final d in row) ...[
                  Expanded(child: _Key(label: d, onTap: () => onDigit(d))),
                  if (d != row.last) const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        Row(
          children: [
            Expanded(
              child: _Key(
                icon: Icons.clear,
                onTap: onClear,
                muted: true,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: _Key(label: '0', onTap: () => onDigit('0'))),
            const SizedBox(width: 8),
            Expanded(
              child: _Key(
                icon: Icons.backspace_outlined,
                onTap: onBackspace,
                muted: true,
              ),
            ),
          ],
        ),
      ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({this.label, this.icon, required this.onTap, this.muted = false});

  final String? label;
  final IconData? icon;
  final VoidCallback onTap;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: muted ? AppColors.background : AppColors.surfaceHigh,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          height: 62,
          child: Center(
            child: icon != null
                ? Icon(icon, color: AppColors.ivoryDim, size: 24)
                : Text(
                    label!,
                    style: const TextStyle(
                      fontFamily: AppFonts.display,
                      fontSize: 30,
                      color: AppColors.ivory,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
