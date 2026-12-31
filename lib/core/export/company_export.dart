import 'package:intl/intl.dart';

import '../../domain/entities/ledger_entry.dart';
import '../../domain/entities/sale_invoice.dart';
import '../cloud/cloud_backend.dart';
import '../market/billing_service.dart';

enum ExportKind {
  bills('Bills', 'bills'),
  balances('Customer Balances', 'balances'),
  ledger('Payments & Ledger', 'ledger');

  final String label;
  final String fileName;
  const ExportKind(this.label, this.fileName);
}

typedef ExportFile = ({String name, String csv, int rows});

/// Builds the owner's spreadsheet copies. Always reads from the server, so a
/// phone that is offline or still loading cannot produce a partial file.
class CompanyExport {
  final RecordStore store;
  final String Function(String uid) staffName;
  final DateTime Function() now;

  const CompanyExport(this.store,
      {required this.staffName, this.now = DateTime.now});

  Future<ExportFile> build(ExportKind kind) async {
    final rows = switch (kind) {
      ExportKind.bills => billRows(await _bills(), staffName),
      ExportKind.balances => balanceRows(await _ledger()),
      ExportKind.ledger => ledgerRows(await _ledger()),
    };
    final stamp = DateFormat('yyyy-MM-dd_HHmm').format(now());
    return (
      name: 'meenflow_${kind.fileName}_$stamp.csv',
      csv: toCsv(rows),
      rows: rows.length - 1,
    );
  }

  Future<List<SaleInvoice>> _bills() async =>
      (await store.fetchAllFromServer('invoices'))
          .map(SaleInvoice.fromJson)
          .toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  Future<List<LedgerEntry>> _ledger() async =>
      (await store.fetchAllFromServer('ledger'))
          .map(LedgerEntry.fromJson)
          .toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
}

final _date = DateFormat('yyyy-MM-dd');
final _time = DateFormat('HH:mm');

List<List<Object>> billRows(
        List<SaleInvoice> bills, String Function(String uid) staffName) =>
    [
      [
        'Bill No',
        'Date',
        'Time',
        'Customer',
        'Fish',
        'Boxes',
        'Weight (kg)',
        'Rate per kg',
        'Bill Total',
        'Paid on Bill',
        'Credit on Bill',
        'Payment Mode',
        'Billed By',
      ],
      for (final b in bills)
        [
          b.invoiceNumber,
          _date.format(b.createdAt),
          _time.format(b.createdAt),
          b.customerName,
          b.species,
          b.cratesIssued,
          b.weightKg,
          _money(b.ratePerKg),
          _money(b.totalAmount),
          _money(b.paidAmount),
          _money(b.balanceDue),
          b.paymentMode,
          staffName(b.sellerId),
        ],
    ];

/// Largest due first. Settled customers are included.
List<List<Object>> balanceRows(List<LedgerEntry> oldestFirst) {
  final balances = customerBalancesOf(oldestFirst).entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return [
    ['Customer', 'Balance', 'Status'],
    for (final e in balances)
      [
        e.key,
        _money(e.value),
        e.value.abs() < 0.005
            ? 'Settled'
            : e.value > 0
                ? 'Due'
                : 'Paid in advance',
      ],
  ];
}

List<List<Object>> ledgerRows(List<LedgerEntry> entries) => [
      ['Date', 'Time', 'Party', 'Type', 'Credit Given', 'Received', 'Note'],
      for (final e in entries)
        [
          _date.format(e.createdAt),
          _time.format(e.createdAt),
          e.partyName,
          e.partyType == LedgerPartyType.customer ? 'Customer' : 'Supplier',
          _money(e.debitAmount),
          _money(e.creditAmount),
          e.note,
        ],
    ];

/// Rounded to paise, and never "-0.0".
num _money(double v) => (v * 100).round() / 100 + 0.0;

/// Spreadsheet text. The leading mark makes Excel read ₹ and Malayalam
/// correctly.
String toCsv(List<List<Object>> rows) =>
    '\uFEFF${rows.map((r) => r.map(_cell).join(',')).join('\r\n')}\r\n';

String _cell(Object value) {
  if (value is num) return value.toString();
  var text = value.toString();
  // A name such as "=..." must stay text, not run as a formula.
  if (RegExp(r'^\s*[=+\-@]|^[\t\r]').hasMatch(text)) text = "'$text";
  return RegExp('[",\r\n]').hasMatch(text)
      ? '"${text.replaceAll('"', '""')}"'
      : text;
}
