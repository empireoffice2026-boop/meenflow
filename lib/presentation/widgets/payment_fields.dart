import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/market/billing_service.dart';
import '../../domain/entities/ledger_entry.dart';
import 'ui_kit.dart';

const paymentModes = ['Cash', 'UPI', 'Bank'];

class PaymentModeField extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const PaymentModeField(
      {super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
        isExpanded: true,
        value: value,
        decoration: const InputDecoration(labelText: 'Paid By'),
        items: [
          for (final m in paymentModes)
            DropdownMenuItem(value: m, child: Text(m)),
        ],
        onChanged: (v) => onChanged(v ?? value),
      );
}

/// Saves a customer's payment. Asks first when it is more than the due, since
/// a saved payment cannot be changed. False if the person went back.
Future<bool> savePayment(
  BuildContext context, {
  required String customer,
  required double amount,
  required String mode,
  String note = '',
  String? mainCustomerId,
}) async {
  final billing = context.read<BillingService>();
  final due = billing.balanceOf(customer);
  if (amount > due + 0.005) {
    final extra = amount - (due > 0 ? due : 0);
    final sure = await confirm(context,
        title: 'More than the due',
        text: '$customer owes ${formatMoney(due > 0 ? due : 0)}. '
            '${formatMoney(extra)} will be kept as paid in advance.',
        yes: 'Save Payment',
        no: 'Go back');
    if (!sure) return false;
  }
  await billing.addLedgerPayment(
    partyName: customer,
    partyType: LedgerPartyType.customer,
    amount: amount,
    note: ['$mode payment received', note.trim()]
        .where((s) => s.isNotEmpty)
        .join(' • '),
    mainCustomerId: mainCustomerId,
  );
  return true;
}
