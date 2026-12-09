import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';

import '../core/journey.dart';
import '../core/journey_engine.dart';
import '../core/journey_runner.dart';
import '../core/ports.dart';
import 'geolocator_location_source.dart';
import 'ios_journey_bridge.dart';
import 'journey_task.dart';
import 'notification_alerts.dart';
import 'prefs_journey_store.dart';

/// Why a journey could not be started or resumed.
class JourneyStartException implements Exception {
  const JourneyStartException(this.message, {this.openSettings});

  final String message;

  /// Opens the settings screen where the user can fix the problem.
  final Future<void> Function()? openSettings;

  @override
  String toString() => message;
}

/// The UI's view of the active journey.
abstract class JourneyController extends ChangeNotifier {
  JourneyController._();

  factory JourneyController.forPlatform() =>
      defaultTargetPlatform == TargetPlatform.iOS
      ? _IosJourneyController()
      : _AndroidJourneyController();

  final JourneyStore _store = PrefsJourneyStore();
  final NotificationAlerts _alerts = NotificationAlerts();

  Journey? journey;
  Destination? lastDestination;
  List<Destination> savedDestinations = const [];

  /// A limitation of the current setup the user should know about.
  String? warning;

  Future<void> refresh() async {
    journey = await _store.load();
    lastDestination = await _store.loadLastDestination();
    savedDestinations = await (_store as PrefsJourneyStore)
        .loadSavedDestinations();
    notifyListeners();
  }

  Future<void> start(
    Destination destination, {
    double alarmRadiusMeters = 5000,
  }) async {
    if (await _store.load() != null) return;
    await _ensurePermissions();
    // Nothing left over from an earlier journey may serve the new one.
    await _halt();
    final created = Journey.start(
      destination,
      DateTime.now(),
      alarmRadiusMeters: alarmRadiusMeters,
    );
    await _store.saveLastDestination(destination);
    await (_store as PrefsJourneyStore).saveSavedDestination(destination);
    await _store.save(created);
    try {
      await _launch(created);
    } catch (_) {
      await _store.clear();
      rethrow;
    } finally {
      await refresh();
    }
  }

  /// Restarts monitoring of a persisted journey, for example after the app was
  /// killed. A failure leaves the journey saved.
  Future<void> resume() async {
    await refresh();
    final current = journey;
    if (current == null) return;
    try {
      await _launch(current);
    } finally {
      await refresh();
    }
  }

  /// Ends the journey and silences the alarm.
  Future<void> stop() async {
    await _store.clear();
    await _halt();
    await _alerts.cancelAll();
    warning = null;
    await refresh();
  }

  Future<void> _ensurePermissions() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const JourneyStartException(
        'Location is turned off.',
        openSettings: Geolocator.openLocationSettings,
      );
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw const JourneyStartException(
        'Location permission is required for the destination alarm.',
        openSettings: Geolocator.openAppSettings,
      );
    }
    if (await Geolocator.getLocationAccuracy() ==
        LocationAccuracyStatus.reduced) {
      throw const JourneyStartException(
        'Allow precise location. An approximate one cannot time the alarm.',
        openSettings: Geolocator.openAppSettings,
      );
    }
    if (!await _alerts.requestPermissions()) {
      throw const JourneyStartException(
        'Notifications are required to raise the alarm.',
        openSettings: Geolocator.openAppSettings,
      );
    }
  }

  Future<void> _launch(Journey journey);

  Future<void> _halt();
}

/// Checks run inside a location foreground service, independent of the UI.
class _AndroidJourneyController extends JourneyController {
  _AndroidJourneyController() : super._() {
    FlutterForegroundTask.initCommunicationPort();
    FlutterForegroundTask.addTaskDataCallback(_onTaskData);
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'journey_monitor',
        channelName: 'Journey monitoring',
        channelDescription: 'Shown while a destination alarm is armed.',
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        autoRunOnBoot: true,
        autoRunOnMyPackageReplaced: true,
        // Keeps the CPU able to fire the timer with the screen off.
        allowWakeLock: true,
        allowAutoRestart: true,
      ),
    );
  }

  void _onTaskData(Object data) => unawaited(refresh());

  @override
  Future<void> _ensurePermissions() async {
    await super._ensurePermissions();
    // "Allow all the time" lets the service restart after a reboot.
    if (await Geolocator.checkPermission() == LocationPermission.whileInUse) {
      await Geolocator.requestPermission();
    }
    if (!await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
      await FlutterForegroundTask.requestIgnoreBatteryOptimization();
    }
  }

  @override
  Future<void> _launch(Journey journey) async {
    final warnings = [
      if (await Geolocator.checkPermission() != LocationPermission.always)
        'Set location access to "Allow all the time" so the alarm can '
            'resume after a restart.',
      if (!await FlutterForegroundTask.isIgnoringBatteryOptimizations)
        'Disable battery optimisation for this app, or the system may stop '
            'the alarm.',
    ];
    warning = warnings.isEmpty ? null : warnings.join('\n');
    if (await FlutterForegroundTask.isRunningService) return;
    final result = await FlutterForegroundTask.startService(
      serviceTypes: [ForegroundServiceTypes.location],
      notificationTitle: 'Journey to ${journey.destination.name}',
      notificationText: 'Getting your location…',
      callback: journeyTaskCallback,
    );
    if (result is ServiceRequestFailure) {
      throw JourneyStartException(
        'Could not start background monitoring: ${result.error}',
      );
    }
  }

  @override
  Future<void> _halt() async {
    if (await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.stopService();
    }
  }

  @override
  void dispose() {
    FlutterForegroundTask.removeTaskDataCallback(_onTaskData);
    super.dispose();
  }
}

/// iOS cannot run timed checks in the background. Adaptive checks run while the
/// app does; region and significant change monitoring cover the rest.
class _IosJourneyController extends JourneyController {
  _IosJourneyController() : super._();

  JourneyRunner? _runner;

  JourneyRunner _createRunner() => JourneyRunner(
    JourneyEngine(
      store: _store,
      location: GeolocatorLocationSource(),
      alerts: _alerts,
    ),
    onChecked: refresh,
  );

  @override
  Future<void> _launch(Journey journey) async {
    if (journey.status == JourneyStatus.ringing) {
      await _alerts.ring(journey);
      return;
    }
    if (await IosJourneyBridge.hasRung(journey.id)) {
      // Region monitoring raised the alarm while Dart was not running.
      await _store.save(
        journey.afterCheck(
          now: DateTime.now(),
          status: JourneyStatus.ringing,
          failures: 0,
          impreciseHits: 0,
        ),
      );
      return;
    }
    final always = await IosJourneyBridge.arm(journey);
    warning = always
        ? 'In the background iOS decides when to wake the app. Keep the ringer '
              'on and the volume up.'
        : 'Set location access to "Always" in Settings. Without it the alarm '
              'only works while this app is open.';
    unawaited((_runner ??= _createRunner()).checkNow());
  }

  @override
  Future<void> _halt() async {
    _runner?.stop();
    _runner = null;
  }

  @override
  void dispose() {
    _runner?.stop();
    super.dispose();
  }
}
