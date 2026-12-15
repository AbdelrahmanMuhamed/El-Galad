import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import '../../services/lock_gate.dart';
import '../../services/pin_service.dart';
import '../../services/settings_service.dart';
import '../../theme.dart';

/// بيطلب فتح القفل قبل فعل حسّاس.
/// بيجرب البصمة/الوش الأول، وبعدها الرقم السري كبديل.
Future<bool> askForUnlock({
  required BuildContext context,
  required ProtectedAction action,
  required AppSettings settings,
  required LockGate gate,
}) async {
  final pin = settings.pin;
  if (!settings.lockOn || pin == null) return true;

  if (settings.useBiometrics && !gate.isLockedOut) {
    final ok = await _tryBiometrics(action);
    if (ok) {
      gate.reset();
      return true;
    }
  }

  if (!context.mounted) return false;
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _PinDialog(action: action, stored: pin, gate: gate),
  );
  return result ?? false;
}

Future<bool> _tryBiometrics(ProtectedAction action) async {
  try {
    final auth = LocalAuthentication();
    if (!await auth.isDeviceSupported()) return false;
    if (!await auth.canCheckBiometrics) return false;

    return await auth.authenticate(
      localizedReason: 'عشان ${action.label}',
      biometricOnly: true,
      // الطلب يفضل قايم لو المستخدم خرج من التطبيق ورجع.
      persistAcrossBackgrounding: true,
    );
  } on Object {
    // الجهاز ما بيدعمش أو المستخدم رفض: بنرجع للرقم السري.
    return false;
  }
}

class _PinDialog extends StatefulWidget {
  const _PinDialog({
    required this.action,
    required this.stored,
    required this.gate,
  });

  final ProtectedAction action;
  final PinHash stored;
  final LockGate gate;

  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final _controller = TextEditingController();
  String? _message;
  bool _checking = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_checking) return;
    setState(() => _checking = true);

    // التحقق فيه PBKDF2 بتكرار عالي، فبنشيله برّه خيط الواجهة.
    final result = await Future(
      () => widget.gate.attempt(_controller.text, widget.stored),
    );
    if (!mounted) return;

    switch (result) {
      case PinAccepted():
        Navigator.pop(context, true);
      case PinRejected(:final attemptsLeft):
        setState(() {
          _checking = false;
          _message = 'رقم غلط. فاضل $attemptsLeft محاولات.';
          _controller.clear();
        });
      case PinLockedOut(:final until):
        final mins = until.difference(DateTime.now()).inMinutes;
        final secs = until.difference(DateTime.now()).inSeconds;
        setState(() {
          _checking = false;
          _message = mins >= 1
              ? 'الإدخال اتقفل $mins دقيقة.'
              : 'الإدخال اتقفل $secs ثانية.';
          _controller.clear();
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(
        widget.action.label,
        style: const TextStyle(fontFamily: AppFonts.display, fontSize: 22),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'اكتب الرقم السري.',
            style: TextStyle(color: AppColors.ivoryDim),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            autofocus: true,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: PinPolicy.maxLength,
            textAlign: TextAlign.center,
            enabled: !_checking,
            onSubmitted: (_) => _submit(),
            style: const TextStyle(fontSize: 26, letterSpacing: 8),
            decoration: const InputDecoration(counterText: ''),
          ),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _message!,
                style: const TextStyle(color: AppColors.danger, fontSize: 13),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _checking ? null : () => Navigator.pop(context, false),
          child: const Text('إلغاء', style: TextStyle(color: AppColors.ivoryDim)),
        ),
        FilledButton(
          onPressed: _checking ? null : _submit,
          child: _checking
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('تأكيد'),
        ),
      ],
    );
  }
}
