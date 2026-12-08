import 'dart:async';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import '../core/journey.dart';
import '../core/journey_engine.dart';
import '../core/journey_runner.dart';
import 'geolocator_location_source.dart';
import 'notification_alerts.dart';
import 'prefs_journey_store.dart';

/// Entry point of the isolate hosted by the Android foreground service.
@pragma('vm:entry-point')
void journeyTaskCallback() {
  FlutterForegroundTask.setTaskHandler(JourneyTaskHandler());
}

class JourneyTaskHandler extends TaskHandler {
  final _store = PrefsJourneyStore();
  final _alerts = NotificationAlerts();
  late final _engine = JourneyEngine(
    store: _store,
    location: GeolocatorLocationSource(),
    alerts: _alerts,
  );
  late final _runner = JourneyRunner(_engine, onChecked: _publish);

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    // A restart by the system (reboot, process death) loses the alarm sound.
    if (starter == TaskStarter.system) await _engine.restoreAlarm();
    unawaited(_runner.checkNow());
  }

  Future<void> _publish() async {
    final journey = await _store.load();
    if (journey != null) {
      await FlutterForegroundTask.updateService(
        notificationTitle: journey.status == JourneyStatus.ringing
            ? 'Arriving at ${journey.destination.name}'
            : 'Journey to ${journey.destination.name}',
        notificationText: describeJourney(journey),
      );
    }
    FlutterForegroundTask.sendDataToMain('changed');
  }

  /// Scheduling is adaptive, so the plugin's repeat event is disabled.
  @override
  void onRepeatEvent(DateTime timestamp) {}

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    _runner.stop();
    // A user stop clears the journey first, so one still active was not
    // meant to end.
    final journey = await _store.load();
    if (journey?.status == JourneyStatus.active) {
      await _alerts.showMonitoringStopped();
    }
  }
}

String describeJourney(Journey journey) {
  if (journey.status == JourneyStatus.ringing) {
    return 'Open the app to stop the alarm.';
  }
  final problem = journey.problem;
  if (problem != null) return problem;
  final distance = journey.lastDistanceMeters;
  final next = journey.nextCheckAt?.toLocal();
  if (distance == null || next == null) return 'Getting your location…';
  String two(int value) => value.toString().padLeft(2, '0');
  return '${(distance / 1000).toStringAsFixed(1)} km away. '
      'Next check ${two(next.hour)}:${two(next.minute)}:${two(next.second)}.';
}
