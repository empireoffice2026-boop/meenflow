import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/auth/auth_service.dart';
import '../../core/market/masters_service.dart';
import '../../core/notifications/whatsapp_service.dart';
import '../../core/theme/app_theme.dart';
import '../../data/local/local_wholesale_repository.dart';
import '../../domain/entities/ledger_entry.dart';

class LedgerScreen extends StatefulWidget {
  const LedgerScreen({super.key});

  @override
  State<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends State<LedgerScreen> {
  final _partyCtrl = TextEditingController();
  final _partyFocus = FocusNode();
  bool _saving = false;
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _partyCtrl.dispose();
    _partyFocus.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _recordPayment() async {
    if (_saving) return;
    final amount = double.tryParse(_amountCtrl.text.trim());
    final typed = _partyCtrl.text.trim();
    if (typed.isEmpty || amount == null || !amount.isFinite || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter customer and a valid amount')),
      );
      return;
    }
    // A payment under an unknown name would never reduce anyone's balance.
    final party = _customerNames()
        .where((n) => n.toLowerCase() == typed.toLowerCase())
        .firstOrNull;
    if (party == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Pick a customer from the list'),
            backgroundColor: Colors.red),
      );
      return;
    }
    _saving = true;
    try {
      await context.read<LocalWholesaleRepository>().addLedgerPayment(
            tenantId: context.read<AuthService>().session?.tenantId ??
                'demo-harbor-01',
            partyName: party,
            partyType: LedgerPartyType.customer,
            amount: amount,
            note: _noteCtrl.text.trim().isEmpty
                ? 'Payment received'
                : _noteCtrl.text.trim(),
          );
    } finally {
      _saving = false;
    }
    if (!mounted) return;
    _partyCtrl.clear();
    _amountCtrl.clear();
    _noteCtrl.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ledger payment recorded')),
    );
  }

  /// Customers with ledger history first, then the rest of the masters.
  List<String> _customerNames() {
    final masters = context.read<MastersService>();
    final seen = <String>{};
    return [
      ...context.read<LocalWholesaleRepository>().customerBalances.keys,
      for (final m in masters.mainCustomers) ...[
        m.name,
        for (final s in masters.subCustomers)
          if (s.mainCustomerId == m.id) '${m.name} → ${s.name}',
      ],
    ].where((n) => seen.add(n.toLowerCase())).toList();
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<LocalWholesaleRepository>();
    final masters = context.watch<MastersService>();
    final dues = repo.customerBalances.entries
        .where((e) => e.value.abs() >= 0.01)
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Container(
            color: Colors.white,
            child: const TabBar(
              labelColor: AppTheme.deepTeal,
              unselectedLabelColor: AppTheme.textMuted,
              indicatorColor: AppTheme.deepTeal,
              tabs: [
                Tab(icon: Icon(Icons.payments_outlined), text: 'New Payment'),
                Tab(icon: Icon(Icons.list_alt), text: 'Ledger Reports'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: RawAutocomplete<String>(
                                  textEditingController: _partyCtrl,
                                  focusNode: _partyFocus,
                                  optionsBuilder: (v) {
                                    final q = v.text.trim().toLowerCase();
                                    return _customerNames().where(
                                        (n) => n.toLowerCase().contains(q));
                                  },
                                  fieldViewBuilder: (_, ctrl, focus, __) =>
                                      TextField(
                                    controller: ctrl,
                                    focusNode: focus,
                                    decoration: const InputDecoration(
                                        labelText: 'Customer Name'),
                                  ),
                                  optionsViewBuilder:
                                      (_, onSelected, options) => Align(
                                    alignment: Alignment.topLeft,
                                    child: Material(
                                      elevation: 4,
                                      borderRadius: BorderRadius.circular(10),
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                            maxHeight: 260, maxWidth: 300),
                                        child: ListView(
                                          padding: EdgeInsets.zero,
                                          shrinkWrap: true,
                                          children: [
                                            for (final o in options)
                                              ListTile(
                                                dense: true,
                                                title: Text(o),
                                                subtitle: (repo.customerBalances[
                                                                o] ??
                                                            0) >
                                                        0
                                                    ? Text(
                                                        'Due ${currency.format(repo.customerBalances[o])}')
                                                    : null,
                                                onTap: () => onSelected(o),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextField(
                                  controller: _amountCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                      labelText: 'Paid (₹)'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _noteCtrl,
                                  decoration: const InputDecoration(
                                      labelText: 'Note (UPI / Cash)'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              ElevatedButton(
                                onPressed: _recordPayment,
                                child: const Text('Record Payment'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Customer Balances',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      if (dues.isEmpty)
                        const Text('No outstanding balances.',
                            style: TextStyle(color: AppTheme.textMuted)),
                      ...dues.map((e) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              title: Text(e.key),
                              subtitle: Text(
                                e.value > 0
                                    ? 'Due ${currency.format(e.value)}'
                                    : 'Paid in advance ${currency.format(-e.value)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: e.value > 0
                                      ? AppTheme.coralOrange
                                      : Colors.green.shade700,
                                ),
                              ),
                              trailing: e.value > 0
                                  ? IconButton(
                                      tooltip: 'Send WhatsApp Reminder',
                                      icon: Icon(Icons.chat,
                                          color: Colors.green.shade700),
                                      onPressed: () =>
                                          WhatsAppService.sendPaymentReminder(
                                        customerName: e.key,
                                        amountDue: e.value,
                                        phone: masters.phoneForCustomer(e.key),
                                      ),
                                    )
                                  : null,
                            ),
                          )),
                      const SizedBox(height: 16),
                      Text(
                        'Ledger Entries (${repo.ledgerEntries.length})',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      ...repo.ledgerEntries.map((entry) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              title: Text(entry.partyName),
                              subtitle: Text(entry.note),
                              trailing: Wrap(
                                spacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    entry.debitAmount > 0
                                        ? '+ ${currency.format(entry.debitAmount)} Due'
                                        : '- ${currency.format(entry.creditAmount)} Paid',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: entry.debitAmount > 0
                                          ? AppTheme.coralOrange
                                          : Colors.green.shade700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
