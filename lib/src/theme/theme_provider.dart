import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppPreferencesState {
  const AppPreferencesState({
    this.themeMode = ThemeMode.light,
    this.notificationsEnabled = true,
    this.profileName = 'Sky',
    this.profileHandle = 'sky@assistant.app',
  });

  final ThemeMode themeMode;
  final bool notificationsEnabled;
  final String profileName;
  final String profileHandle;

  AppPreferencesState copyWith({
    ThemeMode? themeMode,
    bool? notificationsEnabled,
    String? profileName,
    String? profileHandle,
  }) {
    return AppPreferencesState(
      themeMode: themeMode ?? this.themeMode,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      profileName: profileName ?? this.profileName,
      profileHandle: profileHandle ?? this.profileHandle,
    );
  }
}

final appPreferencesProvider =
    NotifierProvider<AppPreferencesNotifier, AppPreferencesState>(
      AppPreferencesNotifier.new,
    );

class AppPreferencesNotifier extends Notifier<AppPreferencesState> {
  static const _themeKey = 'sky_assistant.theme_mode';
  static const _notifKey = 'sky_assistant.notifications_enabled';
  static const _nameKey = 'sky_assistant.profile_name';
  static const _handleKey = 'sky_assistant.profile_handle';

  @override
  AppPreferencesState build() {
    Future.microtask(_load);
    return const AppPreferencesState();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final themeName = prefs.getString(_themeKey);
      final mode = switch (themeName) {
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        _ => ThemeMode.light,
      };
      state = AppPreferencesState(
        themeMode: mode,
        notificationsEnabled: prefs.getBool(_notifKey) ?? true,
        profileName: prefs.getString(_nameKey) ?? 'Sky',
        profileHandle: prefs.getString(_handleKey) ?? 'sky@assistant.app',
      );
    } catch (_) {
      // Keep defaults in test or restricted environments.
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_themeKey, mode.name);
    } catch (_) {}
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    state = state.copyWith(notificationsEnabled: enabled);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_notifKey, enabled);
    } catch (_) {}
  }

  Future<void> setProfile({required String name, required String handle}) async {
    final trimmedName = name.trim().isEmpty ? 'Sky' : name.trim();
    final trimmedHandle = handle.trim().isEmpty
        ? 'sky@assistant.app'
        : handle.trim();
    state = state.copyWith(
      profileName: trimmedName,
      profileHandle: trimmedHandle,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_nameKey, trimmedName);
      await prefs.setString(_handleKey, trimmedHandle);
    } catch (_) {}
  }
}
