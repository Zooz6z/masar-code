import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../models/track_models.dart';

class SmartNotificationService {
  static final SmartNotificationService instance = SmartNotificationService._();
  SmartNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    tz.initializeTimeZones();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);
    await _plugin.initialize(initSettings);

    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();

    _initialized = true;
  }

  Future<void> scheduleDailySmartReminder({
    required SmartNotificationSettings settings,
    required LearningTrack activeTrack,
    TrackLesson? nextLesson,
  }) async {
    await initialize();
    await _plugin.cancel(1001);

    if (!settings.enabled) return;

    final title = settings.examMode
        ? 'وضع الامتحانات • 20 دقيقة خفيفة في ${activeTrack.name}'
        : 'وقت جلسة ${activeTrack.name} اليومية!';

    final body = nextLesson != null
        ? 'الدرس الجاي: ${nextLesson.title} — افتح مسار كود وكمل الـ Streak بتاعك.'
        : 'مراجعة سريعة وحل مسألة جديدة في ${activeTrack.name} عشان تحافظ على الـ Streak.';

    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      settings.hour,
      settings.minute,
    );
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    const androidDetails = AndroidNotificationDetails(
      'masar_smart_study',
      'إشعارات المذاكرة الذكية',
      channelDescription: 'تذكيرات يومية ذكية متكيفة مع مسارك ووضع الامتحانات',
      importance: Importance.high,
      priority: Priority.high,
    );

    await _plugin.zonedSchedule(
      1001,
      title,
      body,
      scheduled,
      const NotificationDetails(android: androidDetails),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> showInstantPreview({
    required SmartNotificationSettings settings,
    required LearningTrack activeTrack,
    TrackLesson? nextLesson,
  }) async {
    await initialize();
    final modeLabel = settings.examMode ? 'وضع الامتحانات (20 د)' : 'الوضع الكامل (2–3 س)';
    final body = nextLesson != null
        ? '$modeLabel • الخطوة الجاية: ${nextLesson.title}'
        : '$modeLabel • يلا نحل مسألة جديدة في ${activeTrack.name}!';

    const androidDetails = AndroidNotificationDetails(
      'masar_smart_study',
      'إشعارات المذاكرة الذكية',
      channelDescription: 'تذكيرات يومية ذكية متكيفة مع مسارك ووضع الامتحانات',
      importance: Importance.high,
      priority: Priority.high,
    );

    await _plugin.show(
      1002,
      'مسار كود • ${activeTrack.name}',
      body,
      const NotificationDetails(android: androidDetails),
    );
  }
}
