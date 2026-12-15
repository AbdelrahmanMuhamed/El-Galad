import 'pin_service.dart';

/// الأفعال اللي القفل الاختياري بيحميها.
/// التسجيل العادي مفتوح دايمًا عشان ما يبطّأش اللعب.
enum ProtectedAction {
  editRound('تعديل دور'),
  deleteRound('مسح دور'),
  clearHistory('مسح السجل'),
  changeWinTarget('تغيير حد المكسب'),
  importBackup('استرجاع نسخة احتياطية');

  const ProtectedAction(this.label);
  final String label;
}

/// بيمسك عدّاد المحاولات الغلط والقفل المؤقت.
/// منفصل عن أي تخزين عشان يتختبر لوحده.
class LockGate {
  LockGate({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  int _failures = 0;
  int _lockoutRound = 0;
  DateTime? _lockedUntil;

  bool get isLockedOut {
    final until = _lockedUntil;
    if (until == null) return false;
    if (!_clock().isBefore(until)) {
      // القفل خلص — نرجّع العدّاد ونسيب جولة القفل زي ما هي
      // عشان الجولة الجاية تبقى أطول.
      _lockedUntil = null;
      _failures = 0;
      return false;
    }
    return true;
  }

  DateTime? get lockedUntil => isLockedOut ? _lockedUntil : null;

  int get attemptsLeft => PinPolicy.maxAttempts - _failures;

  /// بيجرب الرقم السري ويحدّث حالة القفل.
  PinAttempt attempt(String pin, PinHash stored) {
    if (isLockedOut) return PinLockedOut(_lockedUntil!);

    if (PinService.verify(pin, stored)) {
      reset();
      return const PinAccepted();
    }

    _failures++;
    if (_failures >= PinPolicy.maxAttempts) {
      _lockoutRound++;
      _lockedUntil = _clock().add(PinPolicy.lockoutFor(_lockoutRound));
      return PinLockedOut(_lockedUntil!);
    }
    return PinRejected(attemptsLeft);
  }

  /// بعد نجاح (بالرقم أو بالبصمة) كل حاجة ترجع لأصلها.
  void reset() {
    _failures = 0;
    _lockoutRound = 0;
    _lockedUntil = null;
  }
}
