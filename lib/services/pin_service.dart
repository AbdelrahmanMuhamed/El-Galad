import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// الرقم السري بيتخزن كبصمة (hash) مع ملح، مش كنص.
/// حتى لو حد فتح التخزين، مش هيقدر يطلع الرقم منه.
class PinHash {
  const PinHash({required this.salt, required this.hash, required this.iterations});

  final String salt;
  final String hash;
  final int iterations;

  Map<String, Object?> toJson() =>
      {'salt': salt, 'hash': hash, 'iterations': iterations};

  static PinHash? fromJson(Map<String, Object?>? json) {
    if (json == null) return null;
    final salt = json['salt'];
    final hash = json['hash'];
    final iterations = json['iterations'];
    if (salt is! String || hash is! String || iterations is! int) return null;
    return PinHash(salt: salt, hash: hash, iterations: iterations);
  }
}

/// نتيجة محاولة فتح القفل.
sealed class PinAttempt {
  const PinAttempt();
}

class PinAccepted extends PinAttempt {
  const PinAccepted();
}

class PinRejected extends PinAttempt {
  const PinRejected(this.attemptsLeft);
  final int attemptsLeft;
}

/// الإدخال اتقفل مؤقتًا بعد محاولات غلط متكررة.
class PinLockedOut extends PinAttempt {
  const PinLockedOut(this.until);
  final DateTime until;

  Duration remaining(DateTime now) {
    final left = until.difference(now);
    return left.isNegative ? Duration.zero : left;
  }
}

abstract final class PinPolicy {
  static const minLength = 4;
  static const maxLength = 8;

  /// عدد المحاولات قبل ما الإدخال يتقفل.
  static const maxAttempts = 5;

  /// مدة القفل بتزيد مع كل جولة فشل، لحد 15 دقيقة.
  static Duration lockoutFor(int lockoutRound) {
    const steps = [
      Duration(seconds: 30),
      Duration(minutes: 1),
      Duration(minutes: 5),
      Duration(minutes: 15),
    ];
    final i = (lockoutRound - 1).clamp(0, steps.length - 1);
    return steps[i];
  }

  static bool isWellFormed(String pin) =>
      pin.length >= minLength &&
      pin.length <= maxLength &&
      RegExp(r'^\d+$').hasMatch(pin);
}

/// PBKDF2-HMAC-SHA256. تكرار كافي يخلي التجريب الأعمى بطيء.
abstract final class PinService {
  static const defaultIterations = 100000;

  static String _randomSalt() {
    final rng = Random.secure();
    return base64Url.encode(List<int>.generate(16, (_) => rng.nextInt(256)));
  }

  static PinHash hashPin(String pin, {int iterations = defaultIterations, String? salt}) {
    if (!PinPolicy.isWellFormed(pin)) {
      throw ArgumentError(
        'الرقم السري لازم يكون من ${PinPolicy.minLength} لـ ${PinPolicy.maxLength} أرقام.',
      );
    }
    final s = salt ?? _randomSalt();
    final derived = _pbkdf2(
      password: utf8.encode(pin),
      salt: base64Url.decode(s),
      iterations: iterations,
      length: 32,
    );
    return PinHash(salt: s, hash: base64Url.encode(derived), iterations: iterations);
  }

  /// مقارنة بزمن ثابت — ما بتسربش معلومات من سرعة الرد.
  static bool verify(String pin, PinHash stored) {
    if (!PinPolicy.isWellFormed(pin)) return false;
    final candidate = hashPin(pin, iterations: stored.iterations, salt: stored.salt);
    return _constantTimeEquals(candidate.hash, stored.hash);
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  static Uint8List _pbkdf2({
    required List<int> password,
    required List<int> salt,
    required int iterations,
    required int length,
  }) {
    final hmac = Hmac(sha256, password);
    final out = BytesBuilder();
    var block = 1;

    while (out.length < length) {
      final first = hmac.convert([...salt, ..._intToBytes(block)]).bytes;
      var u = first;
      final acc = Uint8List.fromList(first);
      for (var i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < acc.length; j++) {
          acc[j] ^= u[j];
        }
      }
      out.add(acc);
      block++;
    }
    return Uint8List.fromList(out.takeBytes().sublist(0, length));
  }

  static List<int> _intToBytes(int value) =>
      [(value >> 24) & 0xff, (value >> 16) & 0xff, (value >> 8) & 0xff, value & 0xff];
}
