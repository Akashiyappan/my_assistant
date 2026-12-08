import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../core/journey.dart';
import '../core/polling_policy.dart';
import '../core/ports.dart';

/// One-shot fixes only. No position stream is ever opened.
class GeolocatorLocationSource implements LocationSource {
  static const Duration _timeLimit = Duration(seconds: 30);

  static const _disabled = LocationFailure(
    'Location is turned off. Turn it on to keep the alarm working.',
  );
  static const _denied = LocationFailure(
    'Location permission was removed. Open the app to allow it again.',
  );

  @override
  Future<Fix> currentFix(FixAccuracy accuracy) async {
    if (!await Geolocator.isLocationServiceEnabled()) throw _disabled;
    // Permission is only checked here; prompting needs a visible screen.
    final permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw _denied;
    }
    try {
      final position = await _position(accuracy);
      return Fix(
        latitude: position.latitude,
        longitude: position.longitude,
        errorMeters: position.accuracy,
        timestamp: position.timestamp,
      );
    } on TimeoutException {
      throw const LocationFailure('No GPS signal. Retrying.');
    } on LocationServiceDisabledException {
      throw _disabled;
    } on PermissionDeniedException {
      throw _denied;
    }
  }

  /// Low power providers can return nothing away from Wi-Fi and cell towers,
  /// so a timed out request is repeated once with GPS before the check fails.
  Future<Position> _position(FixAccuracy accuracy) async {
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: _settings(accuracy),
      );
    } on TimeoutException {
      if (accuracy == FixAccuracy.high) rethrow;
      return _position(FixAccuracy.high);
    }
  }

  LocationSettings _settings(FixAccuracy accuracy) {
    final requested = switch (accuracy) {
      FixAccuracy.low => LocationAccuracy.low,
      FixAccuracy.medium => LocationAccuracy.medium,
      FixAccuracy.high => LocationAccuracy.high,
    };
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(accuracy: requested, timeLimit: _timeLimit);
    }
    return LocationSettings(accuracy: requested, timeLimit: _timeLimit);
  }

  @override
  double distanceMeters(Fix from, Destination to) => Geolocator.distanceBetween(
    from.latitude,
    from.longitude,
    to.latitude,
    to.longitude,
  );
}
