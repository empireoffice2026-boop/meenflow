import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/market/market_operations_service.dart';
import '../../core/theme/app_theme.dart';
import '../../data/local/local_wholesale_repository.dart';
import '../../domain/entities/vehicle_consignment.dart';

class DashboardScreen extends StatelessWidget {
  final ValueChanged<int>? onSelectTab;
  const DashboardScreen({super.key, this.onSelectTab});

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<LocalWholesaleRepository>();
    final market = context.watch<MarketOperationsService>();
    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');

    final totalBoxes = market.consignments.fold<int>(
        0,
        (sum, c) =>
            sum + c.items.fold<int>(0, (s, i) => s + i.remainingBoxes));
    final totalSales =
        repo.invoices.fold<double>(0, (sum, inv) => sum + inv.totalAmount);
    final totalCollected =
        repo.invoices.fold<double>(0, (sum, inv) => sum + inv.paidAmount);
    final totalCreditDue =
        repo.invoices.fold<double>(0, (sum, inv) => sum + inv.balanceDue);

    final commissionConsignments = market.consignments
        .where((c) => c.settlementType == SettlementType.commission)
        .toList();
    final avgCommissionPct = commissionConsignments.isEmpty
        ? 0.0
        : commissionConsignments.fold<double>(
                0, (s, c) => s + c.commissionPercent) /
            commissionConsignments.length;
    final estimatedCommission = totalSales * (avgCommissionPct / 100);
    final estimatedProfit = totalSales * 0.12;

    final Map<String, double> salesByItem = {};
    final Map<String, double> salesByCustomer = {};
    for (final inv in repo.invoices) {
      salesByItem[inv.species] =
          (salesByItem[inv.species] ?? 0) + inv.totalAmount;
      salesByCustomer[inv.customerName] =
          (salesByCustomer[inv.customerName] ?? 0) + inv.totalAmount;
    }

    return SizedBox.expand(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Gradient Header Banner
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppTheme.deepTeal, Color(0xFF197278)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.deepTeal.withOpacity(0.25),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Market Operations & Accounts',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Today\'s Overview • Live Stock, Billing & Receivables',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.85),
                      fontSize: 13,
                    ),
                  ),
                  if (onSelectTab != null) ...[
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => onSelectTab!(1),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppTheme.deepTeal,
                          ),
                          icon: const Icon(Icons.local_shipping, size: 18),
                          label: const Text('Accept Vehicle'),
                        ),
                        ElevatedButton.icon(
                          onPressed: () => onSelectTab!(2),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.coralOrange,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.point_of_sale, size: 18),
                          label: const Text('New Bill'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),

            // KPI Grid
            LayoutBuilder(
              builder: (context, constraints) {
                final crossAxisCount = constraints.maxWidth > 950
                    ? 4
                    : (constraints.maxWidth > 550 ? 2 : 1);
                return GridView.count(
                  crossAxisCount: crossAxisCount,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  childAspectRatio: crossAxisCount == 1 ? 3.1 : 1.85,
                  children: [
                    _KpiCard(
                      title: 'Unallocated Boxes',
                      value: '$totalBoxes',
                      subtitle:
                          '${market.consignments.length} vehicles accepted',
                      icon: Icons.inventory_2_rounded,
                      color: AppTheme.deepTeal,
                      onTap: onSelectTab != null ? () => onSelectTab!(1) : null,
                    ),
                    _KpiCard(
                      title: 'Total Sales',
                      value: currency.format(totalSales),
                      subtitle: 'Collected: ${currency.format(totalCollected)}',
                      icon: Icons.payments_rounded,
                      color: Colors.green.shade700,
                      onTap: onSelectTab != null ? () => onSelectTab!(2) : null,
                    ),
                    _KpiCard(
                      title: 'Pending Receivables',
                      value: currency.format(totalCreditDue),
                      subtitle: 'Main & Sub-Customer dues',
                      icon: Icons.account_balance_wallet_rounded,
                      color: AppTheme.coralOrange,
                      onTap: onSelectTab != null ? () => onSelectTab!(4) : null,
                    ),
                    _KpiCard(
                      title: 'Profit & Commission',
                      value: currency.format(estimatedProfit),
                      subtitle:
                          'Commission: ${currency.format(estimatedCommission)}',
                      icon: Icons.trending_up_rounded,
                      color: Colors.indigo.shade600,
                      onTap: onSelectTab != null ? () => onSelectTab!(4) : null,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),

            if (salesByItem.isNotEmpty || salesByCustomer.isNotEmpty) ...[
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth > 750;
                  final itemCard = _SummaryListCard(
                    title: 'Sales by Fish Item',
                    entries: salesByItem,
                    currency: currency,
                    color: AppTheme.deepTeal,
                  );
                  final custCard = _SummaryListCard(
                    title: 'Sales by Main / Sub-Customer',
                    entries: salesByCustomer,
                    currency: currency,
                    color: AppTheme.coralOrange,
                  );
                  if (isWide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: itemCard),
                        const SizedBox(width: 14),
                        Expanded(child: custCard),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      itemCard,
                      const SizedBox(height: 14),
                      custCard,
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
            ],

            const Text(
              'Vehicle Arrivals & Settlement',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.textDark,
              ),
            ),
            const SizedBox(height: 10),
            ...market.consignments.map((c) {
              final boxesLeft =
                  c.items.fold<int>(0, (s, i) => s + i.remainingBoxes);
              final totalB = c.items.fold<int>(0, (s, i) => s + i.totalBoxes);
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppTheme.deepTeal.withOpacity(0.1),
                    child: const Icon(Icons.local_shipping,
                        color: AppTheme.deepTeal),
                  ),
                  title: Text('${c.vehicleNumber} • ${c.originLocation}',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                      '${c.supplierName} • ${c.settlementType == SettlementType.commission ? 'Commission ${c.commissionPercent.toStringAsFixed(0)}%' : 'Cash'}'),
                  trailing: Text('$boxesLeft / $totalB boxes',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.deepTeal)),
                ),
              );
            }),
            const SizedBox(height: 20),
            const Text(
              'Salesperson Allocated Stock',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.textDark,
              ),
            ),
            const SizedBox(height: 10),
            ...market.allocations.map((a) {
              final progress = a.allocatedBoxes > 0
                  ? a.availableBoxes / a.allocatedBoxes
                  : 0.0;
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor:
                                AppTheme.deepTeal.withOpacity(0.1),
                            child: const Icon(Icons.person,
                                color: AppTheme.deepTeal),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${a.salespersonName} • ${a.species}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15),
                                ),
                                Text(
                                  '${a.vehicleNumber} (${a.originLocation}) • Min ₹${a.bottomPricePerKg.toStringAsFixed(0)}/kg',
                                  style: const TextStyle(
                                      fontSize: 12, color: AppTheme.textMuted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                            OutlinedButton(
                              onPressed: () =>
                                  market.returnUnsoldBoxes(a.id),
                              child: const Text('Return Unsold'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 6,
                          backgroundColor: Colors.grey.shade200,
                          color: AppTheme.deepTeal,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _SummaryListCard extends StatelessWidget {
  final String title;
  final Map<String, double> entries;
  final NumberFormat currency;
  final Color color;

  const _SummaryListCard({
    required this.title,
    required this.entries,
    required this.currency,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const Divider(),
            if (entries.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('No sales recorded yet.',
                    style: TextStyle(color: AppTheme.textMuted)),
              )
            else
              ...entries.entries.map((e) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(e.key,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w500)),
                        ),
                        Text(currency.format(e.value),
                            style: TextStyle(
                                fontWeight: FontWeight.bold, color: color)),
                      ],
                    ),
                  )),
          ],
        ),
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
  final VoidCallback? onTap;

  const _KpiCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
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
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
              ],
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 24,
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
      ),
    );
  }
}
