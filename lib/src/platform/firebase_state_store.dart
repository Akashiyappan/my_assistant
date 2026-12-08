import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

/// Per-install cloud backup for structured utility data.
///
/// Anonymous Firebase Auth keeps each installation's data private. Linking an
/// account can be added later if cross-device recovery is needed.
class FirebaseStateStore {
  FirebaseStateStore._();

  static final FirebaseStateStore instance = FirebaseStateStore._();
  static Future<void> _writeQueue = Future<void>.value();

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

  Future<void> write(Map<String, dynamic> data) async {
    await writeDocument('utilities', data);
  }

  Future<void> writeLastDestination(Map<String, dynamic> data) {
    return writeDocument('last_destination', data);
  }

  Future<void> writeDocument(
    String documentId,
    Map<String, dynamic> data,
  ) async {
    if (Firebase.apps.isEmpty) return;
    try {
      final user = await _currentUser();
      if (user == null) return;
      final reference = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('app_state')
          .doc(documentId);
      final write = _writeQueue
          .catchError((Object _) {})
          .then((_) => reference.set({
                ...data,
                'updatedAt': FieldValue.serverTimestamp(),
              }));
      _writeQueue = write;
      await write;
    } catch (_) {
      // Local preferences remain the source of truth when offline or when
      // Firebase Auth / Firestore has not yet been enabled in the project.
    }
  }

  Future<User?> _currentUser() async {
    final auth = FirebaseAuth.instance;
    if (auth.currentUser != null) return auth.currentUser;
    try {
      return (await auth.signInAnonymously()).user;
    } catch (_) {
      return null;
    }
  }
}
