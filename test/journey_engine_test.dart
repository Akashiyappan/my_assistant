import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_assistant/src/core/journey.dart';
import 'package:my_assistant/src/core/journey_engine.dart';
import 'package:my_assistant/src/core/journey_runner.dart';
import 'package:my_assistant/src/core/polling_policy.dart';
import 'package:my_assistant/src/core/ports.dart';

final start = DateTime.utc(2026, 1, 1);

class MemoryStore implements JourneyStore {
  Journey? journey = Journey.start(
    const Destination(name: 'Home', latitude: 0, longitude: 0),
    start,
  );

  @override
  Future<Journey?> load() async => journey;
  @override
  Future<void> save(Journey value) async => journey = value;
  @override
  Future<void> clear() async => journey = null;
  @override
  Future<Destination?> loadLastDestination() async => null;
  @override
  Future<void> saveLastDestination(Destination destination) async {}
}

/// The fake fix carries the distance to the destination in `latitude`.
class FakeLocation implements LocationSource {
  double distance = 200000;
  double error = 10;
  Duration age = Duration.zero;
  LocationFailure? failure;
  void Function()? duringFix;
  final requested = <FixAccuracy>[];

  @override
  Future<Fix> currentFix(FixAccuracy accuracy) async {
    requested.add(accuracy);
    duringFix?.call();
    if (failure != null) throw failure!;
    return Fix(
      latitude: distance,
      longitude: 0,
      errorMeters: error,
      timestamp: start.subtract(age),
    );
  }

  @override
  double distanceMeters(Fix from, Destination to) => from.latitude;
}

class FakeAlerts implements JourneyAlerts {
  int rings = 0;
  bool failRing = false;
  final problems = <String>[];

  @override
  Future<void> ring(Journey journey) async {
    if (failRing) throw StateError('no audio');
    rings++;
  }

  @override
  Future<void> showProblem(String message) async => problems.add(message);
  @override
  Future<void> clearProblem() async {}
  @override
  Future<void> armWatchdog(DateTime deadline) async {}
  @override
  Future<void> showMonitoringStopped() async {}
  @override
  Future<void> cancelAll() async {}
}

void main() {
  late MemoryStore store;
  late FakeLocation location;
  late FakeAlerts alerts;
  late JourneyEngine engine;

  setUp(() {
    store = MemoryStore();
    location = FakeLocation();
    alerts = FakeAlerts();
    engine = JourneyEngine(
      store: store,
      location: location,
      alerts: alerts,
      clock: () => start,
    );
  });

  test('interval thresholds, including each boundary', () {
    const cases = <(double, Duration?)>[
      (100001, Duration(minutes: 30)),
      (100000, Duration(minutes: 15)),
      (50001, Duration(minutes: 15)),
      (50000, Duration(minutes: 2)),
      (25001, Duration(minutes: 2)),
      (25000, Duration(minutes: 1)),
      (10001, Duration(minutes: 1)),
      (10000, Duration(seconds: 30)),
      (5001, Duration(seconds: 30)),
      (5000, null),
      (0, null),
    ];
    for (final (distance, interval) in cases) {
      expect(
        PollingPolicy.intervalFor(distance),
        interval,
        reason: '$distance m',
      );
    }
  });

  test('first check is high accuracy, distant checks are low power', () async {
    expect(await engine.check(), const Duration(minutes: 30));
    await engine.check();
    expect(location.requested, [FixAccuracy.high, FixAccuracy.low]);
  });

  test('rings once at 5 km and then stops checking', () async {
    location.distance = 5000;
    final results = await Future.wait([engine.check(), engine.check()]);
    expect(results, [null, null]);
    expect(await engine.check(), isNull);
    expect(alerts.rings, 1);
    expect(store.journey!.status, JourneyStatus.ringing);
  });

  test('a failure keeps the journey, warns and retries precisely', () async {
    await engine.check();
    location.failure = const LocationFailure('Location is turned off.');
    expect(await engine.check(), const Duration(seconds: 30));
    await engine.check();
    expect(location.requested.last, FixAccuracy.high);
    expect(store.journey!.status, JourneyStatus.active);
    expect(store.journey!.lastDistanceMeters, 200000);
    expect(alerts.problems, contains('Location is turned off.'));
  });

  test('an outdated fix is rejected', () async {
    location
      ..distance = 100
      ..age = const Duration(minutes: 10);
    expect(await engine.check(), isNotNull);
    expect(alerts.rings, 0);
  });

  test('an imprecise fix outside the radius is not trusted', () async {
    location
      ..distance = 8000
      ..error = 3000;
    expect(await engine.check(), isNotNull);
    expect(store.journey!.lastDistanceMeters, isNull);
    expect(alerts.rings, 0);
  });

  test('repeated imprecise fixes inside the radius ring', () async {
    location
      ..distance = 4500
      ..error = 1000;
    await engine.check();
    await engine.check();
    expect(alerts.rings, 0);
    await engine.check();
    expect(alerts.rings, 1);
  });

  test('imprecise but certainly inside rings at once', () async {
    location
      ..distance = 1000
      ..error = 1000;
    await engine.check();
    expect(alerts.rings, 1);
  });

  test('a stop during a fix is respected', () async {
    location
      ..distance = 100
      ..duringFix = () => store.journey = null;
    expect(await engine.check(), isNull);
    expect(store.journey, isNull);
    expect(alerts.rings, 0);
  });

  test('a failed alarm stays active and is retried', () async {
    location.distance = 100;
    alerts.failRing = true;
    expect(await engine.check(), const Duration(seconds: 5));
    expect(store.journey!.status, JourneyStatus.active);
    alerts.failRing = false;
    await engine.check();
    expect(alerts.rings, 1);
  });

  test('runner reschedules from each result until the alarm', () {
    fakeAsync((async) {
      final runner = JourneyRunner(engine);
      runner.checkNow();
      async.flushMicrotasks();
      location.distance = 20000;
      async.elapse(const Duration(minutes: 29));
      expect(location.requested, hasLength(1));
      async.elapse(const Duration(minutes: 1));
      expect(location.requested, hasLength(2));
      location.distance = 4000;
      async.elapse(const Duration(minutes: 1));
      expect(alerts.rings, 1);
      async.elapse(const Duration(hours: 1));
      expect(location.requested, hasLength(3));
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('coordinate parsing', () {
    expect(Destination.parseCoordinates(' 12.5, -77.25 '), (
      latitude: 12.5,
      longitude: -77.25,
    ));
    for (final bad in ['', '12.5', '91, 0', '0, 181', 'NaN, 0', 'a, b']) {
      expect(Destination.parseCoordinates(bad), isNull, reason: bad);
    }
  });
}
