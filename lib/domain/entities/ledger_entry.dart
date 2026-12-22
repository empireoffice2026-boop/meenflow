enum LedgerPartyType { customer, supplier }

class LedgerEntry {
  final String id;
  final String tenantId;
  final String partyName;
  final LedgerPartyType partyType;
  final double debitAmount; // Owed to us (customer) or paid by us
  final double creditAmount; // Paid by customer or owed to supplier
  final String note;
  final DateTime createdAt;
  final bool isSynced;

  const LedgerEntry({
    required this.id,
    required this.tenantId,
    required this.partyName,
    required this.partyType,
    required this.debitAmount,
    required this.creditAmount,
    required this.note,
    required this.createdAt,
    this.isSynced = false,
  });

  LedgerEntry copyWith({bool? isSynced}) => LedgerEntry(
        id: id,
        tenantId: tenantId,
        partyName: partyName,
        partyType: partyType,
        debitAmount: debitAmount,
        creditAmount: creditAmount,
        note: note,
        createdAt: createdAt,
        isSynced: isSynced ?? this.isSynced,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'tenantId': tenantId,
        'partyName': partyName,
        'partyType': partyType.name,
        'debitAmount': debitAmount,
        'creditAmount': creditAmount,
        'note': note,
        'createdAt': createdAt.toIso8601String(),
        'isSynced': isSynced,
      };

  factory LedgerEntry.fromJson(Map<String, dynamic> json) => LedgerEntry(
        id: json['id'] as String,
        tenantId: json['tenantId'] as String,
        partyName: json['partyName'] as String,
        partyType: LedgerPartyType.values.byName(json['partyType'] as String),
        debitAmount: (json['debitAmount'] as num).toDouble(),
        creditAmount: (json['creditAmount'] as num).toDouble(),
        note: json['note'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        isSynced: json['isSynced'] as bool? ?? false,
      );
}
