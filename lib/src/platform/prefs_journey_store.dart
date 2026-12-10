import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/journey.dart';
import '../core/ports.dart';
import 'firebase_state_store.dart';

/// Uses the uncached preferences API because the UI and the Android service
/// run in different isolates.
class PrefsJourneyStore implements JourneyStore {
  PrefsJourneyStore([SharedPreferencesAsync? preferences])
    : _prefs = preferences ?? SharedPreferencesAsync();

  static const _journey = 'journey';
  static const _cleared = 'cleared_journey_id';
  static const _destination = 'last_destination';
  static const _savedDestinations = 'saved_destinations.v1';

  final SharedPreferencesAsync _prefs;

  String _scopedKey(String base) {
    final uid = FirebaseStateStore.instance.currentUserUid;
    return uid == null ? base : '$base.$uid';
  }

  @override
  Future<Journey?> load() async {
    final journey = await _decode(_journey, Journey.fromJson);
    // Guards against a check in another isolate saving after a stop.
    if (journey == null || journey.id == await _prefs.getString(_cleared)) {
      return null;
    }
    return journey;
  }

  @override
  Future<void> save(Journey journey) async {
    if (journey.id == await _prefs.getString(_cleared)) return;
    await _prefs.setString(_journey, jsonEncode(journey.toJson()));
  }

  @override
  Future<void> clear() async {
    final journey = await load();
    if (journey != null) await _prefs.setString(_cleared, journey.id);
    await _prefs.remove(_journey);
  }

  @override
  Future<Destination?> loadLastDestination() async {
    final key = _scopedKey(_destination);
    final local = await _decode(key, Destination.fromJson);
    if (local != null) return local;
    final cloud = await FirebaseStateStore.instance.readLastDestination();
    final data = cloud.data;
    if (!cloud.available || data == null) return null;
    try {
      final destination = Destination.fromJson(data);
      await _prefs.setString(key, jsonEncode(destination.toJson()));
      return destination;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveLastDestination(Destination destination) async {
    await _prefs.setString(
      _scopedKey(_destination),
      jsonEncode(destination.toJson()),
    );
    unawaited(
      FirebaseStateStore.instance.writeLastDestination(destination.toJson()),
    );
  }

  Future<List<Destination>> loadSavedDestinations() async {
    final raw = await _prefs.getString(_scopedKey(_savedDestinations));
    if (raw == null) return const [];
    try {
      return (jsonDecode(raw) as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(Destination.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveSavedDestination(Destination destination) async {
    final saved = await loadSavedDestinations();
    final next = [
      destination,
      ...saved.where(
        (item) =>
            item.latitude != destination.latitude ||
            item.longitude != destination.longitude,
      ),
    ].take(10);
    await _prefs.setString(
      _scopedKey(_savedDestinations),
      jsonEncode(next.map((item) => item.toJson()).toList()),
    );
  }

  /// Returns `null` for missing or unreadable data.
  Future<T?> _decode<T>(
    String key,
    T Function(Map<String, dynamic>) fromJson,
  ) async {
    final text = await _prefs.getString(key);
    if (text == null) return null;
    try {
      return fromJson(jsonDecode(text) as Map<String, dynamic>);
    } on Object catch (error) {
      if (error is FormatException ||
          error is TypeError ||
          error is ArgumentError) {
        return null;
      }
      rethrow;
    }
  }
}
