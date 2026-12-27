import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/user_session.dart';

/// Cloud-agnostic authentication service with offline session persistence.
class AuthService extends ChangeNotifier {
  static const _sessionKey = 'meenflow_session_v1';
  static const _companyKey = 'meenflow_company_name_v1';
  static const defaultCompanyName = 'NKK Fish Comission Agents';

  UserSession? _session;
  UserSession? get session => _session;
  bool get isAuthenticated => _session != null;

  String _companyName = defaultCompanyName;

  /// Last company name saved on this device; pre-fills the login screen.
  String get companyName => _companyName;

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    _companyName = prefs.getString(_companyKey) ?? defaultCompanyName;
    final raw = prefs.getString(_sessionKey);
    if (raw != null) {
      _session = UserSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      notifyListeners();
    }
  }

  Future<void> signIn({
    required String userId,
    required String businessName,
    required String email,
    required String password,
    required String role,
    required String roleId,
  }) async {
    if (email.trim().isEmpty || password.trim().length < 4) {
      throw ArgumentError('Enter a valid email and password (min 4 chars).');
    }

    final tenantSlug = businessName
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-');

    _session = UserSession(
      userId: userId,
      tenantId: tenantSlug.isEmpty ? 'demo-harbor-01' : tenantSlug,
      businessName: businessName.trim().isEmpty
          ? 'Demo Harbor Wholesale'
          : businessName.trim(),
      email: email.trim(),
      role: role,
      roleId: roleId,
    );

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, jsonEncode(_session!.toJson()));
    notifyListeners();
  }

  Future<void> updateBusinessName(String name) async {
    if (_session == null || name.trim().isEmpty) return;
    _session = UserSession(
      userId: _session!.userId,
      tenantId: _session!.tenantId,
      businessName: name.trim(),
      email: _session!.email,
      role: _session!.role,
      roleId: _session!.roleId,
    );
    _companyName = name.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_companyKey, _companyName);
    await prefs.setString(_sessionKey, jsonEncode(_session!.toJson()));
    notifyListeners();
  }

  Future<void> signOut() async {
    _session = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
    notifyListeners();
  }
}
