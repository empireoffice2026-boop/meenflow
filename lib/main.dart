import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/auth/auth_service.dart';
import 'core/auth/user_directory_service.dart';
import 'core/connectivity/connectivity_service.dart';
import 'core/market/market_operations_service.dart';
import 'core/sync/sync_outbox.dart';
import 'core/theme/app_theme.dart';
import 'data/local/local_wholesale_repository.dart';
import 'domain/entities/role_user.dart';
import 'presentation/screens/dashboard_screen.dart';
import 'presentation/screens/intake_screen.dart';
import 'presentation/screens/ledger_screen.dart';
import 'presentation/screens/login_screen.dart';
import 'presentation/screens/procedure_chart_screen.dart';
import 'presentation/screens/sales_screen.dart';
import 'presentation/screens/users_roles_screen.dart';
import 'presentation/widgets/sync_status_banner.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final auth = AuthService();
  await auth.initialize();

  final userDirectory = UserDirectoryService();
  await userDirectory.initialize();

  final marketOps = MarketOperationsService();
  await marketOps.initialize();

  final connectivity = ConnectivityService();
  final syncStatus = SyncStatusNotifier();
  final repository = LocalWholesaleRepository(
    connectivity: connectivity,
    cloudAdapter: SimulatedCloudSyncAdapter(),
    syncStatus: syncStatus,
  );
  await repository.initialize();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: userDirectory),
        ChangeNotifierProvider.value(value: marketOps),
        ChangeNotifierProvider.value(value: connectivity),
        ChangeNotifierProvider.value(value: syncStatus),
        ChangeNotifierProvider.value(value: repository),
      ],
      child: const MeenFlowApp(),
    ),
  );
}

class MeenFlowApp extends StatelessWidget {
  const MeenFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    final isAuthenticated = context.watch<AuthService>().isAuthenticated;
    return MaterialApp(
      title: 'MeenFlow • Fish Wholesale Operations',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: isAuthenticated ? const MeenFlowShell() : const LoginScreen(),
    );
  }
}

class MeenFlowShell extends StatefulWidget {
  const MeenFlowShell({super.key});

  @override
  State<MeenFlowShell> createState() => _MeenFlowShellState();
}

class _MeenFlowShellState extends State<MeenFlowShell> {
  int _selectedIndex = 0;

  List<({Widget screen, NavigationDestination dest})> _buildTabs(
      BuildContext context) {
    final session = context.watch<AuthService>().session;
    final dir = context.watch<UserDirectoryService>();
    final role = session != null ? dir.roleById(session.roleId) : null;
    bool can(AppPermission p) => role?.has(p) ?? true;

    final tabs = <({Widget screen, NavigationDestination dest})>[
      (
        screen: const DashboardScreen(),
        dest: const NavigationDestination(
          icon: Icon(Icons.dashboard_outlined),
          selectedIcon: Icon(Icons.dashboard),
          label: 'Dashboard',
        ),
      ),
    ];

    if (can(AppPermission.acceptVehicles) ||
        can(AppPermission.allocateBoxes) ||
        can(AppPermission.setBottomPrice)) {
      tabs.add((
        screen: const IntakeScreen(),
        dest: const NavigationDestination(
          icon: Icon(Icons.anchor_outlined),
          selectedIcon: Icon(Icons.anchor),
          label: 'Intake',
        ),
      ));
    }

    if (can(AppPermission.createSales)) {
      tabs.add((
        screen: const SalesScreen(),
        dest: const NavigationDestination(
          icon: Icon(Icons.point_of_sale_outlined),
          selectedIcon: Icon(Icons.point_of_sale),
          label: 'Billing',
        ),
      ));
    }

    if (can(AppPermission.manageCustomers) || can(AppPermission.viewAccounts)) {
      tabs.add((
        screen: const LedgerScreen(),
        dest: const NavigationDestination(
          icon: Icon(Icons.account_balance_wallet_outlined),
          selectedIcon: Icon(Icons.account_balance_wallet),
          label: 'Ledger',
        ),
      ));
    }

    if (can(AppPermission.manageUsers)) {
      tabs.add((
        screen: const UsersRolesScreen(),
        dest: const NavigationDestination(
          icon: Icon(Icons.admin_panel_settings_outlined),
          selectedIcon: Icon(Icons.admin_panel_settings),
          label: 'Roles',
        ),
      ));
    }

    tabs.add((
      screen: ProcedureChartScreen(
        onSelectTab: (index) => setState(() => _selectedIndex = index),
      ),
      dest: const NavigationDestination(
        icon: Icon(Icons.account_tree_outlined),
        selectedIcon: Icon(Icons.account_tree),
        label: 'Procedure',
      ),
    ));

    return tabs;
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 760;
    final tabs = _buildTabs(context);
    final safeIndex = _selectedIndex.clamp(0, tabs.length - 1);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.15),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: SizedBox(
                  height: 30,
                  width: 30,
                  child: FittedBox(
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    child: Image.asset(
                      'assets/images/meenflow_logo.jpg',
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'MeenFlow',
              style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.4),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sign Out',
            icon: const Icon(Icons.logout),
            onPressed: () => context.read<AuthService>().signOut(),
          ),
        ],
      ),
      body: Column(
        children: [
          const SyncStatusBanner(),
          Expanded(
            child: Row(
              children: [
                if (isWide)
                  NavigationRail(
                    selectedIndex: safeIndex,
                    onDestinationSelected: (i) =>
                        setState(() => _selectedIndex = i),
                    labelType: NavigationRailLabelType.all,
                    destinations: tabs
                        .map((t) => NavigationRailDestination(
                              icon: t.dest.icon,
                              selectedIcon: t.dest.selectedIcon,
                              label: Text(t.dest.label),
                            ))
                        .toList(),
                  ),
                Expanded(child: tabs[safeIndex].screen),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: safeIndex,
              onDestinationSelected: (i) => setState(() => _selectedIndex = i),
              destinations: tabs.map((t) => t.dest).toList(),
            ),
    );
  }
}
