import 'package:el_galad/services/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
  });

  group('ميعاد تذكير الجمعة', () {
    test('من وسط الأسبوع بيروح لأقرب جمعة الساعة 8', () {
      // 15 ديسمبر 2026 = تلات
      final next = NotificationService.nextFridayEvening(
        now: DateTime(2026, 12, 15, 10),
      );
      expect(next.weekday, DateTime.friday);
      expect(next.day, 18);
      expect(next.hour, 20);
      expect(next.minute, 0);
    });

    test('يوم الجمعة قبل الميعاد بيفضل نفس اليوم', () {
      final next = NotificationService.nextFridayEvening(
        now: DateTime(2026, 12, 18, 9),
      );
      expect(next.day, 18);
      expect(next.hour, 20);
    });

    test('يوم الجمعة بعد الميعاد بيروح للأسبوع الجاي', () {
      final next = NotificationService.nextFridayEvening(
        now: DateTime(2026, 12, 18, 21),
      );
      expect(next.weekday, DateTime.friday);
      expect(next.day, 25);
    });

    test('الميعاد دايمًا في المستقبل', () {
      for (var day = 12; day <= 26; day++) {
        for (final hour in [0, 8, 19, 20, 23]) {
          final now = DateTime(2026, 12, day, hour);
          final next = NotificationService.nextFridayEvening(now: now);
          expect(next.isAfter(tz.TZDateTime.from(now, tz.local)), isTrue,
              reason: '$now');
          expect(next.weekday, DateTime.friday, reason: '$now');
        }
      }
    });
  });
}
