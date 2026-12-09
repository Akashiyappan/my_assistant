import 'journey.dart';
import 'polling_policy.dart';
import 'ports.dart';

/// Performs one location check and decides what happens next.
class JourneyEngine {
  JourneyEngine({
    required this.store,
    required this.location,
    required this.alerts,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const Duration _watchdogGrace = Duration(minutes: 3);
  static const Duration _ringRetry = Duration(seconds: 5);

  final JourneyStore store;
  final LocationSource location;
  final JourneyAlerts alerts;
  final DateTime Function() _clock;

  Future<Duration?>? _inFlight;

  /// Returns the delay until the next check, or `null` if no more checks are
  /// needed. Overlapping calls share one check, so the alarm cannot be
  /// triggered twice.
  Future<Duration?> check() =>
      _inFlight ??= _check().whenComplete(() => _inFlight = null);

  Future<Duration?> _check() async {
    final journey = await store.load();
    if (journey == null || journey.status == JourneyStatus.ringing) return null;

    final Fix fix;
    try {
      fix = await location.currentFix(
        PollingPolicy.accuracyFor(journey.lastDistanceMeters, journey.failures),
      );
    } on LocationFailure catch (failure) {
      return _retry(journey, failure.message);
    } catch (error) {
      return _retry(journey, 'Location check failed: $error');
    }

    if (_clock().difference(fix.timestamp) > PollingPolicy.maxFixAge) {
      return _retry(journey, 'Only an outdated GPS position is available.');
    }

    final distance = location.distanceMeters(fix, journey.destination);
    final inside = distance <= journey.alarmRadiusMeters;
    final precise = fix.errorMeters <= PollingPolicy.maxErrorFor(distance);
    final certainlyInside =
        distance + fix.errorMeters <= journey.alarmRadiusMeters;

    if ((inside && precise) || certainlyInside) return _ring(journey, distance);

    if (!precise) {
      final hits = inside ? journey.impreciseHits + 1 : 0;
      if (hits >= PollingPolicy.impreciseHitsToAlarm) {
        return _ring(journey, distance);
      }
      return _retry(
        journey,
        'GPS signal is weak (accurate to ${fix.errorMeters.round()} m).',
        impreciseHits: hits,
      );
    }

    final interval = PollingPolicy.intervalFor(
      distance,
      alarmRadiusMeters: journey.alarmRadiusMeters,
    )!;
    final now = _clock();
    final saved = await _saveIfCurrent(
      journey.afterCheck(
        now: now,
        distanceMeters: distance,
        nextCheckAt: now.add(interval),
        failures: 0,
        impreciseHits: 0,
      ),
    );
    if (!saved) return null;
    await _quietly(alerts.clearProblem);
    await _quietly(
      () => alerts.armWatchdog(now.add(interval + _watchdogGrace)),
    );
    return interval;
  }

  Future<Duration?> _retry(
    Journey journey,
    String problem, {
    int? impreciseHits,
  }) async {
    final failures = journey.failures + 1;
    final delay = PollingPolicy.retryDelay(
      journey.lastDistanceMeters,
      failures,
      alarmRadiusMeters: journey.alarmRadiusMeters,
    );
    final now = _clock();
    final saved = await _saveIfCurrent(
      journey.afterCheck(
        now: now,
        nextCheckAt: now.add(delay),
        failures: failures,
        impreciseHits: impreciseHits ?? journey.impreciseHits,
        problem: problem,
      ),
    );
    if (!saved) return null;
    await _quietly(() => alerts.showProblem(problem));
    await _quietly(() => alerts.armWatchdog(now.add(delay + _watchdogGrace)));
    return delay;
  }

  Future<Duration?> _ring(Journey journey, double distance) async {
    if (!await _isCurrent(journey)) return null;
    final now = _clock();
    final ringing = journey.afterCheck(
      now: now,
      status: JourneyStatus.ringing,
      distanceMeters: distance,
      failures: 0,
      impreciseHits: 0,
    );
    try {
      await alerts.ring(ringing);
    } catch (error) {
      // The journey stays active so the alarm is attempted again.
      await _saveIfCurrent(
        journey.afterCheck(
          now: now,
          distanceMeters: distance,
          nextCheckAt: now.add(_ringRetry),
          failures: journey.failures,
          impreciseHits: journey.impreciseHits,
          problem: 'The alarm could not be played: $error',
        ),
      );
      return _ringRetry;
    }
    if (!await _saveIfCurrent(ringing)) {
      // Stopped by the user while the alarm was starting.
      await _quietly(alerts.cancelAll);
      return null;
    }
    await _quietly(alerts.clearProblem);
    return null;
  }

  /// Rings again after a restart of a journey whose alarm was never dismissed.
  Future<void> restoreAlarm() async {
    final journey = await store.load();
    if (journey?.status == JourneyStatus.ringing) await alerts.ring(journey!);
  }

  Future<bool> _isCurrent(Journey journey) async =>
      (await store.load())?.id == journey.id;

  Future<bool> _saveIfCurrent(Journey journey) async {
    if (!await _isCurrent(journey)) return false;
    await store.save(journey);
    return true;
  }

  /// A secondary notification failing must not end the checking cycle.
  Future<void> _quietly(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {}
  }
}
