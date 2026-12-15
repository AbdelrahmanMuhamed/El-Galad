import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// إشعار اختياري مساء الجمعة بتقرير الأسبوع.
/// محلي بالكامل — مفيش سيرفر ولا إنترنت.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const _weeklyId = 1;
  static const _channelId = 'weekly_report';

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> _init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();

    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _ready = true;
  }

  /// بيطلب إذن الإشعارات. بيرجّع false لو المستخدم رفض.
  Future<bool> requestPermission() async {
    await _init();
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        return await android.requestNotificationsPermission() ?? false;
      }

      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) {
        return await ios.requestPermissions(alert: true, sound: true) ?? false;
      }
    } on Object catch (e) {
      debugPrint('مشكلة في طلب إذن الإشعارات: $e');
    }
    return false;
  }

  /// بيجدول إشعار أسبوعي كل جمعة الساعة 8 بالليل بتوقيت الجهاز.
  Future<void> scheduleWeekly() async {
    await _init();
    await cancelWeekly();

    try {
      await _plugin.zonedSchedule(
        _weeklyId,
        'تقرير الأسبوع جاهز',
        'شوف مين جلاد الأسبوع ومين زبون الكرباج.',
        _nextFridayEvening(),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            'التقرير الأسبوعي',
            channelDescription: 'تذكير مساء الجمعة بترتيب الفرق.',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        // بيتكرر كل أسبوع في نفس اليوم والساعة.
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    } on Object catch (e) {
      // الجهاز ممكن يمنع الجدولة؛ ده ما يكسرش التطبيق.
      debugPrint('مشكلة في جدولة الإشعار: $e');
    }
  }

  Future<void> cancelWeekly() async {
    await _init();
    try {
      await _plugin.cancel(_weeklyId);
    } on Object catch (e) {
      debugPrint('مشكلة في إلغاء الإشعار: $e');
    }
  }

  /// أقرب جمعة الساعة 8 مساءً. لو النهارده جمعة وفات الميعاد، بيروح للأسبوع الجاي.
  @visibleForTesting
  static tz.TZDateTime nextFridayEvening({DateTime? now}) =>
      _nextFridayEvening(now: now);

  static tz.TZDateTime _nextFridayEvening({DateTime? now}) {
    final current = now == null
        ? tz.TZDateTime.now(tz.local)
        : tz.TZDateTime.from(now, tz.local);

    var next = tz.TZDateTime(
      tz.local,
      current.year,
      current.month,
      current.day,
      20,
    );
    while (next.weekday != DateTime.friday || !next.isAfter(current)) {
      next = next.add(const Duration(days: 1));
    }
    return next;
  }
}
