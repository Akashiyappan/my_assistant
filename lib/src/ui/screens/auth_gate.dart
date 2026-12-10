import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../platform/firebase_state_store.dart';
import '../../platform/journey_controller.dart';
import '../../theme/theme_provider.dart';
import '../home_screen.dart';
import '../utilities/utilities_provider.dart';
import 'login_screen.dart';

/// Gates access behind Firebase Email & Password authentication.
class AuthGate extends ConsumerStatefulWidget {
  const AuthGate({
    super.key,
    required this.controller,
    this.authStreamOverride,
    this.initialUserOverride,
    this.requireAuthOverride,
  });

  final JourneyController controller;
  final Stream<User?>? authStreamOverride;
  final User? initialUserOverride;
  final bool? requireAuthOverride;

  @override
  ConsumerState<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends ConsumerState<AuthGate> {
  String? _lastSyncedUid;
  bool _clearingLegacy = false;

  bool get _requireAuth {
    if (widget.requireAuthOverride != null) return widget.requireAuthOverride!;
    if (FirebaseStateStore.instance.isInitialized) return true;
    return !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  }

  @override
  void initState() {
    super.initState();
    if (_requireAuth && widget.authStreamOverride == null) {
      _clearingLegacy = true;
      unawaited(_clearLegacy());
    }
  }

  Future<void> _clearLegacy() async {
    await FirebaseStateStore.instance.clearLegacyAnonymousSession();
    if (!mounted) return;
    setState(() => _clearingLegacy = false);
  }

  void _syncUserContext(User? user) {
    final nextUid = user?.uid;
    if (_lastSyncedUid == nextUid) return;
    _lastSyncedUid = nextUid;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final prefsNotifier = ref.read(appPreferencesProvider.notifier);
      final utilNotifier = ref.read(utilitiesProvider.notifier);
      if (user == null) {
        utilNotifier.clearInMemoryForSignOut();
      } else {
        final displayName = user.displayName?.trim();
        prefsNotifier.setProfile(
          name: (displayName != null && displayName.isNotEmpty)
              ? displayName
              : 'Sky',
          handle: user.email ?? 'sky@assistant.app',
        );
        unawaited(utilNotifier.reloadForCurrentUser());
        unawaited(widget.controller.refresh());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_requireAuth) {
      return HomeScreen(controller: widget.controller);
    }

    if (_clearingLegacy) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return StreamBuilder<User?>(
      stream:
          widget.authStreamOverride ??
          FirebaseStateStore.instance.authStateChanges(),
      initialData:
          widget.initialUserOverride ?? FirebaseStateStore.instance.currentUser,
      builder: (context, snapshot) {
        final user = snapshot.data;
        if (user == null || user.isAnonymous) {
          _syncUserContext(null);
          return LoginScreen(
            initialError: FirebaseStateStore.instance.isInitialized
                ? null
                : FirebaseStateStore.instance.lastInitError,
          );
        }
        _syncUserContext(user);
        return HomeScreen(controller: widget.controller);
      },
    );
  }
}
