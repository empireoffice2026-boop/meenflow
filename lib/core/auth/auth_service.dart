import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../domain/entities/user_session.dart';

/// Cloud-agnostic authentication service with offline session persistence.
class AuthService extends ChangeNotifier {
  static const _sessionKey = 'meenflow_session_v1';
  final Uuid _uuid = const Uuid();

  UserSession? _session;
  UserSession? get session => _session;
  bool get isAuthenticated => _session != null;

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_sessionKey);
    if (raw != null) {
      _session = UserSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      notifyListeners();
    }
  }

  Future<void> signIn({
    required String businessName,
    required String email,
    required String password,
    String role = 'Owner',
    String roleId = 'role-owner',
  }) async {
    if (email.trim().isEmpty || password.trim().length < 4) {
      throw ArgumentError('Enter a valid email and password (min 4 chars).');
    }

    final tenantSlug = businessName
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-');

    _session = UserSession(
      userId: _uuid.v4(),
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
    final prefs = await SharedPreferences.getInstance();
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
