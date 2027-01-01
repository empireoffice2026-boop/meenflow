import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/auth/current_access.dart';
import '../../core/market/billing_service.dart';
import '../../core/market/market_operations_service.dart';
import '../../core/market/masters_service.dart';
import '../../core/notifications/whatsapp_service.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/lr_entry.dart';
import '../../domain/entities/sale_invoice.dart';
import '../../domain/entities/vehicle_consignment.dart';
import '../widgets/bill_views.dart';
import '../widgets/box_widgets.dart';
import '../widgets/ui_kit.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  /// The choice for someone who is not in the customer list.
  static const _walkIn = '';
  final _formKey = GlobalKey<FormState>();
  final _weightCtrl = TextEditingController();
  final _rateCtrl = TextEditingController();
  final _boxesCtrl = TextEditingController(text: '1');
  final _paidCtrl = TextEditingController();
  String? _customerId;
  String _subCustomerId = '';
  String? _allocationId;
  String _paymentMode = 'Cash';
  bool _boxesTaken = false;
  bool _saving = false;
  String? _customerError;
  String? _lotError;

  @override
  void dispose() {
    _weightCtrl.dispose();
    _rateCtrl.dispose();
    _boxesCtrl.dispose();
    _paidCtrl.dispose();
    super.dispose();
  }

  List<BoxAllocation> _myBoxes(
          MarketOperationsService market, CurrentAccess access) =>
      market.allocations
          .where((a) => a.availableBoxes > 0 && access.canUseAllocation(a))
          .toList();

  /// "Main → Sub", or null while no customer is chosen.
  String? _customerLabel(MastersService masters) {
    if (_customerId == _walkIn) return 'Walk-in Customer';
    final main = masters.mainCustomers
        .where((m) => m.id == _customerId)
        .firstOrNull
        ?.name;
    if (main == null) return null;
    final sub = masters.subCustomers
        .where((s) => s.id == _subCustomerId && s.mainCustomerId == _customerId)
        .firstOrNull;
    return sub == null ? main : '$main → ${sub.name}';
  }

  Future<void> _submit() async {
    if (_saving) return;
    final market = context.read<MarketOperationsService>();
    final billing = context.read<BillingService>();
    final customer = _customerLabel(context.read<MastersService>());
    final alloc = _myBoxes(market, context.readAccess())
        .where((a) => a.id == _allocationId)
        .firstOrNull;
    setState(() {
      _customerError = customer == null
          ? 'Select the customer'
          : _customerId == _walkIn && _paymentMode == 'Credit'
              ? 'Credit needs a customer added by the office'
              : null;
      _lotError = alloc == null ? 'Select the fish' : null;
    });
    if (!_formKey.currentState!.validate() ||
        _customerError != null ||
        customer == null ||
        alloc == null) {
      return;
    }

    final rate = double.parse(_rateCtrl.text.trim());
    if (rate < alloc.bottomPricePerKg) {
      showMessage(
        context,
        '₹${formatNumber(rate)}/kg is below the bottom price of ₹${formatNumber(alloc.bottomPricePerKg)}/kg.',
        error: true,
        action: SnackBarAction(
          label: 'Ask approval',
          textColor: Colors.white,
          onPressed: () => WhatsAppService.sendPriceApprovalRequest(
            salespersonName: alloc.salespersonName,
            species: alloc.species,
            requestedRate: rate,
            bottomPrice: alloc.bottomPricePerKg,
          ),
        ),
      );
      return;
    }

    final boxes = int.parse(_boxesCtrl.text.trim());
    final weight = double.parse(_weightCtrl.text.trim());
    setState(() => _saving = true);
    try {
      // A saved bill cannot be changed, so catch a slip like 220 for 22.
      final usual = _usualWeight(alloc, boxes);
      if (usual > 0 && (weight > usual * 1.5 || weight < usual * 0.5)) {
        final sure = await confirm(context,
            title: 'Check the weight',
            text:
                '${counted(boxes, 'box', 'boxes')} are usually about ${formatNumber(usual)} kg, but the bill says ${formatNumber(weight)} kg. A saved bill cannot be changed.',
            yes: 'Weight is correct',
            no: 'Go back');
        if (!sure) return;
      }
      final bill = await billing.recordSale(
        allocation: alloc,
        customerName: customer,
        weightKg: weight,
        boxes: boxes,
        ratePerKg: rate,
        paymentMode: _paymentMode,
        advance: double.tryParse(_paidCtrl.text.trim()) ?? 0,
        boxType: market.boxTypeOfLot(alloc.fishItemId),
        boxesTaken: _boxesTaken,
      );
      if (!mounted) return;
      // The next bill is for someone else, so the customer is asked again.
      setState(() {
        _customerId = null;
        _subCustomerId = '';
        _boxesCtrl.text = '1';
        _boxesTaken = false;
        _weightCtrl.clear();
        _rateCtrl.clear();
        _paidCtrl.clear();
      });
      showMessage(
        context,
        'Bill ${bill.invoiceNumber} saved',
        action: SnackBarAction(
          label: 'View bill',
          textColor: Colors.white,
          onPressed: () {
            if (mounted) showBill(context, bill);
          },
        ),
      );
    } on StateError catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _boxTypeOf(BoxAllocation a) =>
      context.read<MarketOperationsService>().boxTypeOfLot(a.fishItemId);

  double _usualWeight(BoxAllocation alloc, int boxes) =>
      boxes *
      (context
              .read<MarketOperationsService>()
              .lotById(alloc.fishItemId)
              ?.kgPerBox ??
          0);

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketOperationsService>();
    final billing = context.watch<BillingService>();
    final access = context.watchAccess();
    final mine = access.seesAllMoney
        ? billing.invoices
        : [
            for (final i in billing.invoices)
              if (i.sellerId == access.user?.id) i
          ];
    final boxes = _myBoxes(market, access);
    return FormAndList(
      form: boxes.isEmpty
          ? const FormCard(title: 'New Bill', children: [
              EmptyNote(
                  'You have no boxes to sell. Boxes appear here as soon as they are allocated to you.')
            ])
          : Form(
              key: _formKey,
              child: _form(context.watch<MastersService>(), boxes, access),
            ),
      list: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(access.seesAllMoney
              ? 'All Bills (${mine.length})'
              : 'My Bills (${mine.length})'),
          SearchList<SaleInvoice>(
            items: mine,
            hint: 'Search bill, customer or fish',
            searchText: (i) =>
                '${i.invoiceNumber} ${i.customerName} ${i.species}',
            itemBuilder: _billCard,
            empty: 'No bills yet.',
          ),
        ],
      ),
    );
  }

  Widget _billCard(SaleInvoice b) => Card(
        child: ListTile(
          onTap: () => showBill(context, b),
          title: Text(b.customerName),
          subtitle: Text(
              '${b.invoiceNumber} • ${formatWhen(b.createdAt)}\n${b.species} • ${formatNumber(b.weightKg)} kg @ ₹${formatNumber(b.ratePerKg)}'),
          isThreeLine: true,
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(formatMoney(b.totalAmount),
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.bold)),
              Text(
                b.balanceDue > 0
                    ? 'Due ${formatMoney(b.balanceDue)}'
                    : b.paymentMode,
                style: TextStyle(
                    fontSize: 12,
                    color: b.balanceDue > 0
                        ? AppTheme.dueText
                        : AppTheme.textMuted),
              ),
            ],
          ),
        ),
      );

  Widget _form(
      MastersService masters, List<BoxAllocation> boxes, CurrentAccess access) {
    if (_allocationId == null && boxes.length == 1) {
      _allocationId = boxes.single.id;
    }
    final alloc = boxes.where((a) => a.id == _allocationId).firstOrNull;
    final subs = masters.subCustomers
        .where((s) => s.mainCustomerId == _customerId)
        .toList();
    final customer = _customerLabel(masters);
    final due = customer == null
        ? 0.0
        : context.read<BillingService>().balanceOf(customer);
    final usual = alloc == null
        ? 0.0
        : _usualWeight(alloc, int.tryParse(_boxesCtrl.text) ?? 0);
    final billedBoxes = int.tryParse(_boxesCtrl.text.trim()) ?? 0;
    final total = (positiveNumber(_weightCtrl.text) ?? 0) *
        (positiveNumber(_rateCtrl.text) ?? 0);
    void refresh(String _) => setState(() {});

    return FormCard(
      title: 'New Bill',
      children: [
        PickField(
          label: 'Customer',
          value: _customerId,
          errorText: _customerError,
          options: [
            for (final c in masters.mainCustomers)
              (
                id: c.id,
                title: c.name,
                note: masters.locationById(c.locationId)?.name ?? ''
              ),
            (id: _walkIn, title: 'Walk-in Customer', note: 'Cash or UPI only'),
          ],
          onPicked: (v) => setState(() {
            _customerId = v;
            _subCustomerId = '';
            _customerError = null;
          }),
        ),
        if (subs.isNotEmpty)
          PickField(
            label: 'Sub-Customer',
            value: _subCustomerId,
            options: [
              (id: '', title: 'No sub-customer', note: ''),
              for (final s in subs) (id: s.id, title: s.name, note: s.phone),
            ],
            onPicked: (v) => setState(() => _subCustomerId = v),
          ),
        if (due >= 0.01)
          Text('Already owes ${formatMoney(due)}',
              style: const TextStyle(
                  color: AppTheme.dueText, fontWeight: FontWeight.w600)),
        PickField(
          label: 'Fish',
          value: alloc?.id,
          errorText: _lotError,
          options: [
            for (final a in boxes)
              (
                id: a.id,
                title: a.species,
                note: [
                  counted(a.availableBoxes, 'box', 'boxes'),
                  a.bottomPricePerKg > 0
                      ? 'Min ₹${formatNumber(a.bottomPricePerKg)}/kg'
                      : 'Min price not set',
                  if (a.salespersonId != access.user?.id) a.salespersonName,
                ].join(' • '),
              ),
          ],
          onPicked: (v) => setState(() {
            _allocationId = v;
            _lotError = null;
          }),
        ),
        if (alloc != null)
          Text(
            '${counted(alloc.availableBoxes, 'box', 'boxes')} left • ${alloc.bottomPricePerKg > 0 ? 'Min ₹${formatNumber(alloc.bottomPricePerKg)}/kg' : 'Min price not set'}${usual > 0 ? ' • About ${formatNumber(usual)} kg' : ''}',
            style: const TextStyle(color: AppTheme.textMuted),
          ),
        FieldPair(
          NumberField(
            _boxesCtrl,
            'Boxes',
            onChanged: refresh,
            // 0 is allowed for loose-weight sales.
            validator: (v) {
              final n = int.tryParse((v ?? '').trim());
              if (n == null) return 'Enter boxes';
              return alloc != null && n > alloc.availableBoxes
                  ? 'Only ${alloc.availableBoxes} left'
                  : null;
            },
          ),
          NumberField(
            _weightCtrl,
            'Weight (kg)',
            decimal: true,
            onChanged: refresh,
            validator: (v) =>
                positiveNumber(v ?? '') == null ? 'Enter kg' : null,
          ),
        ),
        FieldPair(
          NumberField(
            _rateCtrl,
            'Rate ₹/kg',
            decimal: true,
            onChanged: refresh,
            validator: (v) =>
                positiveNumber(v ?? '') == null ? 'Enter rate' : null,
          ),
          DropdownButtonFormField<String>(
            isExpanded: true,
            value: _paymentMode,
            decoration: const InputDecoration(labelText: 'Payment'),
            items: const [
              DropdownMenuItem(value: 'Cash', child: Text('Cash')),
              DropdownMenuItem(value: 'UPI', child: Text('UPI')),
              DropdownMenuItem(value: 'Credit', child: Text('Credit')),
            ],
            onChanged: (v) => setState(() => _paymentMode = v ?? 'Cash'),
          ),
        ),
        if (alloc != null && billedBoxes > 0)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _boxesTaken,
            onChanged: (v) => setState(() => _boxesTaken = v ?? false),
            title: const Text('Customer is taking the boxes'),
            subtitle: Text(_boxesTaken && _customerId == _walkIn
                ? 'A walk-in leaves no name. Choose the customer to get the boxes back.'
                : _boxesTaken
                    ? '${boxCount(billedBoxes, _boxTypeOf(alloc))} to get back from the customer'
                    : 'Not ticked: the empty boxes stay with ${alloc.salespersonId == access.user?.id ? 'you' : alloc.salespersonName}'),
          ),
        if (_paymentMode == 'Credit')
          NumberField(
            _paidCtrl,
            'Advance Paid (₹)',
            decimal: true,
            onChanged: refresh,
            validator: (v) {
              final t = (v ?? '').trim();
              if (t.isEmpty) return null;
              final n = double.tryParse(t);
              if (n == null) return 'Enter amount';
              return total > 0 && n > total + 0.005
                  ? 'More than the total'
                  : null;
            },
          ),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.tealTint,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              const Expanded(
                  child: Text('Total',
                      style: TextStyle(fontWeight: FontWeight.w600))),
              Text(formatMoney(total),
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.deepTeal)),
            ],
          ),
        ),
        ElevatedButton.icon(
          onPressed: _saving ? null : _submit,
          style: ElevatedButton.styleFrom(
              // Dark enough for white text.
              backgroundColor: AppTheme.dueText),
          icon: const Icon(Icons.receipt),
          label: const Text('Generate Bill'),
        ),
      ],
    );
  }
}
