import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Per-install cloud backup for structured utility data.
///
/// Anonymous Firebase Auth keeps each installation's data private. Linking an
/// account can be added later if cross-device recovery is needed.
class FirebaseStateStore {
  FirebaseStateStore._();

  static final FirebaseStateStore instance = FirebaseStateStore._();
  static Future<void> _writeQueue = Future<void>.value();

  String? lastWriteError;
  DateTime? lastSuccessfulWriteAt;

  Future<({bool available, Map<String, dynamic>? data})> read() async {
    return readDocument('utilities');
  }

  Future<({bool available, Map<String, dynamic>? data})> readLastDestination() {
    return readDocument('last_destination');
  }

  Future<({bool available, Map<String, dynamic>? data})> readDocument(
    String documentId,
  ) async {
    if (Firebase.apps.isEmpty) return (available: false, data: null);
    try {
      final user = await _currentUser();
      if (user == null) return (available: false, data: null);
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('app_state')
          .doc(documentId)
          .get();
      return (available: true, data: snapshot.data());
    } catch (_) {
      return (available: false, data: null);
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
    if (Firebase.apps.isEmpty) {
      lastWriteError = 'Firebase is not initialized.';
      debugPrint('Firebase backup skipped: $lastWriteError');
      return false;
    }
    try {
      final user = await _currentUser();
      if (user == null) {
        lastWriteError = 'Firebase sign-in returned no user.';
        debugPrint('Firebase backup failed: $lastWriteError');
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
            (_) => reference.set({
              ...data,
              'updatedAt': FieldValue.serverTimestamp(),
            }),
          );
      _writeQueue = write;
      await write;
      lastSuccessfulWriteAt = DateTime.now();
      return true;
    } catch (error) {
      if (error is FirebaseAuthException &&
          (error.code == 'operation-not-allowed' ||
              error.code == 'configuration-not-found' ||
              error.message?.contains('CONFIGURATION_NOT_FOUND') == true)) {
        lastWriteError =
            'Anonymous sign-in is not enabled. In Firebase Console, open '
            'Authentication > Sign-in method and enable Anonymous.';
      } else if (error is FirebaseException &&
          error.code == 'permission-denied') {
        lastWriteError =
            'Firestore denied the write. Deploy firestore.rules and check '
            'that they allow the signed-in user to write their app_state.';
      } else {
        lastWriteError = error.toString();
      }
      debugPrint('Firebase backup failed: $error');
      return false;
    }
  }

  Future<User?> _currentUser() async {
    final auth = FirebaseAuth.instance;
    if (auth.currentUser != null) return auth.currentUser;
    try {
      return (await auth.signInAnonymously()).user;
    } catch (error) {
      debugPrint('Firebase anonymous sign-in failed: $error');
      rethrow;
    }
  }
}
