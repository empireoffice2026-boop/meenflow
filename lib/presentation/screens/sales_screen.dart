import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/auth/auth_service.dart';
import '../../core/auth/current_access.dart';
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
  bool _saving = false;

  static double? _positive(String? v) {
    final n = double.tryParse((v ?? '').trim());
    return n != null && n.isFinite && n > 0 ? n : null;
  }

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
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _saveBill();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveBill() async {
    if (!_formKey.currentState!.validate()) return;
    final market = context.read<MarketOperationsService>();
    final repo = context.read<LocalWholesaleRepository>();
    final access = context.readAccess();
    final activeAllocs = market.allocations
        .where((a) => a.availableBoxes > 0 && access.canUseAllocation(a))
        .toList();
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

    final boxes = int.parse(_cratesCtrl.text.trim());
    if (boxes > alloc.availableBoxes) {
      _showError('Only ${alloc.availableBoxes} boxes available.');
      return;
    }

    final weight = double.parse(_weightCtrl.text.trim());
    // Whole paise, so balances add up exactly to what the bill shows.
    final total = (weight * rate * 100).roundToDouble() / 100;
    final paid = _paymentMode == 'Credit'
        ? (double.tryParse(_paidCtrl.text.trim()) ?? 0)
        : total;
    if (paid > total) {
      _showError('Advance cannot be more than the bill total.');
      return;
    }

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
      tenantId:
          context.read<AuthService>().session?.tenantId ?? 'demo-harbor-01',
      invoiceNumber: repo.nextInvoiceNumber(),
      customerName: customerLabel,
      lotId: alloc.fishItemId,
      species: alloc.species,
      weightKg: weight,
      cratesIssued: boxes,
      ratePerKg: rate,
      totalAmount: total,
      paidAmount: paid,
      paymentMode: _paymentMode,
      createdAt: DateTime.now(),
    );

    try {
      await market.recordAllocatedSale(alloc.id, boxes);
      await repo.recordSale(invoice, fromAllocation: true);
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
      if (mounted) _showError(e is StateError ? e.message : e.toString());
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketOperationsService>();
    final masters = context.watch<MastersService>();
    final repo = context.watch<LocalWholesaleRepository>();
    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
    final access = context.watchAccess();
    final activeAllocs = market.allocations
        .where((a) => a.availableBoxes > 0 && access.canUseAllocation(a))
        .toList();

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
                              decoration: const InputDecoration(
                                  labelText: '2. Fish Item'),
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
                                    validator: (v) => _positive(v) == null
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
                                    // 0 is allowed for loose-weight sales.
                                    validator: (v) {
                                      final n = int.tryParse((v ?? '').trim());
                                      return n == null || n < 0
                                          ? 'Enter boxes'
                                          : null;
                                    },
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
                                    validator: (v) => _positive(v) == null
                                        ? 'Enter rate'
                                        : null,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    isExpanded: true,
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
                                    onChanged: (v) => setState(
                                        () => _paymentMode = v ?? 'Cash'),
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
                                validator: (v) {
                                  final t = (v ?? '').trim();
                                  if (t.isEmpty) return null;
                                  final n = double.tryParse(t);
                                  return n == null || !n.isFinite || n < 0
                                      ? 'Enter amount'
                                      : null;
                                },
                              ),
                            ],
                            const SizedBox(height: 16),
                            Align(
                              alignment: Alignment.centerRight,
                              child: ElevatedButton.icon(
                                onPressed: _saving ? null : _submit,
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
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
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
                            phone: masters.phoneForCustomer(inv.customerName),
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
