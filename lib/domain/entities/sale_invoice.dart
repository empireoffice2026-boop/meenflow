import 'lr_entry.dart';

/// A saved bill. The invoice number is also its id, so it can exist only once.
class SaleInvoice {
  final String invoiceNumber;
  final String customerName;
  final String lotId; // Consignment fish item the boxes came from
  final String species;
  final double weightKg;
  final int cratesIssued;
  final String boxType;

  /// Boxes the customer took away with the fish and has to bring back.
  final int boxesTaken;
  final double ratePerKg;
  final double totalAmount;
  final double paidAmount;
  final String paymentMode; // 'Cash', 'UPI', 'Credit'
  final DateTime createdAt;
  final String sellerId;
  final String allocationId;

  const SaleInvoice({
    required this.invoiceNumber,
    required this.customerName,
    required this.lotId,
    required this.species,
    required this.weightKg,
    required this.cratesIssued,
    this.boxType = defaultBoxType,
    this.boxesTaken = 0,
    required this.ratePerKg,
    required this.totalAmount,
    required this.paidAmount,
    required this.paymentMode,
    required this.createdAt,
    this.sellerId = '',
    this.allocationId = '',
  });

  double get balanceDue => (totalAmount - paidAmount).clamp(0, double.infinity);

  Map<String, dynamic> toJson() => {
        'invoiceNumber': invoiceNumber,
        'customerName': customerName,
        'lotId': lotId,
        'species': species,
        'weightKg': weightKg,
        'cratesIssued': cratesIssued,
        'boxType': boxType,
        'boxesTaken': boxesTaken,
        'ratePerKg': ratePerKg,
        'totalAmount': totalAmount,
        'paidAmount': paidAmount,
        'paymentMode': paymentMode,
        'createdAt': createdAt.toIso8601String(),
        'sellerId': sellerId,
        'allocationId': allocationId,
      };

  factory SaleInvoice.fromJson(Map<String, dynamic> json) => SaleInvoice(
        invoiceNumber: json['invoiceNumber'] as String,
        customerName: json['customerName'] as String,
        lotId: json['lotId'] as String,
        species: json['species'] as String,
        weightKg: (json['weightKg'] as num).toDouble(),
        cratesIssued: (json['cratesIssued'] as num).toInt(),
        boxType: boxTypeOf(json),
        boxesTaken: (json['boxesTaken'] as num?)?.toInt() ?? 0,
        ratePerKg: (json['ratePerKg'] as num).toDouble(),
        totalAmount: (json['totalAmount'] as num).toDouble(),
        paidAmount: (json['paidAmount'] as num).toDouble(),
        paymentMode: json['paymentMode'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        sellerId: json['sellerId'] as String? ?? '',
        allocationId: json['allocationId'] as String? ?? '',
      );
}
