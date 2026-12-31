import 'dart:async';
import 'dart:convert';

import 'package:meenflow/core/app_services.dart';
import 'package:meenflow/core/cloud/cloud_backend.dart';

typedef Docs = Map<String, Map<String, dynamic>>;

Docs _copy(Docs d) => (jsonDecode(jsonEncode(d)) as Map)
    .map((k, v) => MapEntry(k as String, (v as Map).cast<String, dynamic>()));

void _apply(Docs docs, List<RecordWrite> writes) {
  void put(Map<String, dynamic> doc, String path, Object? Function(Object?) f) {
    final parts = path.split('.');
    var m = doc;
    for (final p in parts.take(parts.length - 1)) {
      m = m[p] as Map<String, dynamic>;
    }
    m[parts.last] = f(m[parts.last]);
  }

  for (final w in writes) {
    final key = '${w.collection}/${w.id}';
    switch (w.op) {
      case 'delete':
        docs.remove(key);
      case 'set':
        docs[key] = jsonDecode(jsonEncode(w.data)) as Map<String, dynamic>;
      case 'update':
        final doc = docs[key];
        if (doc == null) throw const WriteRejected('not found');
        w.data.forEach((k, v) => put(doc, k, (_) => v));
        w.increments
            .forEach((k, v) => put(doc, k, (old) => (old as num? ?? 0) + v));
    }
  }
}

/// The shared server. Refuses what firestore.rules refuses for stock and for
/// reused bill numbers; the full rules are tested in firestore_tests/.
class FakeServer {
  Docs docs = {};
  final passwords = <String, ({String uid, String password})>{};
  final phones = <FakePhone>[];
  bool refuseMembers = false;

  void write(List<RecordWrite> writes) {
    final next = _copy(docs);
    for (final w in writes) {
      if (w.op == 'set' &&
          w.collection == 'invoices' &&
          docs.containsKey('invoices/${w.id}')) {
        throw const WriteRejected('number used');
      }
      if (w.collection == 'members' && refuseMembers) {
        throw const WriteRejected('no permission');
      }
    }
    _apply(next, writes);
    for (final e in next.entries) {
      if (e.key.startsWith('allocations/') &&
          (e.value['soldBoxes'] as num) > (e.value['allocatedBoxes'] as num)) {
        throw const WriteRejected('oversold');
      }
      if (e.key.startsWith('consignments/')) {
        (e.value['allocated'] as Map).forEach((k, v) {
          if ((v as num) < 0 || v > ((e.value['totals'] as Map)[k] as num)) {
            throw const WriteRejected('stock');
          }
        });
      }
    }
    docs = next;
    for (final p in phones) {
      p._refresh();
    }
  }
}

/// One phone: works offline from its own copy and sends when back online.
class FakePhone implements CloudBackend, RecordStore {
  final FakeServer server;
  final _users = StreamController<CloudUser?>.broadcast();
  final _changes = StreamController<void>.broadcast();
  final _pending = <({List<RecordWrite> writes, Completer<void> done})>[];
  Docs _known = {};
  bool _online = true;
  CloudUser? user;

  FakePhone(this.server) {
    server.phones.add(this);
    _refresh();
  }

  bool get online => _online;
  set online(bool value) {
    _online = value;
    if (!value) return;
    for (final p in [..._pending]) {
      _pending.remove(p);
      _send(p.writes, p.done);
    }
    _refresh();
  }

  void _refresh() {
    if (_online) _known = _copy(server.docs);
    _changes.add(null);
  }

  Docs get _view {
    final view = _copy(_known);
    for (final p in _pending) {
      _apply(view, p.writes);
    }
    return view;
  }

  void _send(List<RecordWrite> writes, Completer<void> done) {
    try {
      server.write(writes);
      done.complete();
    } catch (e) {
      done.completeError(e);
    }
  }

  Stream<T> _live<T>(T Function() read) async* {
    yield read();
    yield* _changes.stream.map((_) => read());
  }

  @override
  Stream<List<Map<String, dynamic>>> watch(String collection) => _live(() => [
        for (final e in _view.entries)
          if (e.key.startsWith('$collection/'))
            {...e.value, 'id': e.key.substring(collection.length + 1)}
      ]);

  @override
  Future<void> commit(List<RecordWrite> writes) {
    final done = Completer<void>();
    if (_online) {
      _send(writes, done);
    } else {
      _pending.add((writes: writes, done: done));
    }
    _changes.add(null);
    return done.future;
  }

  @override
  Future<Map<String, dynamic>?> fetchFromServer(
      String collection, String id) async {
    if (!_online) throw StateError('offline');
    return server.docs['$collection/$id'];
  }

  @override
  Future<List<Map<String, dynamic>>> fetchAllFromServer(
      String collection) async {
    if (!_online) throw StateError('offline');
    return [
      for (final e in server.docs.entries)
        if (e.key.startsWith('$collection/'))
          {...e.value, 'id': e.key.substring(collection.length + 1)}
    ];
  }

  @override
  Future<void> waitForPendingWrites() async {}

  @override
  Stream<CloudUser?> get userChanges => () async* {
        yield user;
        yield* _users.stream;
      }();

  @override
  Future<void> signIn(String email, String password) async {
    final login = server.passwords[email.toLowerCase()];
    if (login == null || login.password != password) {
      throw StateError('Wrong email or password.');
    }
    _users.add(user = (uid: login.uid, email: email));
  }

  @override
  Future<void> signOut() async => _users.add(user = null);

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<void> createLogin(String email, String password,
      Future<void> Function(String uid) attach) async {
    server.passwords[email] = (uid: 'uid-$email', password: password);
    try {
      await attach('uid-$email');
    } catch (_) {
      server.passwords.remove(email);
      rethrow;
    }
  }

  @override
  Stream<Map<String, dynamic>?> watchMember(String uid) =>
      _live(() => _view['members/$uid']);

  @override
  RecordStore openCompany(String companyId) => this;
}

/// A company with an owner, two salespeople and one vehicle.
FakeServer demoServer() {
  final s = FakeServer();
  void person(String uid, String name, String role, String code) {
    s.passwords['$uid@x.test'] = (uid: uid, password: 'test-pass');
    s.docs['members/$uid'] = {
      'companyId': 'nkk',
      'name': name,
      'email': '$uid@x.test',
      'roleId': role,
      'billCode': code,
      'active': true,
    };
  }

  person('owner', 'Market Owner', 'role-owner', 'O');
  person('rashid', 'Rashid', 'role-sales', 'R');
  person('nizar', 'Nizar', 'role-sales', 'N');
  Map<String, dynamic> alloc(String item, String species, String who, int n) =>
      {
        'consignmentId': 'v1',
        'fishItemId': item,
        'vehicleNumber': 'GA-07',
        'originLocation': 'Goa',
        'species': species,
        'salespersonId': who,
        'salespersonName': who,
        'allocatedBoxes': n,
        'soldBoxes': 0,
        'allocatedAt': '2026-01-01T06:00:00',
      };
  Map<String, dynamic> item(String id, String species, int boxes) => {
        'id': id,
        'species': species,
        'totalBoxes': boxes,
        'kgPerBox': 20,
        'weightKg': boxes * 20,
      };
  s.docs.addAll({
    'company/nkk': {'name': 'Test Fish Co'},
    'roles/role-sales': {
      'name': 'Salesperson',
      'permissions': ['createSales', 'manageCustomers'],
    },
    'consignments/v1': {
      'lrNumber': 'LR-1001',
      'vehicleNumber': 'GA-07',
      'originLocation': 'Goa',
      'supplierName': 'Goa Marine',
      'settlementType': 'commission',
      'commissionPercent': 6,
      'acceptedAt': '2026-01-01T05:00:00',
      'createdAt': '2026-01-01T05:00:00',
      'items': [item('king', 'King Fish', 25), item('ayila', 'Mackerel', 40)],
      'totals': {'king': 25, 'ayila': 40},
      'allocated': {'king': 10, 'ayila': 15},
      'bottom': {'king': 560, 'ayila': 210},
    },
    'consignments/v2': {
      'vehicleNumber': 'KL-07',
      'originLocation': 'Ernakulam',
      'supplierName': 'Cochin',
      'settlementType': 'cash',
      'commissionPercent': 0,
      'acceptedAt': '2025-12-31T05:00:00',
      'createdAt': '2025-12-31T05:00:00',
      'items': [item('prawn', 'Tiger Prawns', 15)],
      'totals': {'prawn': 15},
      'allocated': {'prawn': 0},
      'bottom': {'prawn': 760},
    },
    'itemCosts/prawn': {'costPerKg': 700},
    'allocations/a1': alloc('king', 'King Fish', 'rashid', 10),
    'allocations/a2': alloc('ayila', 'Mackerel', 'nizar', 15),
    'mainCustomers/m1': {'name': 'Metro Fish Traders', 'phone': '9847011122'},
    'subCustomers/s1': {
      'mainCustomerId': 'm1',
      'name': 'Metro Branch 1',
      'phone': '',
    },
    'origins/o1': {'name': 'Goa'},
    'origins/o2': {'name': 'Ernakulam'},
    'items/i1': {'name': 'King Fish'},
    'crates/CR-101': {
      'crateNumber': 'CR-101',
      'status': 'available',
      'assignedTo': null,
      'updatedAt': '2026-01-01T05:00:00',
    },
  });
  return s;
}

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 5));

/// Starts the app's services on [phone] and signs [who] in.
Future<AppServices> startApp(FakePhone phone, String who) async {
  final app = AppServices(phone);
  await settle();
  await app.auth.signIn('$who@x.test', 'test-pass');
  await settle();
  return app;
}
