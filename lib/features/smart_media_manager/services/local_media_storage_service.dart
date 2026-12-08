import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/smart_media_models.dart';

/// Persists local Media Library metadata in SharedPreferences.
class LocalMediaStorageService {
  LocalMediaStorageService({
    Future<SharedPreferences> Function()? prefsProvider,
  }) : _prefsProvider = prefsProvider ?? SharedPreferences.getInstance;

  static const String _libraryKey = 'smart_media_manager.library.v1';

  final Future<SharedPreferences> Function() _prefsProvider;

  Future<List<StoredMediaItem>> loadLibrary() async {
    final prefs = await _prefsProvider();
    final raw = prefs.getString(_libraryKey);
    if (raw == null || raw.isEmpty) return const [];

    try {
      final list = jsonDecode(raw) as List<dynamic>;
      final items = list
          .whereType<Map<String, dynamic>>()
          .map(StoredMediaItem.fromJson)
          .toList();
      items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return items;
    } catch (_) {
      return const [];
    }
  }

  Future<void> upsertItem(StoredMediaItem item) async {
    final list = (await loadLibrary()).toList();
    final idx = list.indexWhere((e) => e.id == item.id);
    if (idx >= 0) {
      list[idx] = item;
    } else {
      list.insert(0, item);
    }
    await _saveList(list);
  }

  Future<void> deleteItem(String id, {bool deleteFile = true}) async {
    final list = (await loadLibrary()).toList();
    final idx = list.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    final removed = list.removeAt(idx);
    await _saveList(list);

    if (deleteFile) {
      final file = File(removed.filePath);
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  Future<void> _saveList(List<StoredMediaItem> items) async {
    final prefs = await _prefsProvider();
    await prefs.setString(
      _libraryKey,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }
}
