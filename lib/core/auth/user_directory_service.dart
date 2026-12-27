import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../domain/entities/role_user.dart';

class UserDirectoryService extends ChangeNotifier {
  static const _rolesKey = 'meenflow_roles_v1';
  static const _usersKey = 'meenflow_users_v1';
  final Uuid _uuid = const Uuid();

  List<AppRole> _roles = [];
  List<AppUser> _users = [];

  List<AppRole> get roles => List.unmodifiable(_roles);
  List<AppUser> get users => List.unmodifiable(_users);

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final rolesRaw = prefs.getString(_rolesKey);
    final usersRaw = prefs.getString(_usersKey);

    if (rolesRaw != null) {
      _roles = (jsonDecode(rolesRaw) as List)
          .map((e) => AppRole.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    if (usersRaw != null) {
      _users = (jsonDecode(usersRaw) as List)
          .map((e) => AppUser.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    if (_roles.isEmpty) {
      _seedDefaults();
      await _persist();
    }
    notifyListeners();
  }

  void _seedDefaults() {
    _roles = [
      AppRole(
        id: 'role-owner',
        name: 'Owner / Admin',
        permissions: AppPermission.values.toSet(),
      ),
      const AppRole(
        id: 'role-manager',
        name: 'Market Manager',
        permissions: {
          AppPermission.acceptVehicles,
          AppPermission.allocateBoxes,
          AppPermission.setBottomPrice,
          AppPermission.manageCustomers,
          AppPermission.viewAccounts,
        },
      ),
      const AppRole(
        id: 'role-receiver',
        name: 'Dock Receiver',
        permissions: {
          AppPermission.acceptVehicles,
          AppPermission.allocateBoxes,
        },
      ),
      const AppRole(
        id: 'role-sales',
        name: 'Salesperson',
        permissions: {
          AppPermission.createSales,
          AppPermission.manageCustomers,
        },
      ),
    ];

    _users = [
      const AppUser(
        id: 'user-owner',
        name: 'Market Owner',
        email: 'owner@meenflow.app',
        password: 'demo1234',
        roleId: 'role-owner',
      ),
      const AppUser(
        id: 'user-sales-1',
        name: 'Rashid (Sales)',
        email: 'rashid@meenflow.app',
        password: 'demo1234',
        roleId: 'role-sales',
      ),
      const AppUser(
        id: 'user-sales-2',
        name: 'Nizar (Sales)',
        email: 'nizar@meenflow.app',
        password: 'demo1234',
        roleId: 'role-sales',
      ),
    ];
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _rolesKey, jsonEncode(_roles.map((e) => e.toJson()).toList()));
    await prefs.setString(
        _usersKey, jsonEncode(_users.map((e) => e.toJson()).toList()));
  }

  AppUser? userByEmail(String email) {
    final key = email.trim().toLowerCase();
    return _users.where((u) => u.email.toLowerCase() == key).firstOrNull;
  }

  /// Returns the active user matching these credentials, or null.
  AppUser? authenticate(String email, String password) {
    final user = userByEmail(email);
    if (user == null || !user.isActive) return null;
    return user.password == password.trim() ? user : null;
  }

  AppRole? roleById(String roleId) {
    for (final r in _roles) {
      if (r.id == roleId) return r;
    }
    return null;
  }

  List<AppUser> get salespeople {
    return _users.where((u) {
      final role = roleById(u.roleId);
      return u.isActive && (role?.has(AppPermission.createSales) ?? false);
    }).toList();
  }

  Future<void> addRole(String name, Set<AppPermission> permissions) async {
    _roles.add(AppRole(
      id: _uuid.v4(),
      name: name.trim(),
      permissions: permissions,
    ));
    await _persist();
    notifyListeners();
  }

  Future<void> addUser({
    required String name,
    required String email,
    required String password,
    required String roleId,
  }) async {
    if (userByEmail(email) != null) {
      throw StateError('A user with this email already exists.');
    }
    _users.add(AppUser(
      id: _uuid.v4(),
      name: name.trim(),
      email: email.trim(),
      password: password.trim(),
      roleId: roleId,
    ));
    await _persist();
    notifyListeners();
  }
}
