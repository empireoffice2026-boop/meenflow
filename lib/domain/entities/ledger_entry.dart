enum LedgerPartyType { customer, supplier }

class LedgerEntry {
  final String id;
  final String partyName;
  final LedgerPartyType partyType;
  final double debitAmount; // Owed to us (customer) or paid by us
  final double creditAmount; // Paid by customer or owed to supplier
  final String note;
  final DateTime createdAt;

  /// Who saved it. Written by the billing service.
  final String createdBy;

  const LedgerEntry({
    required this.id,
    required this.partyName,
    required this.partyType,
    required this.debitAmount,
    required this.creditAmount,
    required this.note,
    required this.createdAt,
    this.createdBy = '',
  });

  Map<String, dynamic> toJson() => {
        'partyName': partyName,
        'partyType': partyType.name,
        'debitAmount': debitAmount,
        'creditAmount': creditAmount,
        'note': note,
        'createdAt': createdAt.toIso8601String(),
      };

  factory LedgerEntry.fromJson(Map<String, dynamic> json) => LedgerEntry(
        id: json['id'] as String,
        partyName: json['partyName'] as String,
        partyType: LedgerPartyType.values.byName(json['partyType'] as String),
        debitAmount: (json['debitAmount'] as num).toDouble(),
        creditAmount: (json['creditAmount'] as num).toDouble(),
        note: json['note'] as String? ?? '',
        createdAt: DateTime.parse(json['createdAt'] as String),
        createdBy: json['createdBy'] as String? ?? '',
      );
}
