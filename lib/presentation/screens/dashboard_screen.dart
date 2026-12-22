import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/local/local_wholesale_repository.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<LocalWholesaleRepository>();
    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');

    final totalStockKg =
        repo.lots.fold<double>(0, (sum, lot) => sum + lot.availableWeightKg);
    final totalCrates =
        repo.lots.fold<int>(0, (sum, lot) => sum + lot.crateCount);
    final totalSales =
        repo.invoices.fold<double>(0, (sum, inv) => sum + inv.totalAmount);
    final totalCreditDue =
        repo.invoices.fold<double>(0, (sum, inv) => sum + inv.balanceDue);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Wholesale Overview',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: AppTheme.textDark,
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final crossAxisCount = constraints.maxWidth > 900
                  ? 4
                  : (constraints.maxWidth > 550 ? 2 : 1);
              return GridView.count(
                crossAxisCount: crossAxisCount,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: crossAxisCount == 1 ? 3.0 : 1.9,
                children: [
                  _KpiCard(
                    title: 'Cold Storage Stock',
                    value: '${totalStockKg.toStringAsFixed(1)} kg',
                    subtitle: '$totalCrates crates across ${repo.lots.length} lots',
                    icon: Icons.inventory_2_outlined,
                    color: AppTheme.deepTeal,
                  ),
                  _KpiCard(
                    title: 'Total Sales',
                    value: currency.format(totalSales),
                    subtitle: '${repo.invoices.length} invoices recorded',
                    icon: Icons.receipt_long_outlined,
                    color: Colors.green.shade700,
                  ),
                  _KpiCard(
                    title: 'Credit Receivable',
                    value: currency.format(totalCreditDue),
                    subtitle: 'Pending customer dues',
                    icon: Icons.account_balance_wallet_outlined,
                    color: AppTheme.coralOrange,
                  ),
                  _KpiCard(
                    title: 'Cloud Architecture',
                    value: 'Offline-First',
                    subtitle: 'Firebase Phase 1 • Cloud-Agnostic',
                    icon: Icons.cloud_sync_outlined,
                    color: Colors.indigo.shade600,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          const Text(
            'Active Fish Lots',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.textDark,
            ),
          ),
          const SizedBox(height: 8),
          ...repo.lots.map((lot) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppTheme.deepTeal.withOpacity(0.1),
                    child: const Icon(Icons.set_meal, color: AppTheme.deepTeal),
                  ),
                  title: Text(
                    '${lot.species} (${lot.grade})',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${lot.supplierOrBoat} • ${lot.crateCount} crates',
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${lot.availableWeightKg.toStringAsFixed(1)} kg',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: AppTheme.deepTeal,
                        ),
                      ),
                      Text(
                        lot.isSynced ? 'Synced' : 'Pending Sync',
                        style: TextStyle(
                          fontSize: 11,
                          color: lot.isSynced ? Colors.green : Colors.orange,
                        ),
                      ),
                    ],
                  ),
                ),
              )),
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _KpiCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                Icon(icon, color: color, size: 20),
              ],
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
