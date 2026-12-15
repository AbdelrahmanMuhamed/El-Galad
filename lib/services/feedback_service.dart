import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// الصوت والاهتزاز. بيحترم إعدادات المستخدم ووضع الصامت بتاع النظام.
class FeedbackService {
  FeedbackService({required this.soundOn, required this.vibrationOn});

  bool soundOn;
  bool vibrationOn;

  final AudioPlayer _player = AudioPlayer();

  Future<void> _play(String asset) async {
    if (!soundOn) return;
    try {
      // AudioContext بوضع ambient: التطبيق بيسكت لو الموبايل على صامت،
      // وما بيقطعش أي صوت شغال من تطبيق تاني.
      await _player.setAudioContext(
        AudioContext(
          iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
          android: AudioContextAndroid(
            usageType: AndroidUsageType.game,
            audioFocus: AndroidAudioFocus.none,
          ),
        ),
      );
      await _player.play(AssetSource(asset));
    } on Object catch (e) {
      // الصوت مش أهم من اللعب: لو فشل، الاحتفال بيكمل عادي.
      debugPrint('مشكلة في تشغيل الصوت: $e');
    }
  }

  Future<void> drumRoll() => _play('audio/drum.m4a');

  Future<void> whipCrack() async {
    await _play('audio/whip.m4a');
    await heavyShake();
  }

  Future<void> tap() async {
    if (!vibrationOn) return;
    await HapticFeedback.selectionClick();
  }

  Future<void> confirm() async {
    if (!vibrationOn) return;
    await HapticFeedback.mediumImpact();
  }

  /// اهتزازة الكرباج.
  Future<void> heavyShake() async {
    if (!vibrationOn) return;
    await HapticFeedback.heavyImpact();
    await Future<void>.delayed(const Duration(milliseconds: 90));
    await HapticFeedback.heavyImpact();
  }

  Future<void> dispose() => _player.dispose();
}
