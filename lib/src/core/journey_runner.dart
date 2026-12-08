import 'dart:async';

import 'journey_engine.dart';

/// Chains one-shot timers: each is scheduled from the result of the check
/// before it, so there is never a fixed repeating timer.
class JourneyRunner {
  JourneyRunner(this.engine, {this.onChecked});

  static const Duration _errorRetry = Duration(seconds: 30);

  final JourneyEngine engine;
  final Future<void> Function()? onChecked;

  Timer? _timer;
  int _generation = 0;

  /// Checks immediately and keeps going until the alarm rings or [stop].
  Future<void> checkNow() async {
    _timer?.cancel();
    final generation = ++_generation;
    Duration? next;
    try {
      next = await engine.check();
    } catch (_) {
      // For example a storage error. Never abandon the journey.
      next = _errorRetry;
    }
    if (generation != _generation) return;
    if (next != null) _timer = Timer(next, checkNow);
    await onChecked?.call();
  }

  void stop() {
    _generation++;
    _timer?.cancel();
    _timer = null;
  }
}
