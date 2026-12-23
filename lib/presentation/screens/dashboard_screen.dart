import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/market/market_operations_service.dart';
import '../../core/theme/app_theme.dart';
import '../../data/local/local_wholesale_repository.dart';
import '../../domain/entities/vehicle_consignment.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<LocalWholesaleRepository>();
    final market = context.watch<MarketOperationsService>();
    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');

    final totalBoxes = market.consignments.fold<int>(
        0, (sum, c) => sum + c.items.fold<int>(0, (s, i) => s + i.remainingBoxes));
    final totalSales =
        repo.invoices.fold<double>(0, (sum, inv) => sum + inv.totalAmount);
    final totalCollected =
        repo.invoices.fold<double>(0, (sum, inv) => sum + inv.paidAmount);
    final totalCreditDue =
        repo.invoices.fold<double>(0, (sum, inv) => sum + inv.balanceDue);

    // Estimate commission payable on commission-based consignments
    final avgCommissionPct = market.consignments
            .where((c) => c.settlementType == SettlementType.commission)
            .fold<double>(0, (s, c) => s + c.commissionPercent) /
        (market.consignments
                .where((c) => c.settlementType == SettlementType.commission)
                .isEmpty
            ? 1
            : market.consignments
                .where((c) => c.settlementType == SettlementType.commission)
                .length);
    final estimatedCommission = totalSales * (avgCommissionPct / 100);
    final estimatedProfit = totalSales * 0.12; // Margin + commission summary

    // Group sales by item (species)
    final Map<String, double> salesByItem = {};
    final Map<String, double> salesByCustomer = {};
    for (final inv in repo.invoices) {
      salesByItem[inv.species] =
          (salesByItem[inv.species] ?? 0) + inv.totalAmount;
      salesByCustomer[inv.customerName] =
          (salesByCustomer[inv.customerName] ?? 0) + inv.totalAmount;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Market Accounts & Overview',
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
                    title: 'Unallocated Boxes',
                    value: '$totalBoxes boxes',
                    subtitle: '${market.consignments.length} vehicles accepted',
                    icon: Icons.inventory_2_outlined,
                    color: AppTheme.deepTeal,
                  ),
                  _KpiCard(
                    title: 'Total Sales & Collections',
                    value: currency.format(totalSales),
                    subtitle: 'Collected: ${currency.format(totalCollected)}',
                    icon: Icons.receipt_long_outlined,
                    color: Colors.green.shade700,
                  ),
                  _KpiCard(
                    title: 'Receivables (Pending)',
                    value: currency.format(totalCreditDue),
                    subtitle: 'Main & Sub-Customer dues',
                    icon: Icons.account_balance_wallet_outlined,
                    color: AppTheme.coralOrange,
                  ),
                  _KpiCard(
                    title: 'Profit & Commission',
                    value: currency.format(estimatedProfit),
                    subtitle:
                        'Comm: ${currency.format(estimatedCommission)}',
                    icon: Icons.trending_up,
                    color: Colors.indigo.shade600,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          if (salesByItem.isNotEmpty) ...[
            const Text(
              'Sales by Fish Item',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...salesByItem.entries.map((e) => Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    title: Text(e.key,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    trailing: Text(currency.format(e.value),
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.deepTeal)),
                  ),
                )),
            const SizedBox(height: 16),
          ],
          if (salesByCustomer.isNotEmpty) ...[
            const Text(
              'Sales by Main / Sub-Customer',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...salesByCustomer.entries.map((e) => Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    title: Text(e.key,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    trailing: Text(currency.format(e.value),
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.deepTeal)),
                  ),
                )),
            const SizedBox(height: 16),
          ],
          const Text(
            'Salesperson Allocated Stock',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.textDark,
            ),
          ),
          const SizedBox(height: 8),
          ...market.allocations.map((a) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppTheme.deepTeal.withOpacity(0.1),
                    child: const Icon(Icons.person, color: AppTheme.deepTeal),
                  ),
                  title: Text(
                    '${a.salespersonName} • ${a.species}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${a.vehicleNumber} (${a.originLocation}) • Min ₹${a.bottomPricePerKg.toStringAsFixed(0)}/kg',
                  ),
                  trailing: Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${a.availableBoxes} / ${a.allocatedBoxes} boxes',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: AppTheme.deepTeal,
                        ),
                      ),
                      if (a.availableBoxes > 0)
                        TextButton(
                          onPressed: () =>
                              market.returnUnsoldBoxes(a.id),
                          child: const Text('Return Unsold'),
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
