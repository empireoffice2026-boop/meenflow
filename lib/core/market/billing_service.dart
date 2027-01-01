import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../domain/entities/ledger_entry.dart';
import '../../domain/entities/lr_entry.dart';
import '../../domain/entities/sale_invoice.dart';
import '../../domain/entities/vehicle_consignment.dart';
import '../cloud/cloud_backend.dart';
import '../cloud/cloud_service.dart';
import '../cloud/write_queue.dart';

/// Bills, payments and customer balances.
class BillingService extends CloudService {
  static const _invoicesCol = 'invoices';
  static const _ledgerCol = 'ledger';
  static const _allocationsCol = 'allocations';
  final Uuid _uuid = const Uuid();

  List<SaleInvoice> _invoices = [];
  List<LedgerEntry> _ledgerEntries = [];
  ({String uid, String billCode})? _seller;

  BillingService(super.queue);

  /// Newest first.
  List<SaleInvoice> get invoices => List.unmodifiable(_invoices);
  List<LedgerEntry> get ledgerEntries => List.unmodifiable(_ledgerEntries);

  @override
  void startWatching() {
    watchList(
        _invoicesCol,
        (r) => _invoices = parseAll(r, SaleInvoice.fromJson)
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt)));
    watchList(
        _ledgerCol,
        (r) => _ledgerEntries = parseAll(r, LedgerEntry.fromJson)
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt)));
  }

  @override
  void clear() {
    _invoices = [];
    _ledgerEntries = [];
    _seller = null;
  }

  void setSeller(String uid, String billCode) =>
      _seller = (uid: uid, billCode: billCode);

  ({String uid, String billCode}) get _me =>
      _seller ?? (throw StateError('Still loading your account. Try again.'));

  /// Outstanding amount per customer: credit bills minus payments received.
  /// Negative means the customer has paid in advance.
  Map<String, double> get customerBalances {
    final names = <String, String>{};
    final totals = <String, double>{};
    // Oldest first, so the name used on the original bill is the one shown.
    for (final e in _ledgerEntries.reversed) {
      if (e.partyType != LedgerPartyType.customer) continue;
      final key = e.partyName.trim().toLowerCase();
      names.putIfAbsent(key, () => e.partyName.trim());
      totals[key] = (totals[key] ?? 0) + e.debitAmount - e.creditAmount;
    }
    return {for (final k in totals.keys) names[k]!: totals[k]!};
  }

  /// What one customer owes, ignoring name case.
  double balanceOf(String customer) {
    final key = customer.trim().toLowerCase();
    return _ledgerEntries
        .where((e) =>
            e.partyType == LedgerPartyType.customer &&
            e.partyName.trim().toLowerCase() == key)
        .fold(0, (sum, e) => sum + e.debitAmount - e.creditAmount);
  }

  /// Bills or payments exist for this customer or one of its sub-customers.
  bool hasHistory(String customer) {
    final name = customer.trim().toLowerCase();
    bool same(String label) {
      final l = label.trim().toLowerCase();
      return l == name || l.startsWith('$name → ');
    }

    return _invoices.any((i) => same(i.customerName)) ||
        _ledgerEntries.any((e) => same(e.partyName));
  }

  /// Next number in the signed-in person's own series. Each person has their
  /// own, so phones without internet cannot pick the same number.
  Future<String> _takeInvoiceNumber() async {
    final me = _me;
    final prefix = 'MF-${me.billCode}-';
    // Remembered so a discarded bill's number is never given to another bill.
    final key = 'meenflow_last_bill_v1_${me.uid}';
    final prefs = await SharedPreferences.getInstance();
    var last = prefs.getInt(key) ?? 1000;
    for (final number in [
      ..._invoices.map((i) => i.invoiceNumber),
      ...queue.unsentIds(_invoicesCol),
    ]) {
      if (!number.startsWith(prefix)) continue;
      final n = int.tryParse(number.substring(prefix.length)) ?? 0;
      if (n > last) last = n;
    }
    await prefs.setInt(key, last + 1);
    return '$prefix${last + 1}';
  }

  /// Saves a bill, its stock deduction and its credit entry as one unit.
  Future<SaleInvoice> recordSale({
    required BoxAllocation allocation,
    required String customerName,
    required double weightKg,
    required int boxes,
    required double ratePerKg,
    required String paymentMode,
    double advance = 0,
    String boxType = defaultBoxType,
    bool boxesTaken = false,
  }) async {
    if (boxes < 0 || boxes > allocation.availableBoxes) {
      throw StateError('Only ${allocation.availableBoxes} boxes available.');
    }
    // Whole paise, so balances add up exactly to what the bill shows.
    final total = (weightKg * ratePerKg * 100).roundToDouble() / 100;
    final paid = paymentMode == 'Credit' ? advance : total;
    if (paid > total) {
      throw StateError('Advance cannot be more than the bill total.');
    }
    final invoice = SaleInvoice(
      invoiceNumber: await _takeInvoiceNumber(),
      customerName: customerName,
      lotId: allocation.fishItemId,
      species: allocation.species,
      weightKg: weightKg,
      cratesIssued: boxes,
      boxType: boxType,
      boxesTaken: boxesTaken ? boxes : 0,
      ratePerKg: ratePerKg,
      totalAmount: total,
      paidAmount: paid,
      paymentMode: paymentMode,
      createdAt: DateTime.now(),
      sellerId: _me.uid,
      allocationId: allocation.id,
    );
    await queue.submit(_billRecord(invoice));
    return invoice;
  }

  UnsentRecord _billRecord(SaleInvoice invoice) {
    final number = invoice.invoiceNumber;
    final opId = _uuid.v4();
    return UnsentRecord(
      opId: opId,
      kind: 'bill',
      title: 'Bill $number • ${invoice.customerName} • '
          '₹${invoice.totalAmount.toStringAsFixed(2)}',
      collection: _invoicesCol,
      id: number,
      writes: [
        RecordWrite.set(
            _invoicesCol, number, {...invoice.toJson(), 'opId': opId}),
        RecordWrite.update(
          _allocationsCol,
          invoice.allocationId,
          {'lastInvoice': number},
          increments: {'soldBoxes': invoice.cratesIssued},
        ),
        if (invoice.balanceDue > 0)
          RecordWrite.set(_ledgerCol, 'bill-$number', {
            ...LedgerEntry(
              id: '',
              partyName: invoice.customerName,
              partyType: LedgerPartyType.customer,
              debitAmount: invoice.balanceDue,
              creditAmount: 0,
              note: 'Credit balance for $number',
              createdAt: invoice.createdAt,
            ).toJson(),
            'invoiceNumber': number,
            'createdBy': invoice.sellerId,
          }),
      ],
    );
  }

  /// Sends a refused record again. A bill whose number was used meanwhile on
  /// another phone gets a new number.
  Future<void> retry(UnsentRecord record) async {
    if (record.kind == 'bill' &&
        await store.fetchFromServer(_invoicesCol, record.id) != null) {
      final invoice = SaleInvoice.fromJson({
        ...record.writes.first.data,
        'invoiceNumber': await _takeInvoiceNumber(),
      });
      // Save the renumbered bill before letting go of the refused one.
      await queue.submit(_billRecord(invoice));
      await queue.discard(record);
      return;
    }
    await queue.submit(record);
  }

  Future<void> addLedgerPayment({
    required String partyName,
    required LedgerPartyType partyType,
    required double amount,
    required String note,
    String? mainCustomerId,
  }) async {
    final id = _uuid.v4();
    final opId = _uuid.v4();
    await queue.submit(UnsentRecord(
      opId: opId,
      kind: 'payment',
      title: 'Payment from $partyName • ₹${amount.toStringAsFixed(2)}',
      collection: _ledgerCol,
      id: id,
      writes: [
        RecordWrite.set(_ledgerCol, id, {
          ...LedgerEntry(
            id: id,
            partyName: partyName,
            partyType: partyType,
            debitAmount: 0,
            creditAmount: amount,
            note: note,
            createdAt: DateTime.now(),
          ).toJson(),
          'opId': opId,
          'createdBy': _me.uid,
          // Proves a collector's customer is in their own location.
          if (mainCustomerId != null) 'mainCustomerId': mainCustomerId,
        }),
      ],
    ));
  }
}
