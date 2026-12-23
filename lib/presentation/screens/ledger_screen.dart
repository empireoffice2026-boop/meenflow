import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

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
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _partyCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _recordPayment() async {
    final amount = double.tryParse(_amountCtrl.text.trim());
    if (_partyCtrl.text.trim().isEmpty || amount == null || amount <= 0) {
      return;
    }
    await context.read<LocalWholesaleRepository>().addLedgerPayment(
          tenantId: 'demo-harbor-01',
          partyName: _partyCtrl.text.trim(),
          partyType: LedgerPartyType.customer,
          amount: amount,
          note: _noteCtrl.text.trim().isEmpty
              ? 'Payment received'
              : _noteCtrl.text.trim(),
        );
    if (!mounted) return;
    _partyCtrl.clear();
    _amountCtrl.clear();
    _noteCtrl.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ledger payment recorded')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<LocalWholesaleRepository>();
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
                                child: TextField(
                                  controller: _partyCtrl,
                                  decoration: const InputDecoration(
                                      labelText: 'Customer Name'),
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
                                  if (entry.debitAmount > 0)
                                    IconButton(
                                      tooltip: 'Send WhatsApp Reminder',
                                      icon: Icon(Icons.chat,
                                          color: Colors.green.shade700),
                                      onPressed: () =>
                                          WhatsAppService.sendPaymentReminder(
                                        customerName: entry.partyName,
                                        amountDue: entry.debitAmount,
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
