import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/auth/current_access.dart';
import '../../core/market/billing_service.dart';
import '../../core/market/masters_service.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/bill_views.dart';
import '../widgets/payment_fields.dart';
import '../widgets/ui_kit.dart';

typedef _Row = ({MainCustomerMaster main, String name, double due});

/// A payment collector's own list: every customer in the locations the office
/// gave them, those who owe the most first.
class CollectionScreen extends StatelessWidget {
  const CollectionScreen({super.key});

  Future<void> _collect(BuildContext context, _Row r) async {
    final amount = TextEditingController();
    var mode = paymentModes.first;
    final saved = await showFormDialog(
      context,
      title: r.name,
      save: 'Save Payment',
      fields: (setState) => [
        NumberField(amount, 'Amount Received (₹)',
            decimal: true,
            autofocus: true,
            helper: r.due > 0 ? 'Due ${formatMoney(r.due)}' : null),
        PaymentModeField(
            value: mode, onChanged: (v) => setState(() => mode = v)),
      ],
      onSave: () async {
        final n = positiveNumber(amount.text);
        if (n == null) return 'Enter a valid amount';
        final done = await savePayment(context,
            customer: r.name, amount: n, mode: mode, mainCustomerId: r.main.id);
        return done ? null : 'Not saved yet';
      },
    );
    if (saved && context.mounted) {
      showMessage(context,
          'Payment ${formatMoney(positiveNumber(amount.text) ?? 0)} saved');
    }
  }

  @override
  Widget build(BuildContext context) {
    final masters = context.watch<MastersService>();
    final balances = context.watch<BillingService>().customerBalances;
    final me = context.watchAccess().user?.id;
    final mine =
        masters.locations.where((l) => l.collectorIds.contains(me)).toList();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionTitle('Payments to Collect'),
              if (mine.isEmpty)
                const EmptyNote(
                    'No location is given to you yet. Ask the office to add you to one.'),
              for (final l in mine) ..._location(context, masters, balances, l),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _location(BuildContext context, MastersService masters,
      Map<String, double> balances, LocationMaster location) {
    final rows = <_Row>[
      for (final m in masters.mainCustomers)
        if (m.locationId == location.id)
          for (final e in masters.balancesUnder(m, balances).entries)
            (main: m, name: e.key, due: e.value),
    ]..sort((a, b) => b.due.compareTo(a.due));
    final total =
        rows.fold<double>(0, (sum, r) => r.due > 0 ? sum + r.due : sum);
    return [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            const Icon(Icons.location_on, size: 20, color: AppTheme.deepTeal),
            const SizedBox(width: 6),
            Expanded(
              child: Text(location.name,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            Text('Due ${formatMoney(total)}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
      SearchList<_Row>(
        items: rows,
        hint: 'Search customer',
        searchText: (r) => '${r.name} ${r.main.phone}',
        empty: 'No customers here yet.',
        itemBuilder: (r) => Card(
          child: ListTile(
            onTap: () => showStatement(context, r.name),
            title: Text(r.name),
            subtitle: BalanceText(r.due),
            trailing: Wrap(
              spacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (r.due >= 0.01) ReminderButton(r.name, r.due),
                OutlinedButton(
                  onPressed: () => _collect(context, r),
                  child: const Text('Collect'),
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
    ];
  }
}
