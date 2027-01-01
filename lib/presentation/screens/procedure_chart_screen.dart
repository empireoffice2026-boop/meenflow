import 'package:flutter/material.dart';

import '../../core/auth/current_access.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/role_user.dart';
import '../app_tab.dart';
import '../widgets/ui_kit.dart';

typedef _Step = ({
  String title,
  String note,
  IconData icon,
  AppTab tab,
  bool mine
});

/// The whole day from LR to accounts. The same steps on every screen size:
/// rows with arrows on a computer, one below the other on a phone.
class ProcedureChartScreen extends StatelessWidget {
  final ValueChanged<AppTab> onSelectTab;
  const ProcedureChartScreen({super.key, required this.onSelectTab});

  @override
  Widget build(BuildContext context) {
    final access = context.watchAccess();
    final can = access.can;
    final stages = <(String, List<_Step>)>[
      (
        'Set up',
        [
          (
            title: 'Roles & Users',
            note: 'Staff logins and what each may do',
            icon: Icons.admin_panel_settings_outlined,
            tab: AppTab.roles,
            mine: can(AppPermission.manageUsers),
          ),
          (
            title: 'Masters',
            note: 'Fish, suppliers, locations and customers',
            icon: Icons.category_outlined,
            tab: AppTab.masters,
            mine: access.seesAllMoney,
          ),
        ]
      ),
      (
        'Stock in',
        [
          (
            title: 'LR Entry',
            note: 'Type the LR from WhatsApp',
            icon: Icons.receipt_long_outlined,
            tab: AppTab.lr,
            mine: can(AppPermission.createLR),
          ),
          (
            title: 'Vehicle Intake',
            note: 'Count the vehicle against its LR',
            icon: Icons.local_shipping_outlined,
            tab: AppTab.intake,
            mine: can(AppPermission.acceptVehicles),
          ),
          (
            title: 'Allocation & Price',
            note: 'Share lots and fix the lowest ₹/kg',
            icon: Icons.assignment_ind_outlined,
            tab: AppTab.intake,
            mine: can(AppPermission.allocateBoxes) ||
                can(AppPermission.setBottomPrice),
          ),
        ]
      ),
      (
        'Selling',
        [
          (
            title: 'Give Crates',
            note: 'Numbered crates to salespeople',
            icon: Icons.outbox_outlined,
            tab: AppTab.crates,
            mine: can(AppPermission.manageCrates),
          ),
          (
            title: 'Billing',
            note: 'Cash, UPI or credit bills',
            icon: Icons.point_of_sale_outlined,
            tab: AppTab.billing,
            mine: can(AppPermission.createSales),
          ),
          (
            title: 'Return Unsold',
            note: 'Boxes left go back to the company',
            icon: Icons.keyboard_return,
            tab: AppTab.home,
            mine: can(AppPermission.createSales) ||
                can(AppPermission.allocateBoxes),
          ),
        ]
      ),
      (
        'Closing',
        [
          (
            title: 'Collect Boxes',
            note: 'Get the empty boxes back',
            icon: Icons.move_to_inbox_outlined,
            tab: AppTab.crates,
            mine: can(AppPermission.manageCrates),
          ),
          (
            title: 'Collect Payments',
            note: 'Dues by location, with reminders',
            icon: Icons.payments_outlined,
            tab: AppTab.ledger,
            mine: access.seesAllMoney || can(AppPermission.collectPayments),
          ),
          (
            title: 'Accounts & Profit',
            note: 'Sales, commission and margin',
            icon: Icons.analytics_outlined,
            tab: AppTab.home,
            mine: can(AppPermission.viewAccounts),
          ),
        ]
      ),
    ];

    var number = 0;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: LayoutBuilder(builder: (context, size) {
            final wide = size.maxWidth >= 760;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTitle('Market Workflow'),
                const Text('Open a step to work on it.',
                    style: TextStyle(color: AppTheme.textMuted)),
                const SizedBox(height: 12),
                for (final (i, (name, steps)) in stages.indexed) ...[
                  if (i > 0) const _Arrow(Icons.arrow_downward),
                  Text(name,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.deepTeal)),
                  const SizedBox(height: 8),
                  if (wide)
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (j, s) in steps.indexed) ...[
                            if (j > 0) const _Arrow(Icons.arrow_forward),
                            Expanded(child: _card(s, ++number)),
                          ],
                        ],
                      ),
                    )
                  else
                    ...spaced([for (final s in steps) _card(s, ++number)], 8),
                ],
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _card(_Step s, int number) => Card(
        color: s.mine ? null : AppTheme.seafoamBg,
        child: ListTile(
          enabled: s.mine,
          onTap: s.mine ? () => onSelectTab(s.tab) : null,
          leading: CircleAvatar(
            radius: 16,
            backgroundColor: s.mine ? AppTheme.deepTeal : AppTheme.line,
            foregroundColor: s.mine ? Colors.white : AppTheme.textMuted,
            child: Text('$number', style: const TextStyle(fontSize: 13)),
          ),
          title: Text(s.title,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(s.mine ? s.note : 'Not part of your role'),
          trailing: Icon(s.icon, color: s.mine ? AppTheme.deepTeal : null),
        ),
      );
}

class _Arrow extends StatelessWidget {
  final IconData icon;
  const _Arrow(this.icon);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(8),
        child: Icon(icon, size: 18, color: AppTheme.textMuted),
      );
}
