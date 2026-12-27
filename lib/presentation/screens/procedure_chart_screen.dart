import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../app_tab.dart';

class ProcedureChartScreen extends StatelessWidget {
  final Set<AppTab> availableTabs;
  final ValueChanged<AppTab> onSelectTab;

  const ProcedureChartScreen({
    super.key,
    required this.availableTabs,
    required this.onSelectTab,
  });

  void _open(BuildContext context, AppTab tab) {
    if (availableTabs.contains(tab)) {
      onSelectTab(tab);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Your role does not include this step.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'MeenFlow Market Workflow',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: AppTheme.textDark,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Click any stage in the diagram to open that operation.',
              style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
            ),
            const SizedBox(height: 20),
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 850) {
                  final mobileSteps = [
                    (
                      num: '1',
                      title: 'Roles & Users',
                      subtitle: 'Set permissions & create staff logins',
                      icon: Icons.admin_panel_settings,
                      color: Colors.indigo,
                      tab: AppTab.roles,
                    ),
                    (
                      num: '2',
                      title: 'LR Entry (WhatsApp)',
                      subtitle:
                          'Enter Supplier, Vehicle & Item details from LR',
                      icon: Icons.receipt_long,
                      color: AppTheme.deepTeal,
                      tab: AppTab.lr,
                    ),
                    (
                      num: '3',
                      title: 'Vehicle Match & Bottom Price',
                      subtitle: 'Match arrival to LR & set floor ₹/kg',
                      icon: Icons.price_check,
                      color: Colors.teal.shade700,
                      tab: AppTab.intake,
                    ),
                    (
                      num: '4',
                      title: 'Box Allocation',
                      subtitle: 'Assign boxes to individual salespeople',
                      icon: Icons.assignment_ind,
                      color: Colors.blue.shade700,
                      tab: AppTab.intake,
                    ),
                    (
                      num: '5',
                      title: 'Salesperson Billing',
                      subtitle: 'Cash/Credit • Main → Sub-Customer',
                      icon: Icons.point_of_sale,
                      color: AppTheme.coralOrange,
                      tab: AppTab.billing,
                    ),
                    (
                      num: '6',
                      title: 'End-of-Day Return',
                      subtitle: 'Return unsold boxes back to company',
                      icon: Icons.keyboard_return,
                      color: Colors.deepPurple,
                      tab: AppTab.home,
                    ),
                    (
                      num: '7',
                      title: 'Khata Ledger',
                      subtitle: 'Track collections & pending dues',
                      icon: Icons.account_balance_wallet,
                      color: Colors.brown.shade600,
                      tab: AppTab.ledger,
                    ),
                    (
                      num: '8',
                      title: 'Accounts & Profit',
                      subtitle: 'Profit, commission & item/customer reports',
                      icon: Icons.analytics,
                      color: Colors.green.shade700,
                      tab: AppTab.home,
                    ),
                  ];

                  return Column(
                    children: [
                      for (int i = 0; i < mobileSteps.length; i++) ...[
                        InkWell(
                          onTap: () => _open(context, mobileSteps[i].tab),
                          borderRadius: BorderRadius.circular(12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Column(
                                children: [
                                  CircleAvatar(
                                    radius: 18,
                                    backgroundColor: mobileSteps[i].color,
                                    child: Text(
                                      mobileSteps[i].num,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Card(
                                  margin: EdgeInsets.zero,
                                  child: ListTile(
                                    leading: Icon(mobileSteps[i].icon,
                                        color: mobileSteps[i].color),
                                    title: Text(
                                      mobileSteps[i].title,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: mobileSteps[i].color,
                                      ),
                                    ),
                                    subtitle: Text(mobileSteps[i].subtitle,
                                        style: const TextStyle(fontSize: 12)),
                                    trailing: const Icon(
                                        Icons.arrow_forward_ios,
                                        size: 14),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (i < mobileSteps.length - 1)
                          Padding(
                            padding: const EdgeInsets.only(left: 17),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Column(
                                children: [
                                  Container(
                                      width: 2,
                                      height: 12,
                                      color: Colors.grey.shade400),
                                  Icon(Icons.arrow_drop_down,
                                      size: 18, color: Colors.grey.shade600),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ],
                  );
                }
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Top Admin / Setup Row
                        Row(
                          children: [
                            _FlowNode(
                              title: 'Roles & Users',
                              subtitle: 'Permissions & Staff Logins',
                              icon: Icons.admin_panel_settings,
                              color: Colors.indigo,
                              onTap: () => _open(context, AppTab.roles),
                            ),
                            const _ArrowRight(label: 'authorizes'),
                            _FlowNode(
                              title: 'Vehicle Intake',
                              subtitle: 'Goa / Ekm • Comm or Cash',
                              icon: Icons.local_shipping,
                              color: AppTheme.deepTeal,
                              onTap: () => _open(context, AppTab.intake),
                            ),
                            const _ArrowRight(label: 'sets floor'),
                            _FlowNode(
                              title: 'Bottom Price',
                              subtitle: 'Manager Min ₹/kg',
                              icon: Icons.price_check,
                              color: Colors.teal.shade700,
                              onTap: () => _open(context, AppTab.intake),
                            ),
                            const _ArrowRight(label: 'assigns'),
                            _FlowNode(
                              title: 'Box Allocation',
                              subtitle: 'Boxes to Salespeople',
                              icon: Icons.assignment_ind,
                              color: Colors.blue.shade700,
                              onTap: () => _open(context, AppTab.intake),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        // Branching Downward Connectors
                        Padding(
                          padding: const EdgeInsets.only(left: 560),
                          child: Row(
                            children: [
                              Column(
                                children: [
                                  Container(
                                    width: 2,
                                    height: 24,
                                    color: Colors.grey.shade400,
                                  ),
                                  Icon(Icons.arrow_drop_down,
                                      color: Colors.grey.shade600, size: 22),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        // Bottom Sales, Credit & Accounts Row
                        Row(
                          children: [
                            _FlowNode(
                              title: 'Accounts & Profit',
                              subtitle: 'Commission & Receivables',
                              icon: Icons.analytics,
                              color: Colors.green.shade700,
                              onTap: () => _open(context, AppTab.home),
                            ),
                            const _ArrowLeft(label: 'reports'),
                            _FlowNode(
                              title: 'Khata Ledger',
                              subtitle: 'Collections & Dues',
                              icon: Icons.account_balance_wallet,
                              color: Colors.brown.shade600,
                              onTap: () => _open(context, AppTab.ledger),
                            ),
                            const _ArrowLeft(label: 'credit / cash'),
                            _FlowNode(
                              title: 'Salesperson Billing',
                              subtitle: 'Main → Sub-Customer',
                              icon: Icons.point_of_sale,
                              color: AppTheme.coralOrange,
                              onTap: () => _open(context, AppTab.billing),
                            ),
                            const _ArrowRight(label: 'unsold'),
                            _FlowNode(
                              title: 'Return Unsold',
                              subtitle: 'End-of-Day to Company',
                              icon: Icons.keyboard_return,
                              color: Colors.deepPurple,
                              onTap: () => _open(context, AppTab.home),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _FlowNode extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _FlowNode({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 175,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withOpacity(0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.35), width: 1.5),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: color,
              child: Icon(icon, color: Colors.white, size: 22),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _ArrowRight extends StatelessWidget {
  final String label;
  const _ArrowRight({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        children: [
          Text(label,
              style: const TextStyle(fontSize: 10, color: AppTheme.textMuted)),
          Row(
            children: [
              Container(width: 22, height: 2, color: Colors.grey.shade400),
              Icon(Icons.arrow_forward_ios,
                  size: 12, color: Colors.grey.shade600),
            ],
          ),
        ],
      ),
    );
  }
}

class _ArrowLeft extends StatelessWidget {
  final String label;
  const _ArrowLeft({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        children: [
          Text(label,
              style: const TextStyle(fontSize: 10, color: AppTheme.textMuted)),
          Row(
            children: [
              Icon(Icons.arrow_back_ios, size: 12, color: Colors.grey.shade600),
              Container(width: 22, height: 2, color: Colors.grey.shade400),
            ],
          ),
        ],
      ),
    );
  }
}
