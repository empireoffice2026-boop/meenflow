import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/market/market_operations_service.dart';
import '../../core/market/masters_service.dart';
import '../../core/notifications/whatsapp_service.dart';
import '../../core/theme/app_theme.dart';
import '../../data/local/local_wholesale_repository.dart';
import '../../domain/entities/sale_invoice.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  final _formKey = GlobalKey<FormState>();
  final _mainCustomerCtrl = TextEditingController();
  final _subCustomerCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _cratesCtrl = TextEditingController(text: '1');
  final _rateCtrl = TextEditingController();
  final _paidCtrl = TextEditingController();

  String? _selectedMainCustomerId;
  String? _selectedSubCustomerId;
  String? _selectedAllocationId;
  String _paymentMode = 'Cash';

  @override
  void dispose() {
    _mainCustomerCtrl.dispose();
    _subCustomerCtrl.dispose();
    _weightCtrl.dispose();
    _cratesCtrl.dispose();
    _rateCtrl.dispose();
    _paidCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final market = context.read<MarketOperationsService>();
    final repo = context.read<LocalWholesaleRepository>();
    final activeAllocs =
        market.allocations.where((a) => a.availableBoxes > 0).toList();
    if (activeAllocs.isEmpty) return;

    final alloc = activeAllocs.firstWhere(
      (a) => a.id == _selectedAllocationId,
      orElse: () => activeAllocs.first,
    );

    final rate = double.parse(_rateCtrl.text.trim());
    if (rate < alloc.bottomPricePerKg) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Rate ₹${rate.toStringAsFixed(0)}/kg is below Bottom Price (₹${alloc.bottomPricePerKg.toStringAsFixed(0)}/kg)!'),
          backgroundColor: Colors.red,
          action: SnackBarAction(
            label: 'WhatsApp Approval',
            textColor: Colors.white,
            onPressed: () {
              WhatsAppService.sendPriceApprovalRequest(
                salespersonName: alloc.salespersonName,
                species: alloc.species,
                requestedRate: rate,
                bottomPrice: alloc.bottomPricePerKg,
              );
            },
          ),
        ),
      );
      return;
    }

    final weight = double.parse(_weightCtrl.text.trim());
    final total = weight * rate;
    final paid = _paymentMode == 'Credit'
        ? (double.tryParse(_paidCtrl.text.trim()) ?? 0)
        : total;

    final mainCust = _mainCustomerCtrl.text.trim().isNotEmpty
        ? _mainCustomerCtrl.text.trim()
        : (context
                .read<MastersService>()
                .mainCustomers
                .where((m) => m.id == _selectedMainCustomerId)
                .firstOrNull
                ?.name ??
            'Walk-in Customer');
    final subCust = _subCustomerCtrl.text.trim().isNotEmpty
        ? _subCustomerCtrl.text.trim()
        : (context
                .read<MastersService>()
                .subCustomers
                .where((s) => s.id == _selectedSubCustomerId)
                .firstOrNull
                ?.name ??
            '');
    final customerLabel =
        subCust.isNotEmpty ? '$mainCust → $subCust' : mainCust;

    final invoice = SaleInvoice(
      id: const Uuid().v4(),
      tenantId: 'demo-harbor-01',
      invoiceNumber: 'MF-${DateTime.now().millisecondsSinceEpoch % 100000}',
      customerName: customerLabel,
      lotId: repo.lots.isNotEmpty ? repo.lots.first.id : alloc.id,
      species: alloc.species,
      weightKg: weight,
      cratesIssued: int.tryParse(_cratesCtrl.text.trim()) ?? 0,
      ratePerKg: rate,
      totalAmount: total,
      paidAmount: paid,
      paymentMode: _paymentMode,
      createdAt: DateTime.now(),
    );

    try {
      await repo.recordSale(invoice);
      await market.recordAllocatedSale(
        alloc.id,
        int.tryParse(_cratesCtrl.text.trim()) ?? 0,
      );
      if (!mounted) return;
      _mainCustomerCtrl.clear();
      _subCustomerCtrl.clear();
      _weightCtrl.clear();
      _rateCtrl.clear();
      _paidCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Invoice ${invoice.invoiceNumber} saved!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketOperationsService>();
    final masters = context.watch<MastersService>();
    final repo = context.watch<LocalWholesaleRepository>();
    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
    final activeAllocs =
        market.allocations.where((a) => a.availableBoxes > 0).toList();

    if (_selectedAllocationId == null && activeAllocs.isNotEmpty) {
      _selectedAllocationId = activeAllocs.first.id;
    }
    if (_selectedMainCustomerId == null && masters.mainCustomers.isNotEmpty) {
      _selectedMainCustomerId = masters.mainCustomers.first.id;
    }
    final filteredSubs = masters.subCustomers
        .where((s) => s.mainCustomerId == _selectedMainCustomerId)
        .toList();

    return SizedBox.expand(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Salesperson Billing & Sub-Customer Credit',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: AppTheme.textDark,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: activeAllocs.isEmpty
                  ? const Text(
                      'No allocated boxes available. Allocate boxes from Intake first.')
                  : Form(
                      key: _formKey,
                      child: Column(
                        children: [
                          // 1. Main Customer & Sub-Customer
                          if (masters.mainCustomers.isNotEmpty)
                            DropdownButtonFormField<String>(
                              isExpanded: true,
                              value: _selectedMainCustomerId,
                              decoration: const InputDecoration(
                                  labelText: '1. Main Customer'),
                              items: masters.mainCustomers
                                  .map((c) => DropdownMenuItem(
                                      value: c.id, child: Text(c.name)))
                                  .toList(),
                              onChanged: (v) => setState(() {
                                _selectedMainCustomerId = v;
                                _selectedSubCustomerId = null;
                              }),
                            )
                          else
                            TextFormField(
                              controller: _mainCustomerCtrl,
                              decoration: const InputDecoration(
                                  labelText: '1. Main Customer'),
                            ),
                          const SizedBox(height: 12),
                          if (filteredSubs.isNotEmpty)
                            DropdownButtonFormField<String>(
                              isExpanded: true,
                              value: filteredSubs.any(
                                      (s) => s.id == _selectedSubCustomerId)
                                  ? _selectedSubCustomerId
                                  : null,
                              decoration: const InputDecoration(
                                  labelText: 'Sub-Customer (Optional)'),
                              items: filteredSubs
                                  .map((s) => DropdownMenuItem(
                                      value: s.id, child: Text(s.name)))
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _selectedSubCustomerId = v),
                            )
                          else
                            TextFormField(
                              controller: _subCustomerCtrl,
                              decoration: const InputDecoration(
                                  labelText: 'Sub-Customer (Optional)'),
                            ),
                          const SizedBox(height: 12),
                          // 2. Item (Allocated Stock)
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            value: activeAllocs
                                    .any((a) => a.id == _selectedAllocationId)
                                ? _selectedAllocationId
                                : activeAllocs.first.id,
                            decoration:
                                const InputDecoration(labelText: '2. Fish Item'),
                            items: activeAllocs
                                .map((a) => DropdownMenuItem(
                                      value: a.id,
                                      child: Text(
                                        '${a.species} (${a.availableBoxes} boxes • Min ₹${a.bottomPricePerKg.toStringAsFixed(0)}/kg)',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ))
                                .toList(),
                            onChanged: (v) =>
                                setState(() => _selectedAllocationId = v),
                          ),
                          const SizedBox(height: 12),
                          // 3. Weight & Boxes
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _weightCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                      labelText: '3. Weight (kg)'),
                                  validator: (v) =>
                                      double.tryParse(v ?? '') == null
                                          ? 'Enter kg'
                                          : null,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextFormField(
                                  controller: _cratesCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                      labelText: 'Boxes'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // 4. Rate & Payment Mode
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _rateCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                      labelText: '4. Rate ₹/kg'),
                                  validator: (v) =>
                                      double.tryParse(v ?? '') == null
                                          ? 'Enter rate'
                                          : null,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  value: _paymentMode,
                                  decoration: const InputDecoration(
                                      labelText: 'Payment Mode'),
                                  items: const [
                                    DropdownMenuItem(
                                        value: 'Cash', child: Text('Cash')),
                                    DropdownMenuItem(
                                        value: 'UPI', child: Text('UPI')),
                                    DropdownMenuItem(
                                        value: 'Credit',
                                        child: Text('Credit / Khata')),
                                  ],
                                  onChanged: (v) =>
                                      setState(() => _paymentMode = v ?? 'Cash'),
                                ),
                              ),
                            ],
                          ),
                          if (_paymentMode == 'Credit') ...[
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _paidCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                  labelText: 'Advance Paid (₹)'),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Align(
                            alignment: Alignment.centerRight,
                            child: ElevatedButton.icon(
                              onPressed: _submit,
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.coralOrange),
                              icon: const Icon(Icons.receipt),
                              label: const Text('Generate Bill'),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Recent Invoices (${repo.invoices.length})',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ...repo.invoices.map((inv) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text('${inv.invoiceNumber} • ${inv.customerName}'),
                  subtitle: Text(
                      '${inv.species} • ${inv.weightKg} kg @ ₹${inv.ratePerKg}/kg (${inv.paymentMode})'),
                  trailing: Wrap(
                    spacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            currency.format(inv.totalAmount),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          if (inv.balanceDue > 0)
                            Text(
                              'Due: ${currency.format(inv.balanceDue)}',
                              style: const TextStyle(
                                  color: AppTheme.coralOrange, fontSize: 12),
                            ),
                        ],
                      ),
                      IconButton(
                        tooltip: 'Send Invoice on WhatsApp',
                        icon: Icon(Icons.chat, color: Colors.green.shade700),
                        onPressed: () => WhatsAppService.sendInvoice(
                          invoiceNumber: inv.invoiceNumber,
                          customerName: inv.customerName,
                          species: inv.species,
                          weightKg: inv.weightKg,
                          ratePerKg: inv.ratePerKg,
                          totalAmount: inv.totalAmount,
                          balanceDue: inv.balanceDue,
                        ),
                      ),
                    ],
                  ),
                ),
              )),
        ],
      ),
    ),
    );
  }
}
