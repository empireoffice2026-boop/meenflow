/// One write inside an atomic batch. Plain JSON, so it can be kept on the
/// device until the server has accepted it.
class RecordWrite {
  final String collection;
  final String id;
  final String op; // 'set', 'update' or 'delete'
  final Map<String, dynamic> data;

  /// Numbers to add on the server. Keys may be dotted paths into a map.
  final Map<String, num> increments;

  const RecordWrite.set(this.collection, this.id, this.data)
      : op = 'set',
        increments = const {};
  const RecordWrite.update(this.collection, this.id, this.data,
      {this.increments = const {}})
      : op = 'update';
  const RecordWrite.delete(this.collection, this.id)
      : op = 'delete',
        data = const {},
        increments = const {};
  const RecordWrite._(
      this.collection, this.id, this.op, this.data, this.increments);

  Map<String, dynamic> toJson() => {
        'collection': collection,
        'id': id,
        'op': op,
        'data': data,
        'increments': increments,
      };

  factory RecordWrite.fromJson(Map<String, dynamic> json) => RecordWrite._(
        json['collection'] as String,
        json['id'] as String,
        json['op'] as String,
        (json['data'] as Map).cast<String, dynamic>(),
        (json['increments'] as Map).cast<String, num>(),
      );
}

/// The server looked at a write and refused it. Retrying unchanged is useless.
class WriteRejected implements Exception {
  final String message;
  const WriteRejected([this.message = 'Not accepted by the server.']);
  @override
  String toString() => message;
}

/// Shared data of one company. Records carry their document id as 'id'.
abstract class RecordStore {
  static const members = 'members';
  static const company = 'company';

  Stream<List<Map<String, dynamic>>> watch(String collection);

  /// Applies all writes or none. Local listeners see the change at once; the
  /// future completes only when the server has accepted it.
  Future<void> commit(List<RecordWrite> writes);

  /// Reads one record from the server, never from the local cache.
  Future<Map<String, dynamic>?> fetchFromServer(String collection, String id);

  /// Reads every saved record of a collection. Fails when the server cannot be
  /// reached or some are missing. Changes not yet accepted are left out.
  Future<List<Map<String, dynamic>>> fetchAllFromServer(String collection);

  /// Completes once writes left over from an earlier run have been answered.
  Future<void> waitForPendingWrites();
}

typedef CloudUser = ({String uid, String email});

/// Sign-in plus access to company data. Firebase in the app, a fake in tests.
abstract class CloudBackend {
  Stream<CloudUser?> get userChanges;
  Future<void> signIn(String email, String password);
  Future<void> signOut();
  Future<void> sendPasswordReset(String email);

  /// Creates a login for someone else without signing the current user out.
  /// If [attach] fails the new login is removed again.
  Future<void> createLogin(
      String email, String password, Future<void> Function(String uid) attach);

  Stream<Map<String, dynamic>?> watchMember(String uid);
  RecordStore openCompany(String companyId);
}
