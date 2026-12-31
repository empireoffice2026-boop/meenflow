import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/entities/user_session.dart';
import '../cloud/cloud_backend.dart';

enum AuthStatus {
  /// Checking for a saved sign-in, or for this person's company access.
  loading,
  signedOut,

  /// The login exists, but no company has given it access (or it was removed).
  noAccess,
  signedIn,
}

/// Follows the signed-in person and their company membership.
class AuthService extends ChangeNotifier {
  final CloudBackend _backend;

  /// Called when company data becomes available or must be let go.
  final void Function(UserSession? session) _onSession;

  StreamSubscription<CloudUser?>? _userSub;
  StreamSubscription<Map<String, dynamic>?>? _memberSub;
  AuthStatus _status = AuthStatus.loading;
  UserSession? _session;
  String _email = '';

  AuthService(this._backend, this._onSession) {
    _userSub = _backend.userChanges.listen(_onUser);
  }

  AuthStatus get status => _status;
  UserSession? get session => _session;

  /// Email of the current login, even when it has no company access.
  String get email => _email;

  void _onUser(CloudUser? user) {
    _memberSub?.cancel();
    _memberSub = null;
    _email = user?.email ?? '';
    _set(user == null ? AuthStatus.signedOut : AuthStatus.loading, null);
    if (user == null) return;
    _memberSub = _backend.watchMember(user.uid).listen((member) {
      if (member == null || member['active'] != true) {
        _set(AuthStatus.noAccess, null);
        return;
      }
      final companyId = member['companyId'] as String;
      if (_session?.companyId == companyId) return;
      _set(
          AuthStatus.signedIn,
          UserSession(
              userId: user.uid, email: user.email, companyId: companyId));
    }, onError: (Object e) {
      debugPrint('Cannot read company access: $e');
      _set(AuthStatus.noAccess, null);
    });
  }

  void _set(AuthStatus status, UserSession? session) {
    if (!identical(session, _session)) {
      _session = session;
      _onSession(session);
    }
    _status = status;
    notifyListeners();
  }

  Future<void> signIn(String email, String password) =>
      _backend.signIn(email.trim(), password);

  Future<void> signOut() => _backend.signOut();

  Future<void> sendPasswordReset(String email) =>
      _backend.sendPasswordReset(email.trim());

  @override
  void dispose() {
    _userSub?.cancel();
    _memberSub?.cancel();
    super.dispose();
  }
}
