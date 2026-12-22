import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class ProcedureChartScreen extends StatelessWidget {
  final ValueChanged<int> onSelectTab;

  const ProcedureChartScreen({super.key, required this.onSelectTab});

  @override
  Widget build(BuildContext context) {
    final steps = [
      (
        step: '1',
        title: 'Setup Micro-Level Roles & Users',
        subtitle:
            'Create custom roles with granular permissions and create Salesperson, Manager, and Dock Receiver logins.',
        icon: Icons.admin_panel_settings,
        color: Colors.indigo,
        tabIndex: 4,
        actionLabel: 'Open Roles',
      ),
      (
        step: '2',
        title: 'Multi-Location Vehicle Intake',
        subtitle:
            'Accept vehicles arriving from Goa, Ernakulam, etc. Record boxes, fish species, and Commission % or Cash settlement.',
        icon: Icons.local_shipping,
        color: AppTheme.deepTeal,
        tabIndex: 1,
        actionLabel: 'Open Intake',
      ),
      (
        step: '3',
        title: 'Manager Sets Bottom Prices',
        subtitle:
            'Fix the minimum selling price (₹/kg) for each fish item so salespeople cannot sell below floor price.',
        icon: Icons.price_check,
        color: Colors.teal.shade700,
        tabIndex: 1,
        actionLabel: 'Set Bottom Price',
      ),
      (
        step: '4',
        title: 'Allocate Boxes to Salespeople',
        subtitle:
            'Assign specific numbers of boxes from accepted vehicles to individual salespeople.',
        icon: Icons.assignment_ind,
        color: Colors.blue.shade700,
        tabIndex: 1,
        actionLabel: 'Allocate Boxes',
      ),
      (
        step: '5',
        title: 'Salesperson Billing & Sub-Customer Credit',
        subtitle:
            'Salespeople view their allocated stock and create Cash, UPI, or Credit bills (Main Customer → Sub-Customer).',
        icon: Icons.point_of_sale,
        color: AppTheme.coralOrange,
        tabIndex: 2,
        actionLabel: 'Open Billing',
      ),
      (
        step: '6',
        title: 'Collections, Profit, Commission & Accounts',
        subtitle:
            'Track pending receivables, ledger payments, profit, commission, and sales by item/customer.',
        icon: Icons.analytics,
        color: Colors.green.shade700,
        tabIndex: 0,
        actionLabel: 'Open Accounts',
      ),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'MeenFlow Market Procedure Chart',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Tap any step below to jump directly to that operation.',
                style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
              ),
              const SizedBox(height: 16),
              for (int i = 0; i < steps.length; i++) ...[
                _ProcedureStepCard(
                  step: steps[i].step,
                  title: steps[i].title,
                  subtitle: steps[i].subtitle,
                  icon: steps[i].icon,
                  color: steps[i].color,
                  actionLabel: steps[i].actionLabel,
                  onTap: () => onSelectTab(steps[i].tabIndex),
                ),
                if (i < steps.length - 1)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 4),
                      child: Icon(Icons.arrow_downward,
                          color: AppTheme.textMuted, size: 22),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ProcedureStepCard extends StatelessWidget {
  final String step;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String actionLabel;
  final VoidCallback onTap;

  const _ProcedureStepCard({
    required this.step,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.actionLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: color.withOpacity(0.12),
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Step $step • $title',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: color,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                          fontSize: 13, color: AppTheme.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: onTap,
                style: ElevatedButton.styleFrom(backgroundColor: color),
                child: Text(actionLabel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
