import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/app_services.dart';
import 'core/auth/auth_service.dart';
import 'core/auth/current_access.dart';
import 'core/auth/user_directory_service.dart';
import 'core/cloud/write_queue.dart';
import 'core/theme/app_theme.dart';
import 'data/firebase/firebase_backend.dart';
import 'domain/entities/role_user.dart';
import 'presentation/app_tab.dart';
import 'presentation/screens/crates_screen.dart';
import 'presentation/screens/dashboard_screen.dart';
import 'presentation/screens/intake_screen.dart';
import 'presentation/screens/ledger_screen.dart';
import 'presentation/screens/login_screen.dart';
import 'presentation/screens/lr_screen.dart';
import 'presentation/screens/masters_screen.dart';
import 'presentation/screens/no_access_screen.dart';
import 'presentation/screens/procedure_chart_screen.dart';
import 'presentation/screens/sales_screen.dart';
import 'presentation/screens/users_roles_screen.dart';
import 'presentation/widgets/sync_status_banner.dart';

/// Set only for local testing: --dart-define=USE_EMULATORS=true
const _useEmulators = bool.fromEnvironment('USE_EMULATORS');

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final backend = await FirebaseBackend.start(useEmulators: _useEmulators);
  runApp(AppServices(backend).provide(const MeenFlowApp()));
}

class MeenFlowApp extends StatelessWidget {
  const MeenFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    return MaterialApp(
      title: 'MeenFlow • Fish Wholesale Operations',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: switch (auth.status) {
        AuthStatus.signedOut => const LoginScreen(),
        AuthStatus.loading || AuthStatus.noAccess => const NoAccessScreen(),
        // A new person starts with fresh screens.
        AuthStatus.signedIn =>
          MeenFlowShell(key: ValueKey(auth.session?.userId)),
      },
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

  Future<void> _signOut() async {
    final auth = context.read<AuthService>();
    final queue = context.read<WriteQueue>();
    final unsent = queue.pendingCount + queue.refused.length;
    if (unsent > 0) {
      final sure = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Sign out?'),
          content: Text('$unsent changes are not sent yet. They stay on this '
              'device and are sent only after you sign in here again.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Stay')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Sign Out')),
          ],
        ),
      );
      if (sure != true) return;
    }
    await auth.signOut();
  }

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
    final companyName = context.watch<UserDirectoryService>().companyName;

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
                companyName.isEmpty ? 'MeenFlow' : companyName,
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
            onPressed: _signOut,
          ),
        ],
      ),
      body: Column(
        children: [
          const SyncStatusBanner(),
          Expanded(
            child: Row(
              // Short screens start at the top instead of floating mid-page.
              crossAxisAlignment: CrossAxisAlignment.stretch,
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
