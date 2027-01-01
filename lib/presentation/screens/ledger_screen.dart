import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/auth/user_directory_service.dart';
import '../../core/market/billing_service.dart';
import '../../core/market/masters_service.dart';
import '../../domain/entities/ledger_entry.dart';
import '../widgets/bill_views.dart';
import '../widgets/payment_fields.dart';
import '../widgets/ui_kit.dart';

class LedgerScreen extends StatefulWidget {
  const LedgerScreen({super.key});

  @override
  State<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends State<LedgerScreen> {
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  String? _customer;
  String _mode = paymentModes.first;
  bool _saving = false;

  /// Null shows everyone, empty shows customers without a location.
  String? _locationId;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _recordPayment() async {
    if (_saving) return;
    final customer = _customer;
    final amount = positiveNumber(_amountCtrl.text);
    if (customer == null || amount == null) {
      showMessage(
          context,
          customer == null
              ? 'Select the customer'
              : 'Enter the amount received',
          error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await savePayment(context,
          customer: customer,
          amount: amount,
          mode: _mode,
          note: _noteCtrl.text);
      if (!saved || !mounted) return;
      setState(() => _customer = null);
      _amountCtrl.clear();
      _noteCtrl.clear();
      showMessage(context, 'Payment ${formatMoney(amount)} saved');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => FormAndList(
        tabs: const ('New Payment', 'Ledger Reports'),
        form: _form(),
        list: _reports(),
      );

  Widget _form() {
    final balances = context.watch<BillingService>().customerBalances;
    final masters = context.watch<MastersService>();
    // Customers with a balance first, then the rest of the masters. Only
    // these: a payment under another name would reduce nobody's balance.
    final seen = <String>{};
    final names = [
      ...(balances.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
          .map((e) => e.key),
      ...masters.customerLabels,
    ].where((n) => seen.add(n.toLowerCase()));
    final customer = _customer;
    return FormCard(
      title: 'New Payment',
      children: [
        PickField(
          label: 'Customer',
          value: customer,
          options: [
            for (final n in names)
              (
                id: n,
                title: n,
                note: (balances[n] ?? 0) >= 0.01
                    ? 'Due ${formatMoney(balances[n]!)}'
                    : '',
              ),
          ],
          onPicked: (v) => setState(() => _customer = v),
        ),
        if (customer != null) BalanceText(balances[customer] ?? 0),
        FieldPair(
          NumberField(_amountCtrl, 'Amount (₹)', decimal: true),
          PaymentModeField(
              value: _mode, onChanged: (v) => setState(() => _mode = v)),
        ),
        TextField(
          controller: _noteCtrl,
          decoration: const InputDecoration(labelText: 'Note (optional)'),
        ),
        ElevatedButton.icon(
          onPressed: _saving ? null : _recordPayment,
          icon: const Icon(Icons.payments_outlined),
          label: const Text('Record Payment'),
        ),
      ],
    );
  }

  Widget _reports() {
    final billing = context.watch<BillingService>();
    final masters = context.watch<MastersService>();
    final dir = context.watch<UserDirectoryService>();
    String locationOf(String customer) =>
        masters
            .locationById(masters.mainCustomerOf(customer)?.locationId ?? '')
            ?.id ??
        '';
    if (_locationId != null &&
        _locationId != '' &&
        masters.locationById(_locationId!) == null) {
      _locationId = null;
    }
    bool shown(String customer) =>
        _locationId == null || locationOf(customer) == _locationId;
    final dues = billing.customerBalances.entries
        .where((e) => e.value.abs() >= 0.01 && shown(e.key))
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final entries =
        billing.ledgerEntries.where((e) => shown(e.partyName)).toList();
    final total =
        dues.fold<double>(0, (sum, e) => e.value > 0 ? sum + e.value : sum);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('Customer Balances',
            trailing: Text('Total ${formatMoney(total)}',
                style: const TextStyle(fontWeight: FontWeight.bold))),
        if (masters.locations.isNotEmpty) ...[
          DropdownButtonFormField<String?>(
            isExpanded: true,
            value: _locationId,
            decoration: const InputDecoration(labelText: 'Location'),
            items: [
              const DropdownMenuItem(value: null, child: Text('All locations')),
              for (final l in masters.locations)
                DropdownMenuItem(value: l.id, child: Text(l.name)),
              const DropdownMenuItem(value: '', child: Text('No location')),
            ],
            onChanged: (v) => setState(() => _locationId = v),
          ),
          const SizedBox(height: 10),
        ],
        SearchList<MapEntry<String, double>>(
          items: dues,
          hint: 'Search customer',
          searchText: (e) => e.key,
          empty: 'No outstanding balances.',
          itemBuilder: (e) => Card(
            child: ListTile(
              onTap: () => showStatement(context, e.key),
              title: Text(e.key),
              subtitle: BalanceText(e.value),
              trailing: e.value >= 0.01 ? ReminderButton(e.key, e.value) : null,
            ),
          ),
        ),
        const SizedBox(height: 20),
        SectionTitle('Ledger Entries (${entries.length})'),
        SearchList<LedgerEntry>(
          items: entries,
          hint: 'Search customer, bill or note',
          searchText: (e) => '${e.partyName} ${e.note}',
          empty: 'No credit bills or payments yet.',
          itemBuilder: (e) {
            final by = dir.userById(e.createdBy)?.name ?? '';
            return Card(
              child: ListTile(
                onTap: () => showStatement(context, e.partyName),
                title: Text(e.partyName),
                subtitle: Text([
                  e.note,
                  [formatWhen(e.createdAt), by]
                      .where((s) => s.isNotEmpty)
                      .join(' • ')
                ].join('\n')),
                isThreeLine: true,
                trailing: AmountChange(e.debitAmount - e.creditAmount),
              ),
            );
          },
        ),
      ],
    );
  }
}
