class SaleInvoice {
  final String id;
  final String tenantId;
  final String invoiceNumber;
  final String customerName;
  final String lotId;
  final String species;
  final double weightKg;
  final int cratesIssued;
  final double ratePerKg;
  final double totalAmount;
  final double paidAmount;
  final String paymentMode; // 'Cash', 'UPI', 'Credit'
  final DateTime createdAt;
  final bool isSynced;

  const SaleInvoice({
    required this.id,
    required this.tenantId,
    required this.invoiceNumber,
    required this.customerName,
    required this.lotId,
    required this.species,
    required this.weightKg,
    required this.cratesIssued,
    required this.ratePerKg,
    required this.totalAmount,
    required this.paidAmount,
    required this.paymentMode,
    required this.createdAt,
    this.isSynced = false,
  });

  double get balanceDue => (totalAmount - paidAmount).clamp(0, double.infinity);

  SaleInvoice copyWith({bool? isSynced}) => SaleInvoice(
        id: id,
        tenantId: tenantId,
        invoiceNumber: invoiceNumber,
        customerName: customerName,
        lotId: lotId,
        species: species,
        weightKg: weightKg,
        cratesIssued: cratesIssued,
        ratePerKg: ratePerKg,
        totalAmount: totalAmount,
        paidAmount: paidAmount,
        paymentMode: paymentMode,
        createdAt: createdAt,
        isSynced: isSynced ?? this.isSynced,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'tenantId': tenantId,
        'invoiceNumber': invoiceNumber,
        'customerName': customerName,
        'lotId': lotId,
        'species': species,
        'weightKg': weightKg,
        'cratesIssued': cratesIssued,
        'ratePerKg': ratePerKg,
        'totalAmount': totalAmount,
        'paidAmount': paidAmount,
        'paymentMode': paymentMode,
        'createdAt': createdAt.toIso8601String(),
        'isSynced': isSynced,
      };

  factory SaleInvoice.fromJson(Map<String, dynamic> json) => SaleInvoice(
        id: json['id'] as String,
        tenantId: json['tenantId'] as String,
        invoiceNumber: json['invoiceNumber'] as String,
        customerName: json['customerName'] as String,
        lotId: json['lotId'] as String,
        species: json['species'] as String,
        weightKg: (json['weightKg'] as num).toDouble(),
        cratesIssued: (json['cratesIssued'] as num).toInt(),
        ratePerKg: (json['ratePerKg'] as num).toDouble(),
        totalAmount: (json['totalAmount'] as num).toDouble(),
        paidAmount: (json['paidAmount'] as num).toDouble(),
        paymentMode: json['paymentMode'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        isSynced: json['isSynced'] as bool? ?? false,
      );
}
