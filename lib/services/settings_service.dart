import 'dart:convert';

import 'package:meta/meta.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/models.dart';
import 'pin_service.dart';

/// إعدادات التطبيق. محفوظة محليًا، ومفيش منها أي نسخة بره الجهاز.
@immutable
class AppSettings {
  const AppSettings({
    this.soundOn = true,
    this.vibrationOn = true,
    this.winTarget = kDefaultWinTarget,
    this.lockOn = false,
    this.useBiometrics = true,
    this.pin,
    this.weeklyReminderOn = false,
  });

  final bool soundOn;
  final bool vibrationOn;
  final int winTarget;

  /// القفل الاختياري على الأفعال الحسّاسة بس — التسجيل العادي بيفضل مفتوح.
  final bool lockOn;
  final bool useBiometrics;
  final PinHash? pin;

  /// إشعار اختياري مساء الجمعة بالتقرير الأسبوعي.
  final bool weeklyReminderOn;

  bool get hasPin => pin != null;

  /// القفل ما ينفعش يشتغل من غير رقم سري احتياطي.
  bool get lockReady => lockOn && hasPin;

  AppSettings copyWith({
    bool? soundOn,
    bool? vibrationOn,
    int? winTarget,
    bool? lockOn,
    bool? useBiometrics,
    PinHash? pin,
    bool clearPin = false,
    bool? weeklyReminderOn,
  }) =>
      AppSettings(
        soundOn: soundOn ?? this.soundOn,
        vibrationOn: vibrationOn ?? this.vibrationOn,
        winTarget: winTarget ?? this.winTarget,
        lockOn: lockOn ?? this.lockOn,
        useBiometrics: useBiometrics ?? this.useBiometrics,
        pin: clearPin ? null : (pin ?? this.pin),
        weeklyReminderOn: weeklyReminderOn ?? this.weeklyReminderOn,
      );
}

/// أقل وأكبر حد مكسب مسموح بيه.
const int kMinWinTarget = 25;
const int kMaxWinTarget = 500;

abstract final class SettingsKeys {
  static const sound = 'sound_on';
  static const vibration = 'vibration_on';
  static const winTarget = 'win_target';
  static const lock = 'lock_on';
  static const biometrics = 'use_biometrics';
  static const pin = 'pin_hash';
  static const weeklyReminder = 'weekly_reminder_on';
}

class SettingsService {
  SettingsService(this._prefs);

  final SharedPreferences _prefs;

  static Future<SettingsService> create() async =>
      SettingsService(await SharedPreferences.getInstance());

  AppSettings load() {
    final rawPin = _prefs.getString(SettingsKeys.pin);
    PinHash? pin;
    if (rawPin != null) {
      try {
        pin = PinHash.fromJson(jsonDecode(rawPin) as Map<String, Object?>);
      } on FormatException {
        pin = null; // بيانات بايظة: نتعامل كأن مفيش رقم سري بدل ما التطبيق يقع
      }
    }

    return AppSettings(
      soundOn: _prefs.getBool(SettingsKeys.sound) ?? true,
      vibrationOn: _prefs.getBool(SettingsKeys.vibration) ?? true,
      winTarget: _clampTarget(_prefs.getInt(SettingsKeys.winTarget) ?? kDefaultWinTarget),
      lockOn: _prefs.getBool(SettingsKeys.lock) ?? false,
      useBiometrics: _prefs.getBool(SettingsKeys.biometrics) ?? true,
      pin: pin,
      weeklyReminderOn: _prefs.getBool(SettingsKeys.weeklyReminder) ?? false,
    );
  }

  Future<void> save(AppSettings s) async {
    await _prefs.setBool(SettingsKeys.sound, s.soundOn);
    await _prefs.setBool(SettingsKeys.vibration, s.vibrationOn);
    await _prefs.setInt(SettingsKeys.winTarget, _clampTarget(s.winTarget));
    await _prefs.setBool(SettingsKeys.lock, s.lockOn);
    await _prefs.setBool(SettingsKeys.biometrics, s.useBiometrics);
    await _prefs.setBool(SettingsKeys.weeklyReminder, s.weeklyReminderOn);

    final pin = s.pin;
    if (pin == null) {
      await _prefs.remove(SettingsKeys.pin);
    } else {
      await _prefs.setString(SettingsKeys.pin, jsonEncode(pin.toJson()));
    }
  }

  static int _clampTarget(int value) => value.clamp(kMinWinTarget, kMaxWinTarget);
}
