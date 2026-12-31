import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../domain/entities/role_user.dart';
import '../domain/entities/user_session.dart';
import 'auth/auth_service.dart';
import 'auth/current_access.dart';
import 'auth/user_directory_service.dart';
import 'cloud/cloud_backend.dart';
import 'cloud/cloud_service.dart';
import 'cloud/write_queue.dart';
import 'connectivity/connectivity_service.dart';
import 'market/billing_service.dart';
import 'market/crate_service.dart';
import 'market/market_operations_service.dart';
import 'market/masters_service.dart';

/// Creates the app's services and connects them to the signed-in company.
class AppServices {
  final CloudBackend backend;
  final queue = WriteQueue();
  final connectivity = ConnectivityService();
  late final directory = UserDirectoryService(backend, queue);
  late final market = MarketOperationsService(queue);
  late final masters = MastersService(queue);
  late final crates = CrateService(queue);
  late final billing = BillingService(queue);
  late final AuthService auth;

  AppServices(this.backend) {
    auth = AuthService(backend, _onSession);
    directory.addListener(_applyAccess);
  }

  List<CloudService> get _cloudServices =>
      [directory, market, masters, crates, billing];

  void _onSession(UserSession? session) {
    if (session == null) {
      for (final s in _cloudServices) {
        s.detach();
      }
      queue.detach();
      return;
    }
    final store = backend.openCompany(session.companyId);
    queue.attach(store, session.userId);
    directory.setCompany(session.companyId);
    for (final s in _cloudServices) {
      s.attach(store);
    }
  }

  void _applyAccess() {
    final access = CurrentAccess.resolve(auth, directory);
    final user = access.user;
    if (user == null) return;
    billing.setSeller(user.id, user.billCode);
    market.setCostAccess(access.can(AppPermission.viewAccounts) ||
        access.can(AppPermission.acceptVehicles));
  }

  Widget provide(Widget child) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: directory),
          ChangeNotifierProvider.value(value: market),
          ChangeNotifierProvider.value(value: masters),
          ChangeNotifierProvider.value(value: crates),
          ChangeNotifierProvider.value(value: billing),
          ChangeNotifierProvider.value(value: queue),
          ChangeNotifierProvider.value(value: connectivity),
        ],
        child: child,
      );
}
