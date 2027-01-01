import 'package:uuid/uuid.dart';

import '../cloud/cloud_backend.dart';
import '../cloud/cloud_service.dart';

class SupplierMaster {
  final String id;
  final String name;
  final String phone;
  final String originLocation;
  final bool isCommission;
  final double defaultCommissionPercent;

  const SupplierMaster({
    required this.id,
    required this.name,
    this.phone = '',
    this.originLocation = '',
    this.isCommission = true,
    this.defaultCommissionPercent = 6.0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'originLocation': originLocation,
        'isCommission': isCommission,
        'defaultCommissionPercent': defaultCommissionPercent,
      };

  factory SupplierMaster.fromJson(Map<String, dynamic> json) => SupplierMaster(
        id: json['id'] as String,
        name: json['name'] as String,
        phone: json['phone'] as String? ?? '',
        originLocation: json['originLocation'] as String? ?? '',
        isCommission: json['isCommission'] as bool? ?? true,
        defaultCommissionPercent:
            (json['defaultCommissionPercent'] as num?)?.toDouble() ?? 6.0,
      );
}

class FishItemMaster {
  final String id;
  final String name;

  const FishItemMaster({required this.id, required this.name});

  factory FishItemMaster.fromJson(Map<String, dynamic> json) =>
      FishItemMaster(id: json['id'] as String, name: json['name'] as String);
}

/// An area customers belong to. Its collectors see those customers' dues.
class LocationMaster {
  final String id;
  final String name;
  final List<String> collectorIds;

  const LocationMaster({
    required this.id,
    required this.name,
    this.collectorIds = const [],
  });

  factory LocationMaster.fromJson(Map<String, dynamic> json) => LocationMaster(
        id: json['id'] as String,
        name: json['name'] as String,
        collectorIds: List<String>.from(json['collectorIds'] as List? ?? []),
      );
}

class MainCustomerMaster {
  final String id;
  final String name;
  final String phone;

  /// Empty for customers added before locations existed.
  final String locationId;

  const MainCustomerMaster({
    required this.id,
    required this.name,
    this.phone = '',
    this.locationId = '',
  });

  factory MainCustomerMaster.fromJson(Map<String, dynamic> json) =>
      MainCustomerMaster(
        id: json['id'] as String,
        name: json['name'] as String,
        phone: json['phone'] as String? ?? '',
        locationId: json['locationId'] as String? ?? '',
      );
}

class SubCustomerMaster {
  final String id;
  final String mainCustomerId;
  final String name;
  final String phone;

  const SubCustomerMaster({
    required this.id,
    required this.mainCustomerId,
    required this.name,
    this.phone = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'mainCustomerId': mainCustomerId,
        'name': name,
        'phone': phone,
      };

  factory SubCustomerMaster.fromJson(Map<String, dynamic> json) =>
      SubCustomerMaster(
        id: json['id'] as String,
        mainCustomerId: json['mainCustomerId'] as String,
        name: json['name'] as String,
        phone: json['phone'] as String? ?? '',
      );
}

class MastersService extends CloudService {
  static const _suppliersCol = 'suppliers';
  static const _itemsCol = 'items';
  static const _originsCol = 'origins';
  static const _locationsCol = 'locations';
  static const _mainCol = 'mainCustomers';
  static const _subCol = 'subCustomers';
  final Uuid _uuid = const Uuid();

  List<({String id, String name})> _origins = [];
  List<SupplierMaster> _suppliers = [];
  List<FishItemMaster> _items = [];
  List<LocationMaster> _locations = [];
  List<MainCustomerMaster> _mainCustomers = [];
  List<SubCustomerMaster> _subCustomers = [];

  MastersService(super.queue);

  List<String> get origins => _origins.map((o) => o.name).toList();
  List<SupplierMaster> get suppliers => List.unmodifiable(_suppliers);
  List<FishItemMaster> get items => List.unmodifiable(_items);
  List<LocationMaster> get locations => List.unmodifiable(_locations);
  List<MainCustomerMaster> get mainCustomers =>
      List.unmodifiable(_mainCustomers);
  List<SubCustomerMaster> get subCustomers => List.unmodifiable(_subCustomers);

  @override
  void startWatching() {
    List<T> sorted<T>(List<Map<String, dynamic>> records,
        T Function(Map<String, dynamic>) parse) {
      String key(Map<String, dynamic> r) => '${r['name']}'.toLowerCase();
      records.sort((a, b) => key(a).compareTo(key(b)));
      return parseAll(records, parse);
    }

    watchList(
        _suppliersCol, (r) => _suppliers = sorted(r, SupplierMaster.fromJson));
    watchList(_itemsCol, (r) => _items = sorted(r, FishItemMaster.fromJson));
    watchList(
        _originsCol,
        (r) => _origins = sorted(
            r, (o) => (id: o['id'] as String, name: o['name'] as String)));
    watchList(
        _locationsCol, (r) => _locations = sorted(r, LocationMaster.fromJson));
    watchList(_mainCol,
        (r) => _mainCustomers = sorted(r, MainCustomerMaster.fromJson));
    watchList(
        _subCol, (r) => _subCustomers = sorted(r, SubCustomerMaster.fromJson));
  }

  @override
  void clear() {
    _origins = [];
    _suppliers = [];
    _items = [];
    _locations = [];
    _mainCustomers = [];
    _subCustomers = [];
  }

  void _set(String collection, String id, Map<String, dynamic> data) =>
      queue.submitSimple([RecordWrite.set(collection, id, data..remove('id'))]);

  void _delete(String collection, String id) =>
      queue.submitSimple([RecordWrite.delete(collection, id)]);

  bool _hasOrigin(String name) =>
      _origins.any((o) => o.name.toLowerCase() == name.toLowerCase());

  /// Phone for a bill's customer label ("Main → Sub"): the sub-customer's own
  /// number if there is one, otherwise the main customer's.
  String? phoneForCustomer(String label) {
    final parts = label.split(' → ');
    final main = mainCustomerOf(label);
    if (main == null) return null;
    if (parts.length > 1) {
      final sub = _subCustomers
          .where((s) =>
              s.mainCustomerId == main.id && _norm(s.name) == _norm(parts[1]))
          .firstOrNull;
      if (sub != null && sub.phone.isNotEmpty) return sub.phone;
    }
    return main.phone.isEmpty ? null : main.phone;
  }

  static String _norm(String v) => v.trim().toLowerCase();

  /// The main customer in a bill's customer label ("Main → Sub").
  MainCustomerMaster? mainCustomerOf(String label) {
    final name = _norm(label.split(' → ').first);
    return _mainCustomers.where((m) => _norm(m.name) == name).firstOrNull;
  }

  /// Every name a bill can carry: "Main" and "Main → Sub".
  List<String> get customerLabels => [
        for (final m in _mainCustomers) ...[
          m.name,
          for (final s in _subCustomers)
            if (s.mainCustomerId == m.id) '${m.name} → ${s.name}',
        ],
      ];

  /// What the customers in this person's locations owe.
  double dueForCollector(String? uid, Map<String, double> balances) {
    final mine = {
      for (final l in _locations)
        if (l.collectorIds.contains(uid)) l.id
    };
    return _mainCustomers
        .where((m) => mine.contains(m.locationId))
        .expand((m) => balancesUnder(m, balances).values)
        .where((b) => b > 0)
        .fold(0, (sum, b) => sum + b);
  }

  LocationMaster? locationById(String id) =>
      _locations.where((l) => l.id == id).firstOrNull;

  /// The balance of a main customer and of each sub-customer, by label.
  Map<String, double> balancesUnder(
      MainCustomerMaster main, Map<String, double> balances) {
    final result = {
      for (final e in balances.entries)
        if (_norm(e.key.split(' → ').first) == _norm(main.name)) e.key: e.value,
    };
    final seen = result.keys.map(_norm).toSet();
    for (final label in [
      main.name,
      for (final s in _subCustomers)
        if (s.mainCustomerId == main.id) '${main.name} → ${s.name}',
    ]) {
      if (seen.add(_norm(label))) result[label] = 0;
    }
    return result;
  }

  Future<void> saveLocation({
    String? id,
    required String name,
    required Set<String> collectorIds,
  }) async {
    if (name.trim().isEmpty) throw StateError('Enter the location name.');
    if (_locations.any((l) => l.id != id && _norm(l.name) == _norm(name))) {
      throw StateError('Location "${name.trim()}" already exists.');
    }
    _set(_locationsCol, id ?? _uuid.v4(), {
      'name': name.trim(),
      'collectorIds': collectorIds.toList(),
    });
  }

  Future<void> deleteLocation(String id) async => _delete(_locationsCol, id);

  Future<void> addOrigin(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw StateError('Enter the origin.');
    if (_hasOrigin(trimmed)) {
      throw StateError('Origin "$trimmed" already exists.');
    }
    _set(_originsCol, _uuid.v4(), {'name': trimmed});
  }

  Future<void> updateOrigin(String oldName, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    final old = _origins.where((o) => o.name == oldName).firstOrNull;
    if (old == null) return;
    final isRecase = trimmed.toLowerCase() == oldName.toLowerCase();
    if (!isRecase && _hasOrigin(trimmed)) {
      throw StateError('Origin "$trimmed" already exists.');
    }
    queue.submitSimple([
      RecordWrite.set(_originsCol, old.id, {'name': trimmed}),
      // Suppliers from there follow the new name.
      for (final s in _suppliers)
        if (_norm(s.originLocation) == _norm(oldName))
          RecordWrite.update(_suppliersCol, s.id, {'originLocation': trimmed}),
    ]);
  }

  Future<void> deleteOrigin(String name) async {
    final old = _origins.where((o) => o.name == name).firstOrNull;
    if (old != null) _delete(_originsCol, old.id);
  }

  static void _check(String what, String name, Iterable<String> others) {
    if (name.trim().isEmpty) throw StateError('Enter the $what name.');
    if (others.any((o) => _norm(o) == _norm(name))) {
      throw StateError('"${name.trim()}" already exists.');
    }
  }

  Future<void> addSupplier({
    required String name,
    required String phone,
    required String originLocation,
    required bool isCommission,
    required double commissionPercent,
  }) =>
      updateSupplier(
        id: _uuid.v4(),
        name: name,
        phone: phone,
        originLocation: originLocation,
        isCommission: isCommission,
        commissionPercent: commissionPercent,
      );

  Future<void> updateSupplier({
    required String id,
    required String name,
    required String phone,
    required String originLocation,
    required bool isCommission,
    required double commissionPercent,
  }) async {
    _check('supplier', name,
        _suppliers.where((s) => s.id != id).map((s) => s.name));
    _set(
        _suppliersCol,
        id,
        SupplierMaster(
          id: id,
          name: name.trim(),
          phone: phone.trim(),
          originLocation: originLocation.trim(),
          isCommission: isCommission,
          defaultCommissionPercent: isCommission ? commissionPercent : 0,
        ).toJson());
  }

  Future<void> deleteSupplier(String id) async => _delete(_suppliersCol, id);

  Future<void> addFishItem(String name) async {
    _check('fish', name, _items.map((i) => i.name));
    _set(_itemsCol, _uuid.v4(), {'name': name.trim()});
  }

  Future<void> updateFishItem(String id, String newName) async {
    _check('fish', newName, _items.where((i) => i.id != id).map((i) => i.name));
    queue.submitSimple([
      RecordWrite.update(_itemsCol, id, {'name': newName.trim()})
    ]);
  }

  Future<void> deleteFishItem(String id) async => _delete(_itemsCol, id);

  /// Names must differ, because bills and balances are kept by name.
  Future<void> saveMainCustomer({
    String? id,
    required String name,
    required String phone,
    required String locationId,
  }) async {
    _check('customer', name,
        _mainCustomers.where((m) => m.id != id).map((m) => m.name));
    // The arrow separates main and sub-customer on bills.
    if (name.contains('→')) throw StateError('Remove → from the name.');
    _set(_mainCol, id ?? _uuid.v4(), {
      'name': name.trim(),
      'phone': phone.trim(),
      'locationId': locationId,
    });
  }

  Future<void> deleteMainCustomer(String id) async => _delete(_mainCol, id);

  Future<void> addSubCustomer(
      String mainCustomerId, String name, String phone) async {
    _check(
        'sub-customer',
        name,
        _subCustomers
            .where((s) => s.mainCustomerId == mainCustomerId)
            .map((s) => s.name));
    _set(_subCol, _uuid.v4(), {
      'mainCustomerId': mainCustomerId,
      'name': name.trim(),
      'phone': phone.trim(),
    });
  }

  Future<void> updateSubCustomer(String id, String name, String phone) async {
    final main =
        _subCustomers.where((s) => s.id == id).firstOrNull?.mainCustomerId;
    _check(
        'sub-customer',
        name,
        _subCustomers
            .where((s) => s.id != id && s.mainCustomerId == main)
            .map((s) => s.name));
    queue.submitSimple([
      RecordWrite.update(
          _subCol, id, {'name': name.trim(), 'phone': phone.trim()})
    ]);
  }

  Future<void> deleteSubCustomer(String id) async => _delete(_subCol, id);
}
