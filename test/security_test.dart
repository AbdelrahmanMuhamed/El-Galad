import 'dart:convert';

import 'package:el_galad/data/match_repository.dart';
import 'package:el_galad/domain/match_state.dart';
import 'package:el_galad/domain/models.dart';
import 'package:el_galad/services/backup_service.dart';
import 'package:el_galad/services/lock_gate.dart';
import 'package:el_galad/services/pin_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// تكرار قليل عشان الاختبارات تجري بسرعة — التطبيق بيستخدم الافتراضي.
const fast = 1000;

void main() {
  group('الرقم السري', () {
    test('بيتخزن كبصمة مع ملح، مش كنص', () {
      final h = PinService.hashPin('1234', iterations: fast);
      expect(h.hash, isNot(contains('1234')));
      expect(h.salt, isNotEmpty);
      expect(h.iterations, fast);
    });

    test('نفس الرقم بملح مختلف بيدي بصمة مختلفة', () {
      final a = PinService.hashPin('1234', iterations: fast);
      final b = PinService.hashPin('1234', iterations: fast);
      expect(a.salt, isNot(b.salt));
      expect(a.hash, isNot(b.hash));
    });

    test('التحقق بيقبل الصح ويرفض الغلط', () {
      final h = PinService.hashPin('4821', iterations: fast);
      expect(PinService.verify('4821', h), isTrue);
      expect(PinService.verify('4822', h), isFalse);
      expect(PinService.verify('48210', h), isFalse);
      expect(PinService.verify('', h), isFalse);
    });

    test('شكل الرقم السري', () {
      expect(PinPolicy.isWellFormed('1234'), isTrue);
      expect(PinPolicy.isWellFormed('12345678'), isTrue);
      expect(PinPolicy.isWellFormed('123'), isFalse);
      expect(PinPolicy.isWellFormed('123456789'), isFalse);
      expect(PinPolicy.isWellFormed('12a4'), isFalse);
      expect(() => PinService.hashPin('12'), throwsArgumentError);
    });

    test('البصمة بتتخزن وترجع من JSON', () {
      final h = PinService.hashPin('9999', iterations: fast);
      final back = PinHash.fromJson(jsonDecode(jsonEncode(h.toJson())) as Map<String, Object?>);
      expect(back, isNotNull);
      expect(PinService.verify('9999', back!), isTrue);
      expect(PinHash.fromJson(null), isNull);
      expect(PinHash.fromJson({'salt': 'x'}), isNull, reason: 'بيانات ناقصة بترفض');
    });
  });

  group('قفل المحاولات', () {
    late PinHash stored;
    setUp(() => stored = PinService.hashPin('1111', iterations: fast));

    test('الصح بيعدي من أول مرة', () {
      expect(LockGate().attempt('1111', stored), isA<PinAccepted>());
    });

    test('محاولات غلط متكررة بتقفل الإدخال مؤقتًا', () {
      var now = DateTime(2026, 12, 15, 20);
      final gate = LockGate(clock: () => now);

      for (var i = 1; i < PinPolicy.maxAttempts; i++) {
        final r = gate.attempt('0000', stored);
        expect(r, isA<PinRejected>());
        expect((r as PinRejected).attemptsLeft, PinPolicy.maxAttempts - i);
      }

      final locked = gate.attempt('0000', stored);
      expect(locked, isA<PinLockedOut>());
      expect(gate.isLockedOut, isTrue);

      // وهو مقفول، حتى الرقم الصح ما بيعديش.
      expect(gate.attempt('1111', stored), isA<PinLockedOut>());

      // بعد ما المدة تعدي، الإدخال بيفتح تاني.
      now = now.add(const Duration(minutes: 1));
      expect(gate.isLockedOut, isFalse);
      expect(gate.attempt('1111', stored), isA<PinAccepted>());
    });

    test('مدة القفل بتزيد مع كل جولة فشل', () {
      expect(PinPolicy.lockoutFor(1), const Duration(seconds: 30));
      expect(PinPolicy.lockoutFor(2), const Duration(minutes: 1));
      expect(PinPolicy.lockoutFor(3), const Duration(minutes: 5));
      expect(PinPolicy.lockoutFor(4), const Duration(minutes: 15));
      expect(PinPolicy.lockoutFor(99), const Duration(minutes: 15), reason: 'بتقف عند 15 دقيقة');
    });

    test('النجاح بيصفّر كل حاجة', () {
      final gate = LockGate();
      gate.attempt('0000', stored);
      expect(gate.attemptsLeft, PinPolicy.maxAttempts - 1);
      gate.attempt('1111', stored);
      expect(gate.attemptsLeft, PinPolicy.maxAttempts);
    });
  });

  group('النسخة الاحتياطية', () {
    MatchRecord sample() {
      final state = MatchState(
        teamA: 'الحيتان',
        teamB: 'الأسود',
        rounds: const [
          Round(winner: TeamSide.a, points: 100),
          Round(winner: TeamSide.b, points: 40),
          Round(winner: TeamSide.a, points: 51),
        ],
      );
      return MatchRecord(
        id: 1,
        teamA: 'الحيتان',
        teamB: 'الأسود',
        state: state,
        startedAt: DateTime(2026, 12, 14, 21),
        finishedAt: DateTime(2026, 12, 14, 22),
        winner: TeamSide.a,
      );
    }

    test('التصدير والاسترجاع بيرجّعوا نفس النتايج', () {
      final raw = BackupService.export([sample()]);
      final result = BackupService.parse(raw);
      expect(result, isA<BackupValid>());

      final m = (result as BackupValid).matches.single;
      expect(m.state.teamA, 'الحيتان');
      expect(m.state.totalOf(TeamSide.a), 151);
      expect(m.state.totalOf(TeamSide.b), 40);
      expect(m.state.winner, TeamSide.a);
      expect(m.finishedAt, DateTime(2026, 12, 14, 22));
    });

    test('ملف فاضي أو مش JSON بيترفض من غير ما يكسر التطبيق', () {
      for (final bad in ['', 'مش جيسون خالص', '[]', '{}', 'null']) {
        expect(BackupService.parse(bad), isA<BackupInvalid>(), reason: bad);
      }
    });

    test('ملف من تطبيق تاني بيترفض', () {
      final raw = jsonEncode({'magic': 'something-else', 'version': 1, 'matches': []});
      final r = BackupService.parse(raw);
      expect(r, isA<BackupInvalid>());
      expect((r as BackupInvalid).reason, contains('جلاد الجلادين'));
    });

    test('ملف من نسخة أحدث بيترفض', () {
      final raw = jsonEncode({
        'magic': kBackupMagic,
        'version': kBackupFormatVersion + 1,
        'matches': [],
      });
      expect(BackupService.parse(raw), isA<BackupInvalid>());
    });

    Map<String, Object?> withMatch(Map<String, Object?> m) => {
          'magic': kBackupMagic,
          'version': kBackupFormatVersion,
          'matches': [m],
        };

    test('ملف متلعوب فيه بيترفض برسالة واضحة', () {
      final cases = <String, Map<String, Object?>>{
        'اسم ناقص': {'teamB': 'ب', 'winTarget': 151, 'startedAt': '2026-12-14T21:00:00', 'rounds': []},
        'اسم فاضي': {'teamA': '  ', 'teamB': 'ب', 'winTarget': 151, 'startedAt': '2026-12-14T21:00:00', 'rounds': []},
        'اسم طويل': {'teamA': 'ا' * 30, 'teamB': 'ب', 'winTarget': 151, 'startedAt': '2026-12-14T21:00:00', 'rounds': []},
        'حد مكسب سالب': {'teamA': 'أ', 'teamB': 'ب', 'winTarget': -5, 'startedAt': '2026-12-14T21:00:00', 'rounds': []},
        'تاريخ بايظ': {'teamA': 'أ', 'teamB': 'ب', 'winTarget': 151, 'startedAt': 'امبارح', 'rounds': []},
        'أدوار مش ليستة': {'teamA': 'أ', 'teamB': 'ب', 'winTarget': 151, 'startedAt': '2026-12-14T21:00:00', 'rounds': 5},
        'فريق دور مجهول': {
          'teamA': 'أ', 'teamB': 'ب', 'winTarget': 151, 'startedAt': '2026-12-14T21:00:00',
          'rounds': [{'winner': 'c', 'points': 10}],
        },
        'نقاط سالبة': {
          'teamA': 'أ', 'teamB': 'ب', 'winTarget': 151, 'startedAt': '2026-12-14T21:00:00',
          'rounds': [{'winner': 'a', 'points': -10}],
        },
        'نقاط نص': {
          'teamA': 'أ', 'teamB': 'ب', 'winTarget': 151, 'startedAt': '2026-12-14T21:00:00',
          'rounds': [{'winner': 'a', 'points': '20'}],
        },
      };

      cases.forEach((label, match) {
        final r = BackupService.parse(jsonEncode(withMatch(match)));
        expect(r, isA<BackupInvalid>(), reason: label);
        expect((r as BackupInvalid).reason, isNotEmpty, reason: label);
      });
    });

    test('ماتش مفتوح (من غير تاريخ نهاية) بيتقبل', () {
      final raw = jsonEncode(withMatch({
        'teamA': 'أ', 'teamB': 'ب', 'winTarget': 151,
        'startedAt': '2026-12-14T21:00:00', 'finishedAt': null,
        'rounds': [{'winner': 'a', 'points': 20}],
      }));
      final r = BackupService.parse(raw);
      expect(r, isA<BackupValid>());
      expect((r as BackupValid).matches.single.finishedAt, isNull);
    });
  });
}
