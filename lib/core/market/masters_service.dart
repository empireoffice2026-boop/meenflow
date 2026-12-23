import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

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

class UnitMaster {
  final String id;
  final String name;
  final double kgEquivalent;

  const UnitMaster({
    required this.id,
    required this.name,
    this.kgEquivalent = 1.0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kgEquivalent': kgEquivalent,
      };

  factory UnitMaster.fromJson(Map<String, dynamic> json) => UnitMaster(
        id: json['id'] as String,
        name: json['name'] as String,
        kgEquivalent: (json['kgEquivalent'] as num?)?.toDouble() ?? 1.0,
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

class MastersService extends ChangeNotifier {
  static const _itemsKey = 'meenflow_master_items_v1';
  static const _unitsKey = 'meenflow_master_units_v1';
  static const _originsKey = 'meenflow_master_origins_v1';
  static const _suppliersKey = 'meenflow_master_suppliers_v1';
  static const _mainCustKey = 'meenflow_master_main_cust_v1';
  static const _subCustKey = 'meenflow_master_sub_cust_v1';
  final Uuid _uuid = const Uuid();

  List<UnitMaster> _units = [];
  List<String> _origins = [];
  List<SupplierMaster> _suppliers = [];
  List<FishItemMaster> _items = [];
  List<MainCustomerMaster> _mainCustomers = [];
  List<SubCustomerMaster> _subCustomers = [];

  List<UnitMaster> get units => List.unmodifiable(_units);
  List<String> get origins => List.unmodifiable(_origins);
  List<SupplierMaster> get suppliers => List.unmodifiable(_suppliers);
  List<FishItemMaster> get items => List.unmodifiable(_items);
  List<MainCustomerMaster> get mainCustomers =>
      List.unmodifiable(_mainCustomers);
  List<SubCustomerMaster> get subCustomers => List.unmodifiable(_subCustomers);

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final uRaw = prefs.getString(_unitsKey);
    final oRaw = prefs.getString(_originsKey);
    final supRaw = prefs.getString(_suppliersKey);
    final iRaw = prefs.getString(_itemsKey);
    final mRaw = prefs.getString(_mainCustKey);
    final sRaw = prefs.getString(_subCustKey);

    if (uRaw != null) {
      _units = (jsonDecode(uRaw) as List)
          .map((e) => UnitMaster.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    if (oRaw != null) {
      _origins = (jsonDecode(oRaw) as List).cast<String>();
    }
    if (supRaw != null) {
      _suppliers = (jsonDecode(supRaw) as List)
          .map((e) => SupplierMaster.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    if (iRaw != null) {
      _items = (jsonDecode(iRaw) as List)
          .map((e) => FishItemMaster.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    if (mRaw != null) {
      _mainCustomers = (jsonDecode(mRaw) as List)
          .map((e) => MainCustomerMaster.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    if (sRaw != null) {
      _subCustomers = (jsonDecode(sRaw) as List)
          .map((e) => SubCustomerMaster.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    if (_items.isEmpty) {
      _seedDefaults();
      await _persist();
    }
    notifyListeners();
  }

  void _seedDefaults() {
    _origins = ['Goa', 'Ernakulam', 'Mangalore', 'Kozhikode'];
    _suppliers = const [
      SupplierMaster(
        id: 'sup-1',
        name: 'Goa Marine Suppliers',
        phone: '9822011122',
        originLocation: 'Goa',
        isCommission: true,
        defaultCommissionPercent: 6.0,
      ),
      SupplierMaster(
        id: 'sup-2',
        name: 'Cochin Harbor Agents',
        phone: '9847055566',
        originLocation: 'Ernakulam',
        isCommission: false,
        defaultCommissionPercent: 0.0,
      ),
    ];
    _units = const [
      UnitMaster(id: 'u-1', name: 'Box (25 kg)', kgEquivalent: 25),
      UnitMaster(id: 'u-2', name: 'Box (50 kg)', kgEquivalent: 50),
      UnitMaster(id: 'u-3', name: 'Crate (20 kg)', kgEquivalent: 20),
      UnitMaster(id: 'u-4', name: 'Kg', kgEquivalent: 1),
    ];
    _items = const [
      FishItemMaster(
          id: 'item-1',
          name: 'King Fish (Neymeen)',
          defaultKgPerBox: 25,
          defaultBottomPrice: 560),
      FishItemMaster(
          id: 'item-2',
          name: 'Indian Mackerel (Ayila)',
          defaultKgPerBox: 20,
          defaultBottomPrice: 210),
      FishItemMaster(
          id: 'item-3',
          name: 'Tiger Prawns',
          defaultKgPerBox: 15,
          defaultBottomPrice: 760),
    ];
    _mainCustomers = const [
      MainCustomerMaster(
          id: 'mc-1', name: 'Metro Fish Traders', phone: '9847011122'),
      MainCustomerMaster(
          id: 'mc-2', name: 'Calicut Sea Foods', phone: '9847033344'),
    ];
    _subCustomers = const [
      SubCustomerMaster(
          id: 'sc-1', mainCustomerId: 'mc-1', name: 'Metro Branch 1'),
      SubCustomerMaster(
          id: 'sc-2', mainCustomerId: 'mc-1', name: 'Metro Retailer A'),
    ];
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _unitsKey, jsonEncode(_units.map((e) => e.toJson()).toList()));
    await prefs.setString(_originsKey, jsonEncode(_origins));
    await prefs.setString(
        _suppliersKey, jsonEncode(_suppliers.map((e) => e.toJson()).toList()));
    await prefs.setString(
        _itemsKey, jsonEncode(_items.map((e) => e.toJson()).toList()));
    await prefs.setString(_mainCustKey,
        jsonEncode(_mainCustomers.map((e) => e.toJson()).toList()));
    await prefs.setString(_subCustKey,
        jsonEncode(_subCustomers.map((e) => e.toJson()).toList()));
  }

  Future<void> addOrigin(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || _origins.contains(trimmed)) return;
    _origins.add(trimmed);
    await _persist();
    notifyListeners();
  }

  Future<void> updateOrigin(String oldName, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    final idx = _origins.indexOf(oldName);
    if (idx == -1) return;
    _origins[idx] = trimmed;
    await _persist();
    notifyListeners();
  }

  Future<void> deleteOrigin(String name) async {
    _origins.remove(name);
    await _persist();
    notifyListeners();
  }

  Future<void> addSupplier({
    required String name,
    required String phone,
    required String originLocation,
    required bool isCommission,
    required double commissionPercent,
  }) async {
    _suppliers.add(SupplierMaster(
      id: _uuid.v4(),
      name: name.trim(),
      phone: phone.trim(),
      originLocation: originLocation.trim(),
      isCommission: isCommission,
      defaultCommissionPercent: isCommission ? commissionPercent : 0,
    ));
    await _persist();
    notifyListeners();
  }

  Future<void> updateSupplier({
    required String id,
    required String name,
    required String phone,
    required String originLocation,
    required bool isCommission,
    required double commissionPercent,
  }) async {
    final idx = _suppliers.indexWhere((s) => s.id == id);
    if (idx == -1 || name.trim().isEmpty) return;
    _suppliers[idx] = SupplierMaster(
      id: id,
      name: name.trim(),
      phone: phone.trim(),
      originLocation: originLocation.trim(),
      isCommission: isCommission,
      defaultCommissionPercent: isCommission ? commissionPercent : 0,
    );
    await _persist();
    notifyListeners();
  }

  Future<void> deleteSupplier(String id) async {
    _suppliers.removeWhere((s) => s.id == id);
    await _persist();
    notifyListeners();
  }

  Future<void> addUnit(String name, double kgEquivalent) async {
    _units.add(UnitMaster(
      id: _uuid.v4(),
      name: name.trim(),
      kgEquivalent: kgEquivalent,
    ));
    await _persist();
    notifyListeners();
  }

  Future<void> addFishItem(
      String name, double kgPerBox, double bottomPrice) async {
    _items.add(FishItemMaster(
      id: _uuid.v4(),
      name: name.trim(),
      defaultKgPerBox: kgPerBox,
      defaultBottomPrice: bottomPrice,
    ));
    await _persist();
    notifyListeners();
  }

  Future<void> updateFishItem(String id, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    final idx = _items.indexWhere((i) => i.id == id);
    if (idx == -1) return;
    final old = _items[idx];
    _items[idx] = FishItemMaster(
      id: old.id,
      name: trimmed,
      defaultKgPerBox: old.defaultKgPerBox,
      defaultBottomPrice: old.defaultBottomPrice,
    );
    await _persist();
    notifyListeners();
  }

  Future<void> deleteFishItem(String id) async {
    _items.removeWhere((i) => i.id == id);
    await _persist();
    notifyListeners();
  }

  Future<void> addMainCustomer(String name, String phone) async {
    _mainCustomers.add(MainCustomerMaster(
      id: _uuid.v4(),
      name: name.trim(),
      phone: phone.trim(),
    ));
    await _persist();
    notifyListeners();
  }

  Future<void> updateMainCustomer(String id, String name, String phone) async {
    final idx = _mainCustomers.indexWhere((c) => c.id == id);
    if (idx == -1 || name.trim().isEmpty) return;
    _mainCustomers[idx] = MainCustomerMaster(
      id: id,
      name: name.trim(),
      phone: phone.trim(),
    );
    await _persist();
    notifyListeners();
  }

  Future<void> deleteMainCustomer(String id) async {
    _mainCustomers.removeWhere((c) => c.id == id);
    await _persist();
    notifyListeners();
  }

  Future<void> addSubCustomer(
      String mainCustomerId, String name, String phone) async {
    _subCustomers.add(SubCustomerMaster(
      id: _uuid.v4(),
      mainCustomerId: mainCustomerId,
      name: name.trim(),
      phone: phone.trim(),
    ));
    await _persist();
    notifyListeners();
  }

  Future<void> updateSubCustomer(String id, String name, String phone) async {
    final idx = _subCustomers.indexWhere((s) => s.id == id);
    if (idx == -1 || name.trim().isEmpty) return;
    _subCustomers[idx] = SubCustomerMaster(
      id: id,
      mainCustomerId: _subCustomers[idx].mainCustomerId,
      name: name.trim(),
      phone: phone.trim(),
    );
    await _persist();
    notifyListeners();
  }

  Future<void> deleteSubCustomer(String id) async {
    _subCustomers.removeWhere((s) => s.id == id);
    await _persist();
    notifyListeners();
  }
}
