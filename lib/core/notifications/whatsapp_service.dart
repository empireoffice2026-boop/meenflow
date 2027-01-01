import 'package:url_launcher/url_launcher.dart';

import '../../domain/entities/lr_entry.dart';

/// Sends formatted WhatsApp messages via wa.me deep links (Web & Android).
class WhatsAppService {
  /// wa.me needs a country code; 10-digit numbers are treated as Indian.
  static String normalizePhone(String? phone) {
    var digits = (phone ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    return digits.length == 10 ? '91$digits' : digits;
  }

  /// False if WhatsApp could not be opened.
  static Future<bool> sendMessage({
    required String message,
    String? phone,
  }) async {
    final encoded = Uri.encodeComponent(message);
    final cleanPhone = normalizePhone(phone);
    final url = cleanPhone.isNotEmpty
        ? 'https://wa.me/$cleanPhone?text=$encoded'
        : 'https://wa.me/?text=$encoded';
    final uri = Uri.parse(url);
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  static Future<bool> sendInvoice({
    required String companyName,
    required String invoiceNumber,
    required String customerName,
    required String species,
    required double weightKg,
    required double ratePerKg,
    required double totalAmount,
    required double balanceDue,
    String boxesToReturn = '',
    String? phone,
  }) async {
    final msg = '''
*$companyName*
Bill: $invoiceNumber
Customer: $customerName
Item: $species
Weight: ${formatNumber(weightKg)} kg @ ₹${formatNumber(ratePerKg)}/kg
Total: ₹${totalAmount.toStringAsFixed(2)}
Balance Due: ₹${balanceDue.toStringAsFixed(2)}${boxesToReturn.isEmpty ? '' : '\nBoxes to return: $boxesToReturn'}
Thank you for your business!''';
    return sendMessage(message: msg, phone: phone);
  }

  static Future<bool> sendPaymentReminder({
    required String companyName,
    required String customerName,
    required double amountDue,
    String? phone,
  }) async {
    final msg = '''
*$companyName • Payment Reminder*
Dear $customerName,
Your pending balance is ₹${amountDue.toStringAsFixed(2)}.
Please arrange payment at your earliest convenience. Thank you!''';
    return sendMessage(message: msg, phone: phone);
  }

  static Future<bool> sendPriceApprovalRequest({
    required String salespersonName,
    required String species,
    required double requestedRate,
    required double bottomPrice,
    String? managerPhone,
  }) async {
    final msg = '''
*MeenFlow Price Approval Request*
Salesperson: $salespersonName
Fish: $species
Requested Rate: ₹${formatNumber(requestedRate)}/kg
Manager Bottom Price: ₹${formatNumber(bottomPrice)}/kg
Please approve or update price in MeenFlow.''';
    return sendMessage(message: msg, phone: managerPhone);
  }
}
