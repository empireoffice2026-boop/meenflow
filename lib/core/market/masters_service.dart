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
  final double defaultKgPerBox;
  final double defaultBottomPrice;

  const FishItemMaster({
    required this.id,
    required this.name,
    this.defaultKgPerBox = 25.0,
    this.defaultBottomPrice = 200.0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'defaultKgPerBox': defaultKgPerBox,
        'defaultBottomPrice': defaultBottomPrice,
      };

  factory FishItemMaster.fromJson(Map<String, dynamic> json) => FishItemMaster(
        id: json['id'] as String,
        name: json['name'] as String,
        defaultKgPerBox: (json['defaultKgPerBox'] as num?)?.toDouble() ?? 25.0,
        defaultBottomPrice:
            (json['defaultBottomPrice'] as num?)?.toDouble() ?? 200.0,
      );
}

class MainCustomerMaster {
  final String id;
  final String name;
  final String phone;

  const MainCustomerMaster({
    required this.id,
    required this.name,
    this.phone = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
      };

  factory MainCustomerMaster.fromJson(Map<String, dynamic> json) =>
      MainCustomerMaster(
        id: json['id'] as String,
        name: json['name'] as String,
        phone: json['phone'] as String? ?? '',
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
  static const _mainCol = 'mainCustomers';
  static const _subCol = 'subCustomers';
  final Uuid _uuid = const Uuid();

  List<({String id, String name})> _origins = [];
  List<SupplierMaster> _suppliers = [];
  List<FishItemMaster> _items = [];
  List<MainCustomerMaster> _mainCustomers = [];
  List<SubCustomerMaster> _subCustomers = [];

  MastersService(super.queue);

  List<String> get origins => _origins.map((o) => o.name).toList();
  List<SupplierMaster> get suppliers => List.unmodifiable(_suppliers);
  List<FishItemMaster> get items => List.unmodifiable(_items);
  List<MainCustomerMaster> get mainCustomers =>
      List.unmodifiable(_mainCustomers);
  List<SubCustomerMaster> get subCustomers => List.unmodifiable(_subCustomers);

  @override
  void startWatching() {
    List<T> sorted<T>(List<Map<String, dynamic>> records,
        T Function(Map<String, dynamic>) parse) {
      String key(Map<String, dynamic> r) => (r['name'] as String).toLowerCase();
      records.sort((a, b) => key(a).compareTo(key(b)));
      return records.map(parse).toList();
    }

    watchList(
        _suppliersCol, (r) => _suppliers = sorted(r, SupplierMaster.fromJson));
    watchList(_itemsCol, (r) => _items = sorted(r, FishItemMaster.fromJson));
    watchList(
        _originsCol,
        (r) => _origins = sorted(
            r, (o) => (id: o['id'] as String, name: o['name'] as String)));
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
    String norm(String v) => v.trim().toLowerCase();
    final parts = label.split(' → ');
    final main = _mainCustomers
        .where((m) => norm(m.name) == norm(parts.first))
        .firstOrNull;
    if (main == null) return null;
    if (parts.length > 1) {
      final sub = _subCustomers
          .where((s) =>
              s.mainCustomerId == main.id && norm(s.name) == norm(parts[1]))
          .firstOrNull;
      if (sub != null && sub.phone.isNotEmpty) return sub.phone;
    }
    return main.phone.isEmpty ? null : main.phone;
  }

  Future<void> addOrigin(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || _hasOrigin(trimmed)) return;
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
    _set(_originsCol, old.id, {'name': trimmed});
  }

  Future<void> deleteOrigin(String name) async {
    final old = _origins.where((o) => o.name == name).firstOrNull;
    if (old != null) _delete(_originsCol, old.id);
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
    if (name.trim().isEmpty) return;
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

  Future<void> addFishItem(
      String name, double kgPerBox, double bottomPrice) async {
    final id = _uuid.v4();
    _set(
        _itemsCol,
        id,
        FishItemMaster(
          id: id,
          name: name.trim(),
          defaultKgPerBox: kgPerBox,
          defaultBottomPrice: bottomPrice,
        ).toJson());
  }

  Future<void> updateFishItem(String id, String newName) async {
    if (newName.trim().isEmpty) return;
    queue.submitSimple([
      RecordWrite.update(_itemsCol, id, {'name': newName.trim()})
    ]);
  }

  Future<void> deleteFishItem(String id) async => _delete(_itemsCol, id);

  Future<void> addMainCustomer(String name, String phone) =>
      updateMainCustomer(_uuid.v4(), name, phone);

  Future<void> updateMainCustomer(String id, String name, String phone) async {
    if (name.trim().isEmpty) return;
    _set(_mainCol, id, {'name': name.trim(), 'phone': phone.trim()});
  }

  Future<void> deleteMainCustomer(String id) async => _delete(_mainCol, id);

  Future<void> addSubCustomer(
      String mainCustomerId, String name, String phone) async {
    if (name.trim().isEmpty) return;
    _set(_subCol, _uuid.v4(), {
      'mainCustomerId': mainCustomerId,
      'name': name.trim(),
      'phone': phone.trim(),
    });
  }

  Future<void> updateSubCustomer(String id, String name, String phone) async {
    if (name.trim().isEmpty) return;
    queue.submitSimple([
      RecordWrite.update(
          _subCol, id, {'name': name.trim(), 'phone': phone.trim()})
    ]);
  }

  Future<void> deleteSubCustomer(String id) async => _delete(_subCol, id);
}
