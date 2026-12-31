import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../core/cloud/cloud_backend.dart';
import 'firebase_options.dart';

class FirebaseBackend implements CloudBackend {
  final bool useEmulators;
  FirebaseBackend._(this.useEmulators);

  static Future<FirebaseBackend> start({bool useEmulators = false}) async {
    await Firebase.initializeApp(
        options: meenflowFirebaseOptions(useEmulators: useEmulators));
    // Keeps data and unsent changes on the device while offline.
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      webPersistentTabManager: WebPersistentMultipleTabManager(),
    );
    if (useEmulators) {
      FirebaseFirestore.instance.useFirestoreEmulator('localhost', 8181);
      await FirebaseAuth.instance.useAuthEmulator('localhost', 9099);
    }
    return FirebaseBackend._(useEmulators);
  }

  @override
  Stream<CloudUser?> get userChanges => FirebaseAuth.instance
      .authStateChanges()
      .map((u) => u == null ? null : (uid: u.uid, email: u.email ?? ''));

  @override
  Future<void> signIn(String email, String password) =>
      _friendly(() => FirebaseAuth.instance
          .signInWithEmailAndPassword(email: email, password: password));

  @override
  Future<void> signOut() => FirebaseAuth.instance.signOut();

  @override
  Future<void> sendPasswordReset(String email) => _friendly(
      () => FirebaseAuth.instance.sendPasswordResetEmail(email: email));

  @override
  Future<void> createLogin(String email, String password,
      Future<void> Function(String uid) attach) async {
    // A second app instance, because creating a login signs that login in.
    const name = 'create-login';
    var app = Firebase.apps.where((a) => a.name == name).firstOrNull;
    final isNew = app == null;
    app ??= await Firebase.initializeApp(
        name: name,
        options: meenflowFirebaseOptions(useEmulators: useEmulators));
    final auth = FirebaseAuth.instanceFor(app: app);
    if (useEmulators && isNew) await auth.useAuthEmulator('localhost', 9099);
    await _friendly(() async {
      final login = await auth.createUserWithEmailAndPassword(
          email: email, password: password);
      try {
        await attach(login.user!.uid);
      } catch (_) {
        await login.user!.delete();
        rethrow;
      } finally {
        await auth.signOut();
      }
    });
  }

  @override
  Stream<Map<String, dynamic>?> watchMember(String uid) =>
      FirebaseFirestore.instance
          .doc('members/$uid')
          .snapshots(includeMetadataChanges: true)
          // Offline and never seen here: wait for the server's answer.
          .where((s) => s.exists || !s.metadata.isFromCache)
          .map((s) => s.data());

  @override
  RecordStore openCompany(String companyId) => FirestoreRecordStore(companyId);

  static Future<void> _friendly(Future<void> Function() run) async {
    try {
      await run();
    } on FirebaseAuthException catch (e) {
      throw StateError(switch (e.code) {
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' ||
        'invalid-email' ||
        'user-disabled' =>
          'Wrong email or password.',
        'email-already-in-use' => 'This email already has a login.',
        'weak-password' => 'Use a password with at least 6 characters.',
        'too-many-requests' => 'Too many attempts. Wait a few minutes.',
        'network-request-failed' => 'No internet connection.',
        _ => e.message ?? 'Sign-in failed (${e.code}).',
      });
    }
  }
}

class FirestoreRecordStore implements RecordStore {
  final String companyId;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  FirestoreRecordStore(this.companyId);

  DocumentReference<Map<String, dynamic>> _doc(String collection, String id) =>
      switch (collection) {
        RecordStore.members => _db.doc('members/$id'),
        RecordStore.company => _db.doc('companies/$companyId'),
        _ => _db.doc('companies/$companyId/$collection/$id'),
      };

  @override
  Stream<List<Map<String, dynamic>>> watch(String collection) {
    if (collection == RecordStore.company) {
      return _doc(collection, companyId).snapshots().map((s) => [
            if (s.exists) {...s.data()!, 'id': s.id}
          ]);
    }
    return _query(collection).snapshots().map((s) => _records(s.docs));
  }

  Query<Map<String, dynamic>> _query(String collection) =>
      collection == RecordStore.members
          ? _db.collection('members').where('companyId', isEqualTo: companyId)
          : _db.collection('companies/$companyId/$collection');

  static List<Map<String, dynamic>> _records(
          List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) =>
      docs.map((d) => {...d.data(), 'id': d.id}).toList();

  @override
  Future<void> commit(List<RecordWrite> writes) async {
    final batch = _db.batch();
    for (final w in writes) {
      final ref = _doc(w.collection, w.id);
      switch (w.op) {
        case 'set':
          batch.set(ref, w.data);
        case 'update':
          batch.update(ref, {
            ...w.data,
            for (final e in w.increments.entries)
              e.key: FieldValue.increment(e.value),
          });
        case 'delete':
          batch.delete(ref);
      }
    }
    try {
      await batch.commit();
    } on FirebaseException catch (e) {
      if (const {
        'permission-denied',
        'not-found',
        'failed-precondition',
        'invalid-argument',
        'already-exists',
      }.contains(e.code)) {
        throw WriteRejected(e.message ?? e.code);
      }
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>?> fetchFromServer(
      String collection, String id) async {
    final snap =
        await _doc(collection, id).get(const GetOptions(source: Source.server));
    return snap.data();
  }

  @override
  Future<List<Map<String, dynamic>>> fetchAllFromServer(
      String collection) async {
    final query = _query(collection);
    // While a screen watches the same records, a server read can be answered
    // from this device. The count always comes from the server, so it proves
    // that we are connected and that nothing is missing.
    final expected = (await query.count().get()).count ?? 0;
    final snap = await query.get(const GetOptions(source: Source.server));
    final saved = snap.docs.where((d) => !d.metadata.hasPendingWrites).toList();
    if (saved.length < expected) {
      throw StateError('Received ${saved.length} of $expected $collection.');
    }
    return _records(saved);
  }

  @override
  Future<void> waitForPendingWrites() => _db.waitForPendingWrites();
}
