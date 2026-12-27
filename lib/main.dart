import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/auth/auth_service.dart';
import 'core/auth/current_access.dart';
import 'core/auth/user_directory_service.dart';
import 'core/connectivity/connectivity_service.dart';
import 'core/market/crate_service.dart';
import 'core/market/market_operations_service.dart';
import 'core/market/masters_service.dart';
import 'core/sync/sync_outbox.dart';
import 'core/theme/app_theme.dart';
import 'data/local/local_wholesale_repository.dart';
import 'domain/entities/role_user.dart';
import 'presentation/app_tab.dart';
import 'presentation/screens/crates_screen.dart';
import 'presentation/screens/dashboard_screen.dart';
import 'presentation/screens/intake_screen.dart';
import 'presentation/screens/ledger_screen.dart';
import 'presentation/screens/login_screen.dart';
import 'presentation/screens/lr_screen.dart';
import 'presentation/screens/masters_screen.dart';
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
  // Drop saved sessions that do not belong to a known, active user.
  final savedSession = auth.session;
  if (savedSession != null &&
      !(userDirectory.userByEmail(savedSession.email)?.isActive ?? false)) {
    await auth.signOut();
  }

  final marketOps = MarketOperationsService();
  await marketOps.initialize();

  final masters = MastersService();
  await masters.initialize();

  final crateSvc = CrateService();
  await crateSvc.initialize();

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
        ChangeNotifierProvider.value(value: masters),
        ChangeNotifierProvider.value(value: crateSvc),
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
  AppTab _selected = AppTab.home;

  void _select(AppTab tab) => setState(() => _selected = tab);

  List<({AppTab tab, Widget screen, NavigationDestination dest})> _buildTabs(
      BuildContext context) {
    final can = context.watchAccess().can;

    final tabs = <({AppTab tab, Widget screen, NavigationDestination dest})>[
      (
        tab: AppTab.home,
        screen: DashboardScreen(onSelectTab: _select),
        dest: const NavigationDestination(
          icon: Icon(Icons.dashboard_outlined),
          selectedIcon: Icon(Icons.dashboard),
          label: 'Home',
        ),
      ),
    ];

    if (can(AppPermission.acceptVehicles) ||
        can(AppPermission.allocateBoxes) ||
        can(AppPermission.setBottomPrice)) {
      tabs.add((
        tab: AppTab.lr,
        screen: const LRScreen(),
        dest: const NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          selectedIcon: Icon(Icons.receipt_long),
          label: 'LR',
        ),
      ));
      tabs.add((
        tab: AppTab.intake,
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
        tab: AppTab.billing,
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
        tab: AppTab.masters,
        screen: const MastersScreen(),
        dest: const NavigationDestination(
          icon: Icon(Icons.category_outlined),
          selectedIcon: Icon(Icons.category),
          label: 'Masters',
        ),
      ));
      tabs.add((
        tab: AppTab.crates,
        screen: const CratesScreen(),
        dest: const NavigationDestination(
          icon: Icon(Icons.inventory_outlined),
          selectedIcon: Icon(Icons.inventory),
          label: 'Crates',
        ),
      ));
      tabs.add((
        tab: AppTab.ledger,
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
        tab: AppTab.roles,
        screen: const UsersRolesScreen(),
        dest: const NavigationDestination(
          icon: Icon(Icons.admin_panel_settings_outlined),
          selectedIcon: Icon(Icons.admin_panel_settings),
          label: 'Roles',
        ),
      ));
    }

    tabs.add((
      tab: AppTab.flow,
      screen: ProcedureChartScreen(
        availableTabs: {...tabs.map((t) => t.tab), AppTab.flow},
        onSelectTab: _select,
      ),
      dest: const NavigationDestination(
        icon: Icon(Icons.account_tree_outlined),
        selectedIcon: Icon(Icons.account_tree),
        label: 'Flow',
      ),
    ));

    return tabs;
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 760;
    final tabs = _buildTabs(context);
    final found = tabs.indexWhere((t) => t.tab == _selected);
    final safeIndex = found == -1 ? 0 : found;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 80,
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.deepTeal,
        elevation: 1,
        surfaceTintColor: Colors.white,
        title: Row(
          children: [
            Image.asset(
              'assets/images/meenflow_logo.jpg',
              height: 68,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 14),
            Container(
              height: 32,
              width: 1.5,
              color: Colors.grey.shade300,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                context.watch<AuthService>().session?.businessName ??
                    'MeenFlow',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.deepTeal,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sign Out',
            icon: const Icon(Icons.logout, color: AppTheme.deepTeal),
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
                    onDestinationSelected: (i) => _select(tabs[i].tab),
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
              labelBehavior:
                  NavigationDestinationLabelBehavior.onlyShowSelected,
              selectedIndex: safeIndex,
              onDestinationSelected: (i) => _select(tabs[i].tab),
              destinations: tabs.map((t) => t.dest).toList(),
            ),
    );
  }
}
