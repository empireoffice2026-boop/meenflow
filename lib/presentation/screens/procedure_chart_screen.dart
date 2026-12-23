import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class ProcedureChartScreen extends StatelessWidget {
  final ValueChanged<int> onSelectTab;

  const ProcedureChartScreen({super.key, required this.onSelectTab});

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
                  return GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.05,
                    children: [
                      _FlowNode(
                        title: '1. Roles & Users',
                        subtitle: 'Permissions & Logins',
                        icon: Icons.admin_panel_settings,
                        color: Colors.indigo,
                        onTap: () => onSelectTab(5),
                      ),
                      _FlowNode(
                        title: '2. Vehicle Intake',
                        subtitle: 'Goa / Ekm • Comm/Cash',
                        icon: Icons.local_shipping,
                        color: AppTheme.deepTeal,
                        onTap: () => onSelectTab(1),
                      ),
                      _FlowNode(
                        title: '3. Bottom Price',
                        subtitle: 'Manager Min ₹/kg',
                        icon: Icons.price_check,
                        color: Colors.teal.shade700,
                        onTap: () => onSelectTab(1),
                      ),
                      _FlowNode(
                        title: '4. Box Allocation',
                        subtitle: 'Boxes to Salespeople',
                        icon: Icons.assignment_ind,
                        color: Colors.blue.shade700,
                        onTap: () => onSelectTab(1),
                      ),
                      _FlowNode(
                        title: '5. Billing & Credit',
                        subtitle: 'Main → Sub-Customer',
                        icon: Icons.point_of_sale,
                        color: AppTheme.coralOrange,
                        onTap: () => onSelectTab(2),
                      ),
                      _FlowNode(
                        title: '6. Masters',
                        subtitle: 'Items & Customers',
                        icon: Icons.category,
                        color: Colors.deepPurple,
                        onTap: () => onSelectTab(3),
                      ),
                      _FlowNode(
                        title: '7. Khata Ledger',
                        subtitle: 'Collections & Dues',
                        icon: Icons.account_balance_wallet,
                        color: Colors.brown.shade600,
                        onTap: () => onSelectTab(4),
                      ),
                      _FlowNode(
                        title: '8. Accounts & Profit',
                        subtitle: 'Commission & Reports',
                        icon: Icons.analytics,
                        color: Colors.green.shade700,
                        onTap: () => onSelectTab(0),
                      ),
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
                          onTap: () => onSelectTab(4),
                        ),
                        const _ArrowRight(label: 'authorizes'),
                        _FlowNode(
                          title: 'Vehicle Intake',
                          subtitle: 'Goa / Ekm • Comm or Cash',
                          icon: Icons.local_shipping,
                          color: AppTheme.deepTeal,
                          onTap: () => onSelectTab(1),
                        ),
                        const _ArrowRight(label: 'sets floor'),
                        _FlowNode(
                          title: 'Bottom Price',
                          subtitle: 'Manager Min ₹/kg',
                          icon: Icons.price_check,
                          color: Colors.teal.shade700,
                          onTap: () => onSelectTab(1),
                        ),
                        const _ArrowRight(label: 'assigns'),
                        _FlowNode(
                          title: 'Box Allocation',
                          subtitle: 'Boxes to Salespeople',
                          icon: Icons.assignment_ind,
                          color: Colors.blue.shade700,
                          onTap: () => onSelectTab(1),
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
                          onTap: () => onSelectTab(0),
                        ),
                        const _ArrowLeft(label: 'reports'),
                        _FlowNode(
                          title: 'Khata Ledger',
                          subtitle: 'Collections & Dues',
                          icon: Icons.account_balance_wallet,
                          color: Colors.brown.shade600,
                          onTap: () => onSelectTab(3),
                        ),
                        const _ArrowLeft(label: 'credit / cash'),
                        _FlowNode(
                          title: 'Salesperson Billing',
                          subtitle: 'Main → Sub-Customer',
                          icon: Icons.point_of_sale,
                          color: AppTheme.coralOrange,
                          onTap: () => onSelectTab(2),
                        ),
                        const _ArrowRight(label: 'unsold'),
                        _FlowNode(
                          title: 'Return Unsold',
                          subtitle: 'End-of-Day to Company',
                          icon: Icons.keyboard_return,
                          color: Colors.deepPurple,
                          onTap: () => onSelectTab(0),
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
              Icon(Icons.arrow_back_ios,
                  size: 12, color: Colors.grey.shade600),
              Container(width: 22, height: 2, color: Colors.grey.shade400),
            ],
          ),
        ],
      ),
    );
  }
}
