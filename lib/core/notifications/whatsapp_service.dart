import 'package:url_launcher/url_launcher.dart';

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

  static Future<void> sendMessage({
    required String message,
    String? phone,
  }) async {
    final encoded = Uri.encodeComponent(message);
    final cleanPhone = normalizePhone(phone);
    final url = cleanPhone.isNotEmpty
        ? 'https://wa.me/$cleanPhone?text=$encoded'
        : 'https://wa.me/?text=$encoded';
    final uri = Uri.parse(url);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<void> sendInvoice({
    required String invoiceNumber,
    required String customerName,
    required String species,
    required double weightKg,
    required double ratePerKg,
    required double totalAmount,
    required double balanceDue,
    String? phone,
  }) async {
    final msg = '''
*MeenFlow Invoice: $invoiceNumber*
Customer: $customerName
Item: $species
Weight: ${weightKg.toStringAsFixed(1)} kg @ ₹${ratePerKg.toStringAsFixed(0)}/kg
Total: ₹${totalAmount.toStringAsFixed(2)}
Balance Due: ₹${balanceDue.toStringAsFixed(2)}
Thank you for your business!''';
    await sendMessage(message: msg, phone: phone);
  }

  static Future<void> sendPaymentReminder({
    required String customerName,
    required double amountDue,
    String? phone,
  }) async {
    final msg = '''
*MeenFlow Payment Reminder*
Dear $customerName,
Your pending balance is ₹${amountDue.toStringAsFixed(2)}.
Please arrange payment at your earliest convenience. Thank you!''';
    await sendMessage(message: msg, phone: phone);
  }

  static Future<void> sendPriceApprovalRequest({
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
Requested Rate: ₹${requestedRate.toStringAsFixed(0)}/kg
Manager Bottom Price: ₹${bottomPrice.toStringAsFixed(0)}/kg
Please approve or update price in MeenFlow.''';
    await sendMessage(message: msg, phone: managerPhone);
  }
}
