import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/auth/user_directory_service.dart';
import '../../core/market/billing_service.dart';
import '../../core/market/masters_service.dart';
import '../../core/notifications/whatsapp_service.dart';
import '../../core/print/print_page.dart';
import '../../core/print/receipts.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/lr_entry.dart';
import '../../domain/entities/sale_invoice.dart';
import 'ui_kit.dart';

void _print(BuildContext context, String html) {
  if (!printHtml(html)) {
    showMessage(context, 'Allow pop-ups for this site to print.', error: true);
  }
}

Future<void> _whatsApp(BuildContext context, Future<bool> sending) async {
  if (!await sending && context.mounted) {
    showMessage(context, 'Could not open WhatsApp.', error: true);
  }
}

Future<void> sendReminder(BuildContext context, String customer, double due) =>
    _whatsApp(
        context,
        WhatsAppService.sendPaymentReminder(
          companyName: companyOf(context),
          customerName: customer,
          amountDue: due,
          phone: context.read<MastersService>().phoneForCustomer(customer),
        ));

/// The name customers know, for bills and messages.
String companyOf(BuildContext context) {
  final name = context.read<UserDirectoryService>().companyName;
  return name.isEmpty ? 'MeenFlow' : name;
}

Future<void> showBill(BuildContext context, SaleInvoice bill) {
  final company = companyOf(context);
  final seller =
      context.read<UserDirectoryService>().userById(bill.sellerId)?.name ?? '';
  final phone =
      context.read<MastersService>().phoneForCustomer(bill.customerName);
  Widget row(String name, String value, {bool strong = false, Color? color}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
                width: 104,
                child: Text(name,
                    style: const TextStyle(color: AppTheme.textMuted))),
            Expanded(
              child: Text(value,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      fontWeight: strong ? FontWeight.bold : FontWeight.w500,
                      fontSize: strong ? 16 : 14,
                      color: color)),
            ),
          ],
        ),
      );
  return _showSheet(
    context,
    title: 'Bill ${bill.invoiceNumber}',
    children: [
      row('Date', formatWhen(bill.createdAt)),
      row('Customer', bill.customerName),
      if (seller.isNotEmpty) row('Salesperson', seller),
      row('Item', bill.species),
      row('Boxes', '${bill.cratesIssued} (${bill.boxType})'),
      if (bill.boxesTaken > 0)
        row('Boxes to return', '${bill.boxesTaken}', strong: true),
      row('Weight', '${formatNumber(bill.weightKg)} kg'),
      row('Rate', '₹${formatNumber(bill.ratePerKg)} / kg'),
      const Divider(),
      row('Total', formatMoney(bill.totalAmount), strong: true),
      row(bill.paymentMode == 'Credit' ? 'Advance' : bill.paymentMode,
          formatMoney(bill.paidAmount)),
      row('Balance due', formatMoney(bill.balanceDue),
          strong: true,
          color: bill.balanceDue > 0 ? AppTheme.dueText : AppTheme.okText),
    ],
    onWhatsApp: () => _whatsApp(
        context,
        WhatsAppService.sendInvoice(
          companyName: company,
          invoiceNumber: bill.invoiceNumber,
          customerName: bill.customerName,
          species: bill.species,
          weightKg: bill.weightKg,
          ratePerKg: bill.ratePerKg,
          totalAmount: bill.totalAmount,
          balanceDue: bill.balanceDue,
          boxesToReturn:
              bill.boxesTaken > 0 ? '${bill.boxesTaken} (${bill.boxType})' : '',
          phone: phone,
        )),
    html: () => billHtml(bill, company: company, seller: seller),
  );
}

Future<void> showStatement(BuildContext context, String customer) {
  final company = companyOf(context);
  final key = customer.trim().toLowerCase();
  final lines = statementOf(context
      .read<BillingService>()
      .ledgerEntries
      .where((e) => e.partyName.trim().toLowerCase() == key));
  final due = lines.isEmpty ? 0.0 : lines.last.balance;
  return _showSheet(
    context,
    title: customer,
    children: [
      Text('Balance due ${formatMoney(due)}',
          style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: due > 0 ? AppTheme.dueText : AppTheme.okText)),
      const SizedBox(height: 8),
      if (lines.isEmpty) const EmptyNote('No credit bills or payments yet.'),
      for (final l in lines.reversed)
        ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(l.entry.note),
          subtitle: Text(
              '${formatWhen(l.entry.createdAt)} • Balance ${formatMoney(l.balance)}'),
          trailing: AmountChange(l.entry.debitAmount - l.entry.creditAmount),
        ),
    ],
    onWhatsApp: due >= 0.01 ? () => sendReminder(context, customer, due) : null,
    html: lines.isEmpty
        ? null
        : () => statementHtml(customer, lines, company: company),
  );
}

/// More owed in coral, a payment in green.
class AmountChange extends StatelessWidget {
  final double amount;
  const AmountChange(this.amount, {super.key});

  @override
  Widget build(BuildContext context) => Text(
        amount > 0
            ? '+ ${formatMoney(amount)} due'
            : '− ${formatMoney(-amount)} paid',
        style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: amount > 0 ? AppTheme.dueText : AppTheme.okText),
      );
}

Future<void> _showSheet(
  BuildContext context, {
  required String title,
  required List<Widget> children,
  VoidCallback? onWhatsApp,
  String Function()? html,
}) =>
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.all(20),
        title: Text(title),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          if (canPrint && html != null)
            OutlinedButton.icon(
              onPressed: () => _print(ctx, html()),
              icon: const Icon(Icons.print_outlined, size: 18),
              label: const Text('Print'),
            ),
          if (onWhatsApp != null)
            ElevatedButton.icon(
              onPressed: onWhatsApp,
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.okText),
              icon: const Icon(Icons.chat, size: 18),
              label: const Text('WhatsApp'),
            ),
        ],
      ),
    );

class BalanceText extends StatelessWidget {
  final double due;
  const BalanceText(this.due, {super.key});

  @override
  Widget build(BuildContext context) => Text(
        due >= 0.01
            ? 'Due ${formatMoney(due)}'
            : due <= -0.01
                ? 'Paid in advance ${formatMoney(-due)}'
                : 'Nothing due',
        style: TextStyle(
          fontWeight: due.abs() >= 0.01 ? FontWeight.bold : null,
          color: due >= 0.01
              ? AppTheme.dueText
              : due <= -0.01
                  ? AppTheme.okText
                  : null,
        ),
      );
}

class ReminderButton extends StatelessWidget {
  final String customer;
  final double due;
  const ReminderButton(this.customer, this.due, {super.key});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Send WhatsApp Reminder',
        icon: const Icon(Icons.chat, color: AppTheme.okText),
        onPressed: () => sendReminder(context, customer, due),
      );
}
