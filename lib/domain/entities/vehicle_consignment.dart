enum SettlementType { commission, cash }

class ConsignmentFishItem {
  final String id;
  final String species;
  final int totalBoxes;
  final int allocatedBoxes;
  final double kgPerBox;
  final double weightKg;
  final double costPerKg;
  final double sellingPricePerKg;
  final double bottomPricePerKg;

  const ConsignmentFishItem({
    required this.id,
    required this.species,
    required this.totalBoxes,
    this.allocatedBoxes = 0,
    this.kgPerBox = 20.0,
    required this.weightKg,
    required this.costPerKg,
    this.sellingPricePerKg = 0,
    required this.bottomPricePerKg,
  });

  int get remainingBoxes => (totalBoxes - allocatedBoxes).clamp(0, totalBoxes);

  ConsignmentFishItem copyWith({
    int? allocatedBoxes,
    double? sellingPricePerKg,
    double? bottomPricePerKg,
  }) =>
      ConsignmentFishItem(
        id: id,
        species: species,
        totalBoxes: totalBoxes,
        allocatedBoxes: allocatedBoxes ?? this.allocatedBoxes,
        kgPerBox: kgPerBox,
        weightKg: weightKg,
        costPerKg: costPerKg,
        sellingPricePerKg: sellingPricePerKg ?? this.sellingPricePerKg,
        bottomPricePerKg: bottomPricePerKg ?? this.bottomPricePerKg,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'species': species,
        'totalBoxes': totalBoxes,
        'allocatedBoxes': allocatedBoxes,
        'kgPerBox': kgPerBox,
        'weightKg': weightKg,
        'costPerKg': costPerKg,
        'sellingPricePerKg': sellingPricePerKg,
        'bottomPricePerKg': bottomPricePerKg,
      };

  factory ConsignmentFishItem.fromJson(Map<String, dynamic> json) =>
      ConsignmentFishItem(
        id: json['id'] as String,
        species: json['species'] as String,
        totalBoxes: (json['totalBoxes'] as num).toInt(),
        allocatedBoxes: (json['allocatedBoxes'] as num?)?.toInt() ?? 0,
        kgPerBox: (json['kgPerBox'] as num?)?.toDouble() ?? 20.0,
        weightKg: (json['weightKg'] as num).toDouble(),
        costPerKg: (json['costPerKg'] as num).toDouble(),
        sellingPricePerKg: (json['sellingPricePerKg'] as num?)?.toDouble() ?? 0,
        bottomPricePerKg: (json['bottomPricePerKg'] as num).toDouble(),
      );
}

class VehicleConsignment {
  final String id;
  final String lrNumber;
  final String vehicleNumber;
  final String originLocation; // e.g. Goa, Ernakulam
  final String supplierName;
  final SettlementType settlementType;
  final double commissionPercent;
  final List<ConsignmentFishItem> items;
  final DateTime acceptedAt;

  const VehicleConsignment({
    required this.id,
    this.lrNumber = '',
    required this.vehicleNumber,
    required this.originLocation,
    required this.supplierName,
    required this.settlementType,
    this.commissionPercent = 0,
    required this.items,
    required this.acceptedAt,
  });

  /// LR number for display, without doubling the prefix ("LR LR-1001").
  String get lrLabel =>
      lrNumber.isEmpty || lrNumber.toUpperCase().startsWith('LR')
          ? lrNumber
          : 'LR $lrNumber';

  VehicleConsignment copyWith({List<ConsignmentFishItem>? items}) =>
      VehicleConsignment(
        id: id,
        lrNumber: lrNumber,
        vehicleNumber: vehicleNumber,
        originLocation: originLocation,
        supplierName: supplierName,
        settlementType: settlementType,
        commissionPercent: commissionPercent,
        items: items ?? this.items,
        acceptedAt: acceptedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'lrNumber': lrNumber,
        'vehicleNumber': vehicleNumber,
        'originLocation': originLocation,
        'supplierName': supplierName,
        'settlementType': settlementType.name,
        'commissionPercent': commissionPercent,
        'items': items.map((e) => e.toJson()).toList(),
        'acceptedAt': acceptedAt.toIso8601String(),
      };

  factory VehicleConsignment.fromJson(Map<String, dynamic> json) =>
      VehicleConsignment(
        id: json['id'] as String,
        lrNumber: json['lrNumber'] as String? ?? '',
        vehicleNumber: json['vehicleNumber'] as String,
        originLocation: json['originLocation'] as String,
        supplierName: json['supplierName'] as String,
        settlementType:
            SettlementType.values.byName(json['settlementType'] as String),
        commissionPercent: (json['commissionPercent'] as num?)?.toDouble() ?? 0,
        items: (json['items'] as List)
            .map((e) => ConsignmentFishItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        acceptedAt: DateTime.parse(json['acceptedAt'] as String),
      );
}

class BoxAllocation {
  final String id;
  final String consignmentId;
  final String fishItemId;
  final String vehicleNumber;
  final String originLocation;
  final String species;
  final String salespersonId;
  final String salespersonName;
  final int allocatedBoxes;
  final int soldBoxes;
  final double bottomPricePerKg;
  final DateTime allocatedAt;

  const BoxAllocation({
    required this.id,
    required this.consignmentId,
    required this.fishItemId,
    required this.vehicleNumber,
    required this.originLocation,
    required this.species,
    required this.salespersonId,
    required this.salespersonName,
    required this.allocatedBoxes,
    this.soldBoxes = 0,
    required this.bottomPricePerKg,
    required this.allocatedAt,
  });

  int get availableBoxes =>
      (allocatedBoxes - soldBoxes).clamp(0, allocatedBoxes);

  BoxAllocation copyWith({
    int? allocatedBoxes,
    int? soldBoxes,
    double? bottomPricePerKg,
  }) =>
      BoxAllocation(
        id: id,
        consignmentId: consignmentId,
        fishItemId: fishItemId,
        vehicleNumber: vehicleNumber,
        originLocation: originLocation,
        species: species,
        salespersonId: salespersonId,
        salespersonName: salespersonName,
        allocatedBoxes: allocatedBoxes ?? this.allocatedBoxes,
        soldBoxes: soldBoxes ?? this.soldBoxes,
        bottomPricePerKg: bottomPricePerKg ?? this.bottomPricePerKg,
        allocatedAt: allocatedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'consignmentId': consignmentId,
        'fishItemId': fishItemId,
        'vehicleNumber': vehicleNumber,
        'originLocation': originLocation,
        'species': species,
        'salespersonId': salespersonId,
        'salespersonName': salespersonName,
        'allocatedBoxes': allocatedBoxes,
        'soldBoxes': soldBoxes,
        'bottomPricePerKg': bottomPricePerKg,
        'allocatedAt': allocatedAt.toIso8601String(),
      };

  factory BoxAllocation.fromJson(Map<String, dynamic> json) => BoxAllocation(
        id: json['id'] as String,
        consignmentId: json['consignmentId'] as String,
        fishItemId: json['fishItemId'] as String,
        vehicleNumber: json['vehicleNumber'] as String,
        originLocation: json['originLocation'] as String,
        species: json['species'] as String,
        salespersonId: json['salespersonId'] as String,
        salespersonName: json['salespersonName'] as String,
        allocatedBoxes: (json['allocatedBoxes'] as num).toInt(),
        soldBoxes: (json['soldBoxes'] as num?)?.toInt() ?? 0,
        bottomPricePerKg: (json['bottomPricePerKg'] as num).toDouble(),
        allocatedAt: DateTime.parse(json['allocatedAt'] as String),
      );
}
