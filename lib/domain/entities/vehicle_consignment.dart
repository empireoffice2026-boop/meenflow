import 'lr_entry.dart';

enum SettlementType { commission, cash }

class ConsignmentFishItem {
  final String id;

  /// Name of the lot. [fish] is the plain fish name behind it.
  final String species;
  final String fish;
  final int totalBoxes;
  final int allocatedBoxes;
  final double kgPerBox;
  final double weightKg;
  final double costPerKg;
  final double bottomPricePerKg;
  final String boxType;

  const ConsignmentFishItem({
    required this.id,
    required this.species,
    this.fish = '',
    required this.totalBoxes,
    this.allocatedBoxes = 0,
    this.kgPerBox = 20.0,
    required this.weightKg,
    required this.costPerKg,
    required this.bottomPricePerKg,
    this.boxType = defaultBoxType,
  });

  int get remainingBoxes => (totalBoxes - allocatedBoxes).clamp(0, totalBoxes);

  factory ConsignmentFishItem.fromJson(Map<String, dynamic> json) =>
      ConsignmentFishItem(
        id: json['id'] as String,
        species: json['species'] as String,
        fish: json['fish'] as String? ?? '',
        totalBoxes: (json['totalBoxes'] as num).toInt(),
        allocatedBoxes: (json['allocatedBoxes'] as num?)?.toInt() ?? 0,
        kgPerBox: (json['kgPerBox'] as num?)?.toDouble() ?? 20.0,
        weightKg: (json['weightKg'] as num).toDouble(),
        costPerKg: (json['costPerKg'] as num).toDouble(),
        boxType: boxTypeOf(json),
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

  /// "LR-1001 • KL-11 • Goa", leaving out what is not known.
  String get title => [lrLabel, vehicleNumber, originLocation]
      .where((s) => s.isNotEmpty)
      .join(' • ');

  int get boxesLeft => items.fold(0, (sum, i) => sum + i.remainingBoxes);
  int get boxesTotal => items.fold(0, (sum, i) => sum + i.totalBoxes);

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
