import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/auth/current_access.dart';
import '../../core/market/billing_service.dart';
import '../../core/market/crate_service.dart';
import '../../core/market/market_operations_service.dart';
import '../../core/market/masters_service.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/box_move.dart';
import '../../domain/entities/lr_entry.dart';
import '../../domain/entities/role_user.dart';
import '../../domain/entities/vehicle_consignment.dart';
import '../app_tab.dart';
import '../widgets/box_widgets.dart';
import '../widgets/ui_kit.dart';

enum _Period {
  today('Today'),
  week('7 days'),
  all('All');

  final String label;
  const _Period(this.label);

  bool includes(DateTime d) {
    if (this == all) return true;
    final now = DateTime.now();
    final start =
        DateTime(now.year, now.month, now.day - (this == week ? 6 : 0));
    return !d.isBefore(start);
  }
}

/// Only what the signed-in person works with: stock for the yard, sales for
/// salespeople, dues for collectors, everything for the owner.
class DashboardScreen extends StatefulWidget {
  final ValueChanged<AppTab> onSelectTab;
  const DashboardScreen({super.key, required this.onSelectTab});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  _Period _period = _Period.today;

  Future<void> _return(BoxAllocation a) async {
    final market = context.read<MarketOperationsService>();
    final boxes = counted(a.availableBoxes, 'box', 'boxes');
    final sure = await confirm(context,
        title: 'Return unsold boxes?',
        text: '$boxes of ${a.species} go back from ${a.salespersonName} to '
            'the company.',
        yes: 'Return $boxes');
    if (!sure) return;
    await market.returnUnsoldBoxes(a.id);
    if (mounted) showMessage(context, '$boxes returned');
  }

  @override
  Widget build(BuildContext context) {
    final billing = context.watch<BillingService>();
    final market = context.watch<MarketOperationsService>();
    final access = context.watchAccess();
    final me = access.user?.id;
    final canBill = access.can(AppPermission.createSales);
    final canEnterLr = access.can(AppPermission.createLR);
    final canIntake = access.can(AppPermission.acceptVehicles);
    final canCollect = access.can(AppPermission.collectPayments);
    final canCrates = access.can(AppPermission.manageCrates);
    final all = access.seesAllMoney;
    final seesSales = canBill || all;
    final seesStock = access.handlesStock || canEnterLr || all;
    void open(AppTab tab) => widget.onSelectTab(tab);

    final bills = [
      for (final i in billing.invoices)
        if (_period.includes(i.createdAt) && (all || i.sellerId == me)) i
    ];
    final sales = bills.fold<double>(0, (sum, i) => sum + i.totalAmount);
    final paidOnBills = bills.fold<double>(0, (sum, i) => sum + i.paidAmount);
    // Payments against older dues are company money, not one seller's.
    final payments = !all
        ? 0.0
        : billing.ledgerEntries
            .where((e) => _period.includes(e.createdAt))
            .fold<double>(0, (sum, e) => sum + e.creditAmount);
    final fishByLot = market.fishByLot;
    final byFish = <String, double>{};
    final byCustomer = <String, double>{};
    for (final i in bills) {
      final fish = fishByLot[i.lotId] ?? i.species;
      byFish[fish] = (byFish[fish] ?? 0) + i.totalAmount;
      byCustomer[i.customerName] =
          (byCustomer[i.customerName] ?? 0) + i.totalAmount;
    }

    final cards = [
      if (seesSales)
        _Kpi(
          title: all ? 'Total Sales' : 'My Sales',
          value: formatMoney(sales),
          note:
              '${counted(bills.length, 'bill')} • Collected ${formatMoney(paidOnBills + payments)}',
          icon: Icons.payments_outlined,
          onTap: canBill ? () => open(AppTab.billing) : null,
        ),
      if (access.can(AppPermission.viewAccounts))
        Builder(builder: (_) {
          final e = market.earnings(bills);
          return _Kpi(
            title: 'Profit & Commission',
            value: formatMoney(e.commission + e.margin),
            note: e.untracedBills > 0
                ? '${counted(e.untracedBills, 'bill')} without a cost not counted'
                : 'Commission ${formatMoney(e.commission)} • Margin ${formatMoney(e.margin)}',
            icon: Icons.trending_up,
          );
        }),
      if (all)
        _Kpi(
          title: 'Pending Receivables',
          value: formatMoney(billing.customerBalances.values
              .where((b) => b > 0)
              .fold<double>(0, (sum, b) => sum + b)),
          note: 'All customer dues until now',
          icon: Icons.account_balance_wallet_outlined,
          alert: true,
          onTap: () => open(AppTab.ledger),
        )
      else if (canCollect)
        _Kpi(
          title: 'To Collect',
          value: formatMoney(context
              .watch<MastersService>()
              .dueForCollector(me, billing.customerBalances)),
          note: 'In your locations',
          icon: Icons.account_balance_wallet_outlined,
          alert: true,
          onTap: () => open(AppTab.ledger),
        ),
      if (seesStock)
        _Kpi(
          title: 'Unallocated Boxes',
          value:
              '${market.consignments.fold<int>(0, (sum, c) => sum + c.boxesLeft)}',
          note: '${counted(market.pendingLrs.length, 'LR')} waiting for Intake',
          icon: Icons.inventory_2_outlined,
          onTap: access.handlesStock
              ? () => open(AppTab.intake)
              : canEnterLr
                  ? () => open(AppTab.lr)
                  : null,
        ),
      if (canCrates)
        Builder(builder: (context) {
          final crates = context.watch<CrateService>();
          final out = crates.crates
              .where((c) => c.status == CrateStatus.dispatched)
              .length;
          final empties = context
              .watchBoxHoldings()
              .fold<int>(0, (sum, h) => sum + h.empty);
          final back =
              crates.supplierBoxes.fold<int>(0, (sum, b) => sum + b.pending);
          return _Kpi(
            title: 'Boxes to Get Back',
            value: '$empties',
            note:
                '${counted(out, 'numbered crate')} out • ${counted(back, 'supplier box', 'supplier boxes')} to return',
            icon: Icons.outbox_outlined,
            onTap: () => open(AppTab.crates),
          );
        }),
    ];

    final stock = [
      for (final a in market.allocations)
        if (a.availableBoxes > 0 &&
            (all || access.handlesStock || (canBill && a.salespersonId == me)))
          a
    ];
    final ownOnly = !all && !access.handlesStock;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1280),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppTheme.deepTeal,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hello, ${access.user?.name ?? ''}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(formatDay(DateTime.now()),
                        style: const TextStyle(color: Color(0xFFCFE3E5))),
                    const SizedBox(height: 14),
                    _Actions([
                      if (canBill)
                        _Action('New Bill', Icons.point_of_sale,
                            () => open(AppTab.billing),
                            main: true),
                      if (canEnterLr)
                        _Action('New LR', Icons.receipt_long,
                            () => open(AppTab.lr)),
                      if (canIntake)
                        _Action('Accept Vehicle', Icons.local_shipping,
                            () => open(AppTab.intake))
                      else if (access.handlesStock)
                        _Action('Allocate Boxes', Icons.assignment_ind,
                            () => open(AppTab.intake)),
                      if (canCollect || all)
                        _Action('Collect Payments', Icons.payments,
                            () => open(AppTab.ledger)),
                      if (canCrates)
                        _Action('Crates & Boxes', Icons.inventory_2,
                            () => open(AppTab.crates)),
                    ]),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (seesSales) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: SegmentedButton<_Period>(
                    showSelectedIcon: false,
                    segments: [
                      for (final p in _Period.values)
                        ButtonSegment(value: p, label: Text(p.label)),
                    ],
                    selected: {_period},
                    onSelectionChanged: (s) =>
                        setState(() => _period = s.first),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              LayoutBuilder(
                builder: (context, size) {
                  final columns =
                      size.maxWidth < 760 ? 2 : cards.length.clamp(2, 5);
                  final width = (size.maxWidth - 12 * (columns - 1)) / columns;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final c in cards)
                        SizedBox(
                          // A single card or an odd last one fills the row.
                          width: columns == 2 &&
                                  cards.length.isOdd &&
                                  c == cards.last
                              ? size.maxWidth
                              : width,
                          height: 142,
                          child: c,
                        ),
                    ],
                  );
                },
              ),
              if (seesSales && bills.isNotEmpty) ...[
                const SizedBox(height: 20),
                _SideBySide(
                  _Ranking('Sales by Fish', byFish),
                  _Ranking('Sales by Customer', byCustomer),
                ),
              ],
              if (canBill) ...[
                const SizedBox(height: 24),
                _myBoxes(access),
              ],
              if (seesStock || canBill) ...[
                const SizedBox(height: 24),
                _SideBySide(
                  seesStock ? _arrivals(market) : null,
                  canBill || access.handlesStock || all
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SectionTitle(ownOnly
                                ? 'My Stock'
                                : 'Stock with Salespeople'),
                            SearchList<BoxAllocation>(
                              items: stock,
                              hint: 'Search salesperson or fish',
                              searchText: (a) =>
                                  '${a.salespersonName} ${a.species}',
                              itemBuilder: (a) =>
                                  _stockCard(a, access, showName: !ownOnly),
                              empty: ownOnly
                                  ? 'No boxes with you now.'
                                  : 'No boxes with salespeople now.',
                            ),
                          ],
                        )
                      : null,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Empty boxes this salesperson answers for: their own, and those their
  /// customers took.
  Widget _myBoxes(CurrentAccess access) {
    final me = access.user?.id ?? '';
    final mine = {
      for (final i in context.watch<BillingService>().invoices)
        if (i.sellerId == me && i.boxesTaken > 0)
          i.customerName.trim().toLowerCase()
    };
    final holdings = context.watchBoxHoldings();
    final own = [
      for (final h in holdings)
        if (h.kind == HolderKind.salesperson && h.key == me && h.empty > 0) h
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Boxes to Get Back'),
        for (final h in own)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
                'With you, to give back to the company: '
                '${boxCount(h.empty, h.boxType)}',
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        BoxHolderList(
          holdings: [
            for (final h in holdings)
              if (h.kind == HolderKind.customer && mine.contains(h.key)) h
          ],
          toSeller: access.can(AppPermission.manageCrates) ? '' : me,
          empty: 'No customer has boxes from your bills.',
        ),
      ],
    );
  }

  Widget _arrivals(MarketOperationsService market) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Latest Vehicles'),
          if (market.consignments.isEmpty)
            const EmptyNote('No vehicle received yet.'),
          for (final c in market.consignments.take(6))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  leading: const Icon(Icons.local_shipping_outlined,
                      color: AppTheme.deepTeal),
                  title: Text(c.title,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                      '${c.supplierName} • ${formatWhen(c.acceptedAt)}\n${c.settlementType == SettlementType.commission ? 'Commission ${formatNumber(c.commissionPercent)}%' : 'Cash'}'),
                  isThreeLine: true,
                  trailing: Text('${c.boxesLeft} / ${c.boxesTotal}\nboxes left',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.deepTeal)),
                ),
              ),
            ),
        ],
      );

  Widget _stockCard(BoxAllocation a, CurrentAccess access,
          {required bool showName}) =>
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showName)
                Text(a.salespersonName,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 15)),
              Text(a.species,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(
                '${formatDay(a.allocatedAt)} • ${a.bottomPricePerKg > 0 ? 'Min ₹${formatNumber(a.bottomPricePerKg)}/kg' : 'Min price not set'}',
                style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                        '${a.availableBoxes} of ${counted(a.allocatedBoxes, 'box', 'boxes')} left',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.deepTeal)),
                  ),
                  if (access.canUseAllocation(a))
                    OutlinedButton(
                      onPressed: () => _return(a),
                      child: const Text('Return Unsold'),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: a.allocatedBoxes > 0
                      ? a.availableBoxes / a.allocatedBoxes
                      : 0,
                  minHeight: 6,
                  backgroundColor: AppTheme.line,
                  color: AppTheme.deepTeal,
                  semanticsLabel: 'Boxes left',
                ),
              ),
            ],
          ),
        ),
      );
}

/// Next to each other when there is room, otherwise one below the other.
class _SideBySide extends StatelessWidget {
  final Widget? first;
  final Widget? second;
  const _SideBySide(this.first, this.second);

  @override
  Widget build(BuildContext context) {
    final a = first, b = second;
    if (a == null || b == null) return a ?? b ?? const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, size) => size.maxWidth >= 760
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: a),
                const SizedBox(width: 16),
                Expanded(child: b),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [a, const SizedBox(height: 16), b],
            ),
    );
  }
}

/// In a row, or two next to each other on a phone.
class _Actions extends StatelessWidget {
  final List<Widget> children;
  const _Actions(this.children);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, size) => Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final c in children)
              if (size.maxWidth < 480 && children.length > 1)
                SizedBox(width: (size.maxWidth - 10) / 2, child: c)
              else
                c,
          ],
        ),
      );
}

class _Action extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool main;
  const _Action(this.label, this.icon, this.onTap, {this.main = false});

  @override
  Widget build(BuildContext context) => ElevatedButton.icon(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: main ? AppTheme.dueText : Colors.white,
          foregroundColor: main ? Colors.white : AppTheme.deepTeal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
        icon: Icon(icon, size: 18),
        label:
            FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1)),
      );
}

class _Kpi extends StatelessWidget {
  final String title;
  final String value;
  final String note;
  final IconData icon;
  final bool alert;
  final VoidCallback? onTap;

  const _Kpi({
    required this.title,
    required this.value,
    required this.note,
    required this.icon,
    this.alert = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => Card(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: AppTheme.textMuted,
                              fontWeight: FontWeight.w600,
                              fontSize: 13)),
                    ),
                    Icon(icon,
                        size: 20,
                        color: alert ? AppTheme.dueText : AppTheme.deepTeal),
                  ],
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(value,
                      style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: alert ? AppTheme.dueText : AppTheme.deepTeal)),
                ),
                Text(note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12, color: AppTheme.textMuted)),
              ],
            ),
          ),
        ),
      );
}

/// The biggest amounts first.
class _Ranking extends StatelessWidget {
  static const _max = 8;
  final String title;
  final Map<String, double> amounts;
  const _Ranking(this.title, this.amounts);

  @override
  Widget build(BuildContext context) {
    final rows = amounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final rest = rows.skip(_max).fold<double>(0, (sum, e) => sum + e.value);
    return FormCard(
      title: title,
      children: [
        for (final (name, amount) in [
          for (final e in rows.take(_max)) (e.key, e.value),
          if (rest > 0) ('${rows.length - _max} others', rest),
        ])
          Row(
            children: [
              Expanded(child: Text(name)),
              const SizedBox(width: 10),
              Text(formatMoney(amount),
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, color: AppTheme.deepTeal)),
            ],
          ),
      ],
    );
  }
}
