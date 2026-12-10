import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Authenticated cloud backup for structured utility data.
///
/// Only email/password accounts provisioned in Firebase Authentication are
/// permitted; anonymous sessions are never created and any legacy anonymous
/// session is signed out.
class FirebaseStateStore {
  FirebaseStateStore._();

  static final FirebaseStateStore instance = FirebaseStateStore._();
  static const Duration _networkTimeout = Duration(seconds: 8);
  static Future<void> _writeQueue = Future<void>.value();

  String? lastInitError;
  String? lastReadError;
  String? lastWriteError;
  DateTime? lastSuccessfulWriteAt;

  bool get isInitialized => Firebase.apps.isNotEmpty;

  User? get currentUser {
    if (!isInitialized) return null;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) return null;
    return user;
  }

  String? get currentUserUid => currentUser?.uid;
  String? get currentUserEmail => currentUser?.email;

  Stream<User?> authStateChanges() {
    if (!isInitialized) return Stream<User?>.value(null);
    return FirebaseAuth.instance.authStateChanges().map(
      (user) => (user == null || user.isAnonymous) ? null : user,
    );
  }

  /// Signs out any leftover anonymous session created by older builds.
  Future<void> clearLegacyAnonymousSession() async {
    if (!isInitialized) return;
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && user.isAnonymous) {
        await FirebaseAuth.instance.signOut();
      }
    } catch (error) {
      debugPrint('Could not clear legacy anonymous session: $error');
    }
  }

  Future<({bool ok, User? user, String? error})> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (!isInitialized) {
      return (
        ok: false,
        user: null,
        error: lastInitError ?? 'Firebase is not initialized.',
      );
    }
    try {
      final credential = await FirebaseAuth.instance
          .signInWithEmailAndPassword(email: email.trim(), password: password)
          .timeout(_networkTimeout);
      final user = credential.user;
      if (user == null || user.isAnonymous) {
        return (
          ok: false,
          user: null,
          error: 'Sign in with a valid email and password account.',
        );
      }
      lastReadError = null;
      lastWriteError = null;
      return (ok: true, user: user, error: null);
    } catch (error) {
      final message = _formatError(error);
      debugPrint('Firebase email sign-in failed: $message');
      return (ok: false, user: null, error: message);
    }
  }

  Future<({bool ok, String? error})> sendPasswordResetEmail(
    String email,
  ) async {
    if (!isInitialized) {
      return (
        ok: false,
        error: lastInitError ?? 'Firebase is not initialized.',
      );
    }
    try {
      await FirebaseAuth.instance
          .sendPasswordResetEmail(email: email.trim())
          .timeout(_networkTimeout);
      return (ok: true, error: null);
    } catch (error) {
      return (ok: false, error: _formatError(error));
    }
  }

  Future<void> signOut() async {
    lastReadError = null;
    lastWriteError = null;
    lastSuccessfulWriteAt = null;
    if (!isInitialized) return;
    await FirebaseAuth.instance.signOut();
  }

  Future<({bool available, Map<String, dynamic>? data, DateTime? updatedAt})>
  read() async {
    return readDocument('utilities');
  }

  Future<({bool available, Map<String, dynamic>? data, DateTime? updatedAt})>
  readLastDestination() {
    return readDocument('last_destination');
  }

  Future<({bool available, Map<String, dynamic>? data, DateTime? updatedAt})>
  readDocument(String documentId) async {
    lastReadError = null;
    if (!isInitialized) {
      lastReadError = lastInitError ?? 'Firebase is not initialized.';
      return (available: false, data: null, updatedAt: null);
    }
    try {
      final user = currentUser;
      if (user == null) {
        lastReadError = 'Please sign in with your email and password.';
        return (available: false, data: null, updatedAt: null);
      }
      final ref = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('app_state')
          .doc(documentId);

      DocumentSnapshot<Map<String, dynamic>> snapshot;
      try {
        snapshot = await ref.get().timeout(_networkTimeout);
      } on TimeoutException {
        // Fall back to local Firestore cache if server read timed out.
        snapshot = await ref.get(const GetOptions(source: Source.cache));
      }

      final raw = snapshot.data();
      return (
        available: true,
        data: raw,
        updatedAt: _parseTimestamp(raw?['updatedAt']),
      );
    } catch (error) {
      lastReadError = _formatError(error);
      debugPrint('Firebase read failed ($documentId): $lastReadError');
      return (available: false, data: null, updatedAt: null);
    }
  }

  Future<bool> write(Map<String, dynamic> data) async {
    return writeDocument('utilities', data);
  }

  Future<void> writeLastDestination(Map<String, dynamic> data) async {
    await writeDocument('last_destination', data);
  }

  Future<bool> writeDocument(
    String documentId,
    Map<String, dynamic> data,
  ) async {
    lastWriteError = null;
    if (!isInitialized) {
      lastWriteError = lastInitError ?? 'Firebase is not initialized.';
      debugPrint('Firebase backup skipped: $lastWriteError');
      return false;
    }
    try {
      final user = currentUser;
      if (user == null) {
        lastWriteError = 'Please sign in with your email and password.';
        debugPrint('Firebase backup skipped: $lastWriteError');
        return false;
      }
      final reference = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('app_state')
          .doc(documentId);
      final write = _writeQueue
          .catchError((Object _) {})
          .then(
            (_) => reference
                .set({
                  ...data,
                  'updatedAt': FieldValue.serverTimestamp(),
                })
                .timeout(_networkTimeout),
          );
      _writeQueue = write;
      await write;
      lastSuccessfulWriteAt = DateTime.now();
      return true;
    } catch (error) {
      lastWriteError = _formatError(error);
      debugPrint('Firebase backup failed ($documentId): $lastWriteError');
      return false;
    }
  }

  DateTime? _parseTimestamp(Object? value) {
    if (value is Timestamp) return value.toDate().toUtc();
    if (value is String) return DateTime.tryParse(value)?.toUtc();
    return null;
  }

  String _formatError(Object error) {
    if (error is TimeoutException) {
      return 'Request timed out. Check your internet connection and try again.';
    }
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'invalid-email':
          return 'Enter a valid email address.';
        case 'invalid-credential':
        case 'wrong-password':
        case 'user-not-found':
          return 'Incorrect email or password.';
        case 'user-disabled':
          return 'This account has been disabled in Firebase.';
        case 'too-many-requests':
          return 'Too many sign-in attempts. Please wait a moment and try again.';
        case 'operation-not-allowed':
        case 'configuration-not-found':
          return 'Email/Password sign-in is not enabled in Firebase Authentication.';
        case 'network-request-failed':
          return 'Network error during Firebase sign-in. Check your internet connection.';
      }
      if (error.message?.contains('CONFIGURATION_NOT_FOUND') == true) {
        return 'Email/Password sign-in is not configured in Firebase Authentication.';
      }
      return error.message ?? error.code;
    }
    if (error is FirebaseException && error.code == 'permission-denied') {
      return 'Firestore denied access. Deploy firestore.rules and check '
          'that they allow the signed-in user to access app_state.';
    }
    if (error is FirebaseException && error.code == 'unavailable') {
      return 'Firestore service is temporarily unreachable.';
    }
    return error.toString();
  }
}
