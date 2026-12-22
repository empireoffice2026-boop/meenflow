class FishLot {
  final String id;
  final String tenantId;
  final String species;
  final String grade; // e.g. 'A', 'B', 'Export'
  final String supplierOrBoat;
  final int crateCount;
  final double netWeightKg;
  final double availableWeightKg;
  final double costPerKg;
  final DateTime intakeDate;
  final bool isSynced;

  const FishLot({
    required this.id,
    required this.tenantId,
    required this.species,
    required this.grade,
    required this.supplierOrBoat,
    required this.crateCount,
    required this.netWeightKg,
    required this.availableWeightKg,
    required this.costPerKg,
    required this.intakeDate,
    this.isSynced = false,
  });

  FishLot copyWith({
    double? availableWeightKg,
    int? crateCount,
    bool? isSynced,
  }) {
    return FishLot(
      id: id,
      tenantId: tenantId,
      species: species,
      grade: grade,
      supplierOrBoat: supplierOrBoat,
      crateCount: crateCount ?? this.crateCount,
      netWeightKg: netWeightKg,
      availableWeightKg: availableWeightKg ?? this.availableWeightKg,
      costPerKg: costPerKg,
      intakeDate: intakeDate,
      isSynced: isSynced ?? this.isSynced,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'tenantId': tenantId,
        'species': species,
        'grade': grade,
        'supplierOrBoat': supplierOrBoat,
        'crateCount': crateCount,
        'netWeightKg': netWeightKg,
        'availableWeightKg': availableWeightKg,
        'costPerKg': costPerKg,
        'intakeDate': intakeDate.toIso8601String(),
        'isSynced': isSynced,
      };

  factory FishLot.fromJson(Map<String, dynamic> json) => FishLot(
        id: json['id'] as String,
        tenantId: json['tenantId'] as String,
        species: json['species'] as String,
        grade: json['grade'] as String,
        supplierOrBoat: json['supplierOrBoat'] as String,
        crateCount: (json['crateCount'] as num).toInt(),
        netWeightKg: (json['netWeightKg'] as num).toDouble(),
        availableWeightKg: (json['availableWeightKg'] as num).toDouble(),
        costPerKg: (json['costPerKg'] as num).toDouble(),
        intakeDate: DateTime.parse(json['intakeDate'] as String),
        isSynced: json['isSynced'] as bool? ?? false,
      );
}
