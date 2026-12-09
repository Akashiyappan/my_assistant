/// Requested GPS accuracy for a single check.
enum FixAccuracy { low, medium, high }

/// Distance based rules that drive adaptive GPS checking.
abstract final class PollingPolicy {
  static const double alarmRadiusMeters = 5000;

  /// A fix older than this is a cached position and is not trusted.
  static const Duration maxFixAge = Duration(minutes: 2);

  /// Consecutive imprecise fixes inside the radius that still trigger the
  /// alarm. Ringing slightly early is better than sleeping past the stop.
  static const int impreciseHitsToAlarm = 3;

  /// Time until the next check, or `null` when the alarm must be triggered.
  static Duration? intervalFor(
    double distanceMeters, {
    double alarmRadiusMeters = 5000,
  }) {
    if (distanceMeters > 100000) return const Duration(minutes: 30);
    if (distanceMeters > 50000) return const Duration(minutes: 15);
    if (distanceMeters > 25000) return const Duration(minutes: 2);
    if (distanceMeters > 10000) return const Duration(minutes: 1);
    if (distanceMeters > alarmRadiusMeters) return const Duration(seconds: 30);
    return null;
  }

  /// Accuracy to request, based on the last trusted distance. After a failed
  /// check high accuracy is used, because low power providers may return
  /// nothing at all away from Wi-Fi and cell towers.
  static FixAccuracy accuracyFor(double? lastDistanceMeters, int failures) {
    if (lastDistanceMeters == null || failures > 0) return FixAccuracy.high;
    if (lastDistanceMeters > 50000) return FixAccuracy.low;
    if (lastDistanceMeters > 10000) return FixAccuracy.medium;
    return FixAccuracy.high;
  }

  /// Largest error radius a fix may have to be trusted at [distanceMeters].
  static double maxErrorFor(double distanceMeters) {
    if (distanceMeters > 50000) return 5000;
    if (distanceMeters > 10000) return 1000;
    return 200;
  }

  /// Delay before retrying after a failed or untrusted check. Never longer
  /// than the normal interval for the last known distance.
  static Duration retryDelay(
    double? lastDistanceMeters,
    int failures, {
    double alarmRadiusMeters = 5000,
  }) {
    final backoff = failures <= 5
        ? const Duration(seconds: 30)
        : const Duration(minutes: 2);
    if (lastDistanceMeters == null) return backoff;
    final normal =
        intervalFor(lastDistanceMeters, alarmRadiusMeters: alarmRadiusMeters) ??
        const Duration(seconds: 15);
    return normal < backoff ? normal : backoff;
  }
}
