import 'dart:convert';

import 'package:intl/intl.dart';

import '../../domain/entities/ledger_entry.dart';
import '../../domain/entities/lr_entry.dart';
import '../../domain/entities/sale_invoice.dart';

final _money = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
final _day = DateFormat('d MMM yyyy');
final _time = DateFormat('d MMM yyyy, h:mm a');

String _esc(String text) => const HtmlEscape().convert(text);

String _page(String company, String heading, String body) => '''
<!DOCTYPE html><html><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${_esc(heading)}</title><style>
body{font:14px/1.5 system-ui,sans-serif;color:#17292D;max-width:640px;margin:24px auto;padding:0 16px}
h1{font-size:20px;margin:0;color:#10555D}h2{font-size:15px;margin:2px 0 16px;font-weight:600}
table{width:100%;border-collapse:collapse}td,th{padding:6px 4px;border-bottom:1px solid #DDE5E6;text-align:left}
.n{text-align:right;white-space:nowrap}.t td{font-weight:700;border-bottom:0}
@media print{body{margin:0}}
</style></head><body><h1>${_esc(company)}</h1><h2>${_esc(heading)}</h2>$body
<script>window.onload=function(){window.print()}</script></body></html>''';

String billHtml(SaleInvoice b, {required String company, String seller = ''}) {
  String row(String name, String value, [String css = '']) =>
      '<tr class="$css"><td>${_esc(name)}</td>'
      '<td class="n">${_esc(value)}</td></tr>';
  return _page(company, 'Bill ${b.invoiceNumber}', '''
<table>${[
    row('Date', _time.format(b.createdAt)),
    row('Customer', b.customerName),
    if (seller.isNotEmpty) row('Salesperson', seller),
    row('Item', b.species),
    row('Boxes', '${b.cratesIssued} (${b.boxType})'),
    if (b.boxesTaken > 0) row('Boxes to return', '${b.boxesTaken}'),
    row('Weight', '${formatNumber(b.weightKg)} kg'),
    row('Rate', '₹${formatNumber(b.ratePerKg)} / kg'),
    row('Total', _money.format(b.totalAmount), 't'),
    row('Paid (${b.paymentMode == 'Credit' ? 'advance' : b.paymentMode})',
        _money.format(b.paidAmount)),
    row('Balance due', _money.format(b.balanceDue), 't'),
  ].join()}</table>''');
}

typedef StatementLine = ({LedgerEntry entry, double balance});

/// A customer's entries, oldest first, with the balance after each one.
List<StatementLine> statementOf(Iterable<LedgerEntry> entries) {
  final sorted = entries.toList()
    ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  var balance = 0.0;
  return [
    for (final e in sorted)
      (entry: e, balance: balance += e.debitAmount - e.creditAmount),
  ];
}

String statementHtml(String customer, List<StatementLine> lines,
        {required String company}) =>
    _page(company, 'Statement • $customer', '''
<table><tr><th>Date</th><th>Details</th><th class="n">Credit bill</th><th class="n">Paid</th><th class="n">Balance</th></tr>
${lines.map((l) => '<tr><td>${_day.format(l.entry.createdAt)}</td><td>${_esc(l.entry.note)}</td>'
            '<td class="n">${l.entry.debitAmount > 0 ? _money.format(l.entry.debitAmount) : ''}</td>'
            '<td class="n">${l.entry.creditAmount > 0 ? _money.format(l.entry.creditAmount) : ''}</td>'
            '<td class="n">${_money.format(l.balance)}</td></tr>').join()}
<tr class="t"><td colspan="4">Balance due</td><td class="n">${_money.format(lines.isEmpty ? 0 : lines.last.balance)}</td></tr></table>''');
