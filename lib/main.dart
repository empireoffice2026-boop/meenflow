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
import 'presentation/screens/collection_screen.dart';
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
import 'presentation/widgets/ui_kit.dart';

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

typedef _Tab = ({
  AppTab tab,
  Widget screen,
  String label,
  IconData icon,
  IconData selectedIcon
});

class _MeenFlowShellState extends State<MeenFlowShell> {
  /// More than this does not fit next to each other on a phone.
  static const _barSize = 5;
  AppTab _selected = AppTab.home;

  /// Opened screens stay alive, so a half-typed form is still there after a
  /// look at another tab.
  final Set<AppTab> _opened = {};

  void _select(AppTab tab) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _selected = tab);
  }

  Future<void> _signOut() async {
    final auth = context.read<AuthService>();
    final queue = context.read<WriteQueue>();
    final unsent = queue.pendingCount + queue.refused.length;
    if (unsent > 0) {
      final sure = await confirm(context,
          title: 'Sign out?',
          text: '${counted(unsent, 'change')} not sent yet. They stay on this '
              'device and are sent only after you sign in here again.',
          yes: 'Sign Out',
          no: 'Stay');
      if (!sure) return;
    }
    await auth.signOut();
  }

  List<_Tab> _buildTabs(CurrentAccess access) {
    final can = access.can;
    final canReceive = can(AppPermission.acceptVehicles);
    return [
      (
        tab: AppTab.home,
        screen: DashboardScreen(onSelectTab: _select),
        label: 'Home',
        icon: Icons.dashboard_outlined,
        selectedIcon: Icons.dashboard,
      ),
      if (can(AppPermission.createLR) || access.handlesStock)
        (
          tab: AppTab.lr,
          screen: const LRScreen(),
          label: 'LR',
          icon: Icons.receipt_long_outlined,
          selectedIcon: Icons.receipt_long,
        ),
      if (access.handlesStock)
        (
          tab: AppTab.intake,
          screen: const IntakeScreen(),
          label: canReceive ? 'Intake' : 'Allocate',
          icon: Icons.local_shipping_outlined,
          selectedIcon: Icons.local_shipping,
        ),
      if (can(AppPermission.createSales))
        (
          tab: AppTab.billing,
          screen: const SalesScreen(),
          label: 'Billing',
          icon: Icons.point_of_sale_outlined,
          selectedIcon: Icons.point_of_sale,
        ),
      if (access.seesAllMoney)
        (
          tab: AppTab.masters,
          screen: const MastersScreen(),
          label: 'Masters',
          icon: Icons.category_outlined,
          selectedIcon: Icons.category,
        ),
      if (can(AppPermission.manageCrates))
        (
          tab: AppTab.crates,
          screen: const CratesScreen(),
          label: 'Crates',
          icon: Icons.inventory_2_outlined,
          selectedIcon: Icons.inventory_2,
        ),
      if (access.seesAllMoney)
        (
          tab: AppTab.ledger,
          screen: const LedgerScreen(),
          label: 'Ledger',
          icon: Icons.account_balance_wallet_outlined,
          selectedIcon: Icons.account_balance_wallet,
        )
      else if (can(AppPermission.collectPayments))
        (
          tab: AppTab.ledger,
          screen: const CollectionScreen(),
          label: 'Collect',
          icon: Icons.payments_outlined,
          selectedIcon: Icons.payments,
        ),
      if (can(AppPermission.manageUsers))
        (
          tab: AppTab.roles,
          screen: const UsersRolesScreen(),
          label: 'Roles',
          icon: Icons.admin_panel_settings_outlined,
          selectedIcon: Icons.admin_panel_settings,
        ),
      (
        tab: AppTab.flow,
        screen: ProcedureChartScreen(onSelectTab: _select),
        label: 'Flow',
        icon: Icons.account_tree_outlined,
        selectedIcon: Icons.account_tree,
      ),
    ];
  }

  Future<void> _showMore(List<_Tab> rest) async {
    final tab = await showModalBottomSheet<AppTab>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final t in rest)
                ListTile(
                  leading: Icon(t.icon, color: AppTheme.deepTeal),
                  title: Text(t.label),
                  selected: t.tab == _selected,
                  onTap: () => Navigator.pop(ctx, t.tab),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (tab != null && mounted) _select(tab);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 760;
    final dir = context.watch<UserDirectoryService>();
    final access = context.watchAccess();
    // Until the role is known it would look like a role without any work.
    final ready = access.role != null || dir.isReady;
    final tabs = _buildTabs(access);
    final found = tabs.indexWhere((t) => t.tab == _selected);
    final index = found == -1 ? 0 : found;
    _opened.add(tabs[index].tab);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 80,
        title: Row(
          children: [
            Image.asset(
              'assets/images/meenflow_logo.png',
              height: 68,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
              semanticLabel: 'MeenFlow',
            ),
            const SizedBox(width: 14),
            const SizedBox(
                height: 36, child: VerticalDivider(width: 1, thickness: 1)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dir.companyName.isEmpty ? 'MeenFlow' : dir.companyName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.deepTeal,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (access.user != null)
                    Text(
                      [access.user!.name, access.role?.name ?? '']
                          .where((s) => s.isNotEmpty)
                          .join(' • '),
                      style: const TextStyle(
                          fontSize: 12, color: AppTheme.textMuted),
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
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
          const SizedBox(width: 8),
        ],
      ),
      body: !ready
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                const SyncStatusBanner(),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isWide) ...[
                        _rail(tabs, index, extended: width >= 1200),
                        const VerticalDivider(width: 1, thickness: 1),
                      ],
                      Expanded(
                        child: IndexedStack(
                          index: index,
                          sizing: StackFit.expand,
                          children: [
                            for (final t in tabs)
                              KeyedSubtree(
                                key: ValueKey(t.tab),
                                child: _opened.contains(t.tab)
                                    ? t.screen
                                    : const SizedBox.shrink(),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
      bottomNavigationBar: isWide || !ready ? null : _bar(tabs, index),
    );
  }

  /// Scrolls on a short window instead of cutting off the last tabs.
  Widget _rail(List<_Tab> tabs, int index, {required bool extended}) =>
      LayoutBuilder(
        builder: (context, size) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: size.maxHeight),
            child: IntrinsicHeight(
              child: NavigationRail(
                selectedIndex: index,
                onDestinationSelected: (i) => _select(tabs[i].tab),
                extended: extended,
                minExtendedWidth: 184,
                labelType: extended
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.all,
                destinations: [
                  for (final t in tabs)
                    NavigationRailDestination(
                      icon: Icon(t.icon),
                      selectedIcon: Icon(t.selectedIcon),
                      label: Text(t.label),
                    ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _bar(List<_Tab> tabs, int index) {
    final fits = tabs.length <= _barSize;
    final shown = fits ? tabs : tabs.take(_barSize - 1).toList();
    final rest = tabs.skip(shown.length).toList();
    return DecoratedBox(
      decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppTheme.line))),
      child: NavigationBar(
        labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
        selectedIndex: index < shown.length ? index : shown.length,
        onDestinationSelected: (i) =>
            i < shown.length ? _select(shown[i].tab) : _showMore(rest),
        destinations: [
          for (final t in shown)
            NavigationDestination(
              icon: Icon(t.icon),
              selectedIcon: Icon(t.selectedIcon),
              label: t.label,
            ),
          if (!fits)
            NavigationDestination(
              icon: const Icon(Icons.menu),
              // Shows where the person is when that tab is inside More.
              label: index < shown.length ? 'More' : tabs[index].label,
              tooltip: 'More',
            ),
        ],
      ),
    );
  }
}
