import 'package:flutter/services.dart';

import '../core/journey.dart';
import '../core/polling_policy.dart';

/// Native iOS region monitoring and alarm. See `ios/Runner/AppDelegate.swift`.
abstract final class IosJourneyBridge {
  static const _channel = MethodChannel('my_assistant/ios_journey');

  /// Returns whether "Always" location access is granted, which region
  /// monitoring needs to wake a suspended or terminated app.
  static Future<bool> arm(Journey journey) async =>
      await _channel.invokeMethod<bool>('arm', {
        'id': journey.id,
        'name': journey.destination.name,
        'latitude': journey.destination.latitude,
        'longitude': journey.destination.longitude,
        'radius': PollingPolicy.alarmRadiusMeters,
      }) ??
      false;

  static Future<void> ring(String id, String title, String body) =>
      _channel.invokeMethod('ring', {'id': id, 'title': title, 'body': body});

  /// Whether the alarm for [id] was already raised natively.
  static Future<bool> hasRung(String id) async =>
      await _channel.invokeMethod<bool>('hasRung', {'id': id}) ?? false;

  static Future<void> disarm() => _channel.invokeMethod('disarm');
}
