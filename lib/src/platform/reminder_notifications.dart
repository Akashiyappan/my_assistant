import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Local scheduled notifications for calendar reminders.
class ReminderNotifications {
  ReminderNotifications._();

  static final ReminderNotifications instance = ReminderNotifications._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  Future<void> _initialize() => _ready ??= _initializeOnce();

  Future<void> _initializeOnce() async {
    tz_data.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );
  }

  Future<bool> requestPermission() async {
    await _initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      await android.requestNotificationsPermission();
      final notificationsEnabled =
          await android.areNotificationsEnabled() ?? false;
      if (!notificationsEnabled) return false;
      if (!await _canScheduleExactAlarms(android, requestPermission: true)) {
        debugPrint(
          'Exact alarm access is unavailable; reminders use Android inexact scheduling.',
        );
      }
      return true;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return await ios?.requestPermissions(alert: true, sound: true) ?? false;
  }

  Future<bool> schedule({
    required String id,
    required String title,
    required DateTime scheduledAt,
    int vibrationSeconds = 5,
    String priority = 'normal',
  }) async {
    await _initialize();
    if (!await requestPermission()) return false;
    await _plugin.zonedSchedule(
      id: _notificationId(id),
      title: title,
      body: 'Your scheduled reminder is due.',
      scheduledDate: tz.TZDateTime.from(scheduledAt.toUtc(), tz.UTC),
      notificationDetails: _details(
        vibrationSeconds: vibrationSeconds,
        priority: priority,
      ),
      androidScheduleMode: await _scheduleMode(),
      payload: id,
    );
    return true;
  }

  Future<void> cancel(String id) async {
    await _initialize();
    await _plugin.cancel(id: _notificationId(id));
  }

  Future<void> rescheduleAll(
    Iterable<
      ({
        String id,
        String title,
        DateTime scheduledAt,
        int vibrationSeconds,
        String priority,
      })
    >
    reminders,
  ) async {
    await _initialize();
    try {
      final pending = await _plugin.pendingNotificationRequests();
      final pendingIds = pending.map((request) => request.id).toSet();
      for (final reminder in reminders) {
        if (!reminder.scheduledAt.isAfter(DateTime.now())) continue;
        final notificationId = _notificationId(reminder.id);
        if (pendingIds.contains(notificationId)) {
          await _plugin.cancel(id: notificationId);
        }
        await _scheduleWithoutPermissionPrompt(
          id: reminder.id,
          title: reminder.title,
          scheduledAt: reminder.scheduledAt,
          vibrationSeconds: reminder.vibrationSeconds,
          priority: reminder.priority,
        );
      }
    } catch (error) {
      debugPrint('Could not restore scheduled reminders: $error');
    }
  }

  Future<void> _scheduleWithoutPermissionPrompt({
    required String id,
    required String title,
    required DateTime scheduledAt,
    required int vibrationSeconds,
    required String priority,
  }) async {
    await _plugin.zonedSchedule(
      id: _notificationId(id),
      title: title,
      body: 'Your scheduled reminder is due.',
      scheduledDate: tz.TZDateTime.from(scheduledAt.toUtc(), tz.UTC),
      notificationDetails: _details(
        vibrationSeconds: vibrationSeconds,
        priority: priority,
      ),
      androidScheduleMode: await _scheduleMode(),
      payload: id,
    );
  }

  NotificationDetails _details({
    required int vibrationSeconds,
    required String priority,
  }) {
    final duration = vibrationSeconds.clamp(0, 15).toInt();
    final importance = switch (priority) {
      'low' => Importance.low,
      'high' => Importance.high,
      _ => Importance.defaultImportance,
    };
    final notificationPriority = switch (priority) {
      'low' => Priority.low,
      'high' => Priority.high,
      _ => Priority.defaultPriority,
    };
    final interruptionLevel = switch (priority) {
      'low' => InterruptionLevel.passive,
      _ => InterruptionLevel.active,
    };
    return NotificationDetails(
      android: AndroidNotificationDetails(
        'smart_reminders_${priority}_v$duration',
        'Reminders · ${priority[0].toUpperCase()}${priority.substring(1)} · ${duration}s vibration',
        channelDescription:
            'Scheduled reminders with $priority priority and a $duration second vibration setting.',
        importance: importance,
        priority: notificationPriority,
        category: AndroidNotificationCategory.reminder,
        enableVibration: duration > 0,
        vibrationPattern: duration == 0
            ? null
            : Int64List.fromList([0, duration * 1000]),
      ),
      iOS: DarwinNotificationDetails(
        presentSound: priority != 'low',
        interruptionLevel: interruptionLevel,
      ),
    );
  }

  Future<AndroidScheduleMode> _scheduleMode() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null ||
        !await _canScheduleExactAlarms(android, requestPermission: false)) {
      return AndroidScheduleMode.inexactAllowWhileIdle;
    }
    return AndroidScheduleMode.exactAllowWhileIdle;
  }

  Future<bool> _canScheduleExactAlarms(
    AndroidFlutterLocalNotificationsPlugin android, {
    required bool requestPermission,
  }) async {
    if (await android.canScheduleExactNotifications() ?? false) return true;
    if (!requestPermission) return false;
    await android.requestExactAlarmsPermission();
    return await android.canScheduleExactNotifications() ?? false;
  }

  int _notificationId(String id) => int.parse(id) & 0x7fffffff;
}
