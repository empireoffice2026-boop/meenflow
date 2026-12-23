import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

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
  static const _mainCustKey = 'meenflow_master_main_cust_v1';
  static const _subCustKey = 'meenflow_master_sub_cust_v1';
  final Uuid _uuid = const Uuid();

  List<FishItemMaster> _items = [];
  List<MainCustomerMaster> _mainCustomers = [];
  List<SubCustomerMaster> _subCustomers = [];

  List<FishItemMaster> get items => List.unmodifiable(_items);
  List<MainCustomerMaster> get mainCustomers =>
      List.unmodifiable(_mainCustomers);
  List<SubCustomerMaster> get subCustomers => List.unmodifiable(_subCustomers);

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final iRaw = prefs.getString(_itemsKey);
    final mRaw = prefs.getString(_mainCustKey);
    final sRaw = prefs.getString(_subCustKey);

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
        _itemsKey, jsonEncode(_items.map((e) => e.toJson()).toList()));
    await prefs.setString(_mainCustKey,
        jsonEncode(_mainCustomers.map((e) => e.toJson()).toList()));
    await prefs.setString(_subCustKey,
        jsonEncode(_subCustomers.map((e) => e.toJson()).toList()));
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

  Future<void> addMainCustomer(String name, String phone) async {
    _mainCustomers.add(MainCustomerMaster(
      id: _uuid.v4(),
      name: name.trim(),
      phone: phone.trim(),
    ));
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
}
