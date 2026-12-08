import 'journey.dart';
import 'polling_policy.dart';

class Fix {
  const Fix({
    required this.latitude,
    required this.longitude,
    required this.errorMeters,
    required this.timestamp,
  });

  final double latitude;
  final double longitude;
  final double errorMeters;
  final DateTime timestamp;
}

/// A location check failed for a reason the user can be told about.
class LocationFailure implements Exception {
  const LocationFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract interface class LocationSource {
  /// Obtains a single fresh fix. Throws [LocationFailure].
  Future<Fix> currentFix(FixAccuracy accuracy);

  double distanceMeters(Fix from, Destination to);
}

abstract interface class JourneyStore {
  Future<Journey?> load();

  /// Ignored if [journey] has already been cleared.
  Future<void> save(Journey journey);

  Future<void> clear();

  Future<Destination?> loadLastDestination();

  Future<void> saveLastDestination(Destination destination);
}

abstract interface class JourneyAlerts {
  /// Loud alarm, vibration and notification. Safe to call repeatedly.
  Future<void> ring(Journey journey);

  /// Tells the user that checks are failing while the journey stays active.
  Future<void> showProblem(String message);

  Future<void> clearProblem();

  /// Warns the user if no further check happens by [deadline].
  Future<void> armWatchdog(DateTime deadline);

  Future<void> showMonitoringStopped();

  Future<void> cancelAll();
}
