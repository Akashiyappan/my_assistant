import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../core/journey.dart';
import '../core/ports.dart';
import 'ios_journey_bridge.dart';

/// Notification based alerts. On Android the alarm itself is a looping
/// notification on the alarm audio stream. On iOS the alarm is raised natively
/// so that the Dart and region monitoring paths share one duplicate guard.
class NotificationAlerts implements JourneyAlerts {
  static const int _alarmId = 1;
  static const int _problemId = 2;
  static const int _watchdogId = 3;
  static const int _stoppedId = 4;

  /// Android's `Notification.FLAG_INSISTENT`: repeat sound and vibration until
  /// the user responds.
  static const int _flagInsistent = 4;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  /// iOS replays the sound on every post, so only the first failure is posted.
  bool _problemShown = false;

  bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;

  Future<void> _initialize() => _ready ??= _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestSoundPermission: false,
        requestBadgePermission: false,
      ),
    ),
  );

  /// Must be called from a visible screen. Returns whether notifications,
  /// without which no alarm can be raised, are allowed.
  Future<bool> requestPermissions() async {
    await _initialize();
    if (_isAndroid) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()!;
      await android.requestNotificationsPermission();
      if (!(await android.areNotificationsEnabled() ?? false)) return false;
      await android.requestFullScreenIntentPermission();
      return true;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return await ios?.requestPermissions(alert: true, sound: true) ?? false;
  }

  @override
  Future<void> ring(Journey journey) async {
    await _initialize();
    await _plugin.cancel(id: _watchdogId);
    final title = 'Wake up! Near ${journey.destination.name}';
    final distance = journey.lastDistanceMeters;
    final body = distance == null
        ? 'You are within ${(journey.alarmRadiusMeters / 1000).toStringAsFixed(journey.alarmRadiusMeters % 1000 == 0 ? 0 : 1)} km of your destination.'
        : '${(distance / 1000).toStringAsFixed(1)} km to your destination.';
    if (!_isAndroid) {
      await IosJourneyBridge.ring(journey.id, title, body);
      return;
    }
    await _plugin.show(
      id: _alarmId,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'destination_alarm',
          'Destination alarm',
          channelDescription: 'The loud alarm raised near your destination.',
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
          visibility: NotificationVisibility.public,
          sound: const UriAndroidNotificationSound(
            'content://settings/system/alarm_alert',
          ),
          audioAttributesUsage: AudioAttributesUsage.alarm,
          enableVibration: true,
          vibrationPattern: Int64List.fromList([0, 1000, 500, 1000, 500]),
          additionalFlags: Int32List.fromList([_flagInsistent]),
          fullScreenIntent: true,
          ongoing: true,
          autoCancel: false,
        ),
      ),
    );
  }

  static const NotificationDetails _warning = NotificationDetails(
    android: AndroidNotificationDetails(
      'journey_warnings',
      'Journey warnings',
      channelDescription: 'Problems that may stop the alarm from working.',
      importance: Importance.high,
      priority: Priority.high,
      onlyAlertOnce: true,
    ),
    iOS: DarwinNotificationDetails(presentSound: true),
  );

  @override
  Future<void> showProblem(String message) async {
    await _initialize();
    if (!_isAndroid && _problemShown) return;
    _problemShown = true;
    await _plugin.show(
      id: _problemId,
      title: 'Journey alarm needs attention',
      body: message,
      notificationDetails: _warning,
    );
  }

  @override
  Future<void> clearProblem() async {
    await _initialize();
    _problemShown = false;
    await _plugin.cancel(id: _problemId);
    await _plugin.cancel(id: _stoppedId);
  }

  /// Android only. iOS suspends the app by design, so a missed check there is
  /// normal and region monitoring covers it.
  @override
  Future<void> armWatchdog(DateTime deadline) async {
    if (!_isAndroid) return;
    await _initialize();
    await _plugin.zonedSchedule(
      id: _watchdogId,
      title: 'Journey alarm may have stopped',
      body: 'Location has not been checked on time. Open the app now.',
      scheduledDate: tz.TZDateTime.from(deadline, tz.UTC),
      notificationDetails: _warning,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  @override
  Future<void> showMonitoringStopped() async {
    await _initialize();
    await _plugin.show(
      id: _stoppedId,
      title: 'Journey alarm interrupted',
      body: 'Monitoring was stopped by the system. Open the app to resume.',
      notificationDetails: _warning,
    );
  }

  @override
  Future<void> cancelAll() async {
    await _initialize();
    _problemShown = false;
    if (!_isAndroid) await IosJourneyBridge.disarm();
    for (final id in [_alarmId, _problemId, _watchdogId, _stoppedId]) {
      await _plugin.cancel(id: id);
    }
  }
}
