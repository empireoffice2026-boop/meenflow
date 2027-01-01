import 'package:intl/intl.dart';

import 'vehicle_consignment.dart';

/// Weights, rates and percents: 22 stays "22", 22.5 stays "22.5". Nothing a
/// person typed is rounded away.
String formatNumber(double n) => n == n.roundToDouble()
    ? n.toStringAsFixed(0)
    : n.toStringAsFixed(3).replaceFirst(RegExp(r'0+$'), '');

/// What the fish is packed in. Others can be typed.
const defaultBoxType = 'Crate';
const commonBoxTypes = [defaultBoxType, 'Thermocol'];

String boxTypeOf(Map<String, dynamic> json) {
  final type = (json['boxType'] as String? ?? '').trim();
  return type.isEmpty ? defaultBoxType : type;
}

/// Name of one separately tracked lot, e.g. "Neymeen 22kg • LR-1001 • 31 Dec".
/// The fish in Masters is only the base name and is never changed by a lot.
String lotName({
  required String fish,
  required double kgPerBox,
  required String source,
  required DateTime date,
  String boxType = defaultBoxType,
}) =>
    [
      '${fish.trim()} ${formatNumber(kgPerBox)}kg'
          '${boxType == defaultBoxType ? '' : ' $boxType'}',
      if (source.trim().isNotEmpty) source.trim(),
      DateFormat('d MMM').format(date),
    ].join(' • ');

class LrLine {
  /// Becomes the lot's id once the LR is received.
  final String id;
  final String fish;
  final int boxes;
  final double kgPerBox;
  final String boxType;

  const LrLine({
    this.id = '',
    required this.fish,
    required this.boxes,
    required this.kgPerBox,
    this.boxType = defaultBoxType,
  });

  LrLine copyWith({String? id, int? boxes}) => LrLine(
        id: id ?? this.id,
        fish: fish,
        boxes: boxes ?? this.boxes,
        kgPerBox: kgPerBox,
        boxType: boxType,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'fish': fish,
        'boxes': boxes,
        'kgPerBox': kgPerBox,
        'boxType': boxType,
      };

  factory LrLine.fromJson(Map<String, dynamic> json) => LrLine(
        id: json['id'] as String,
        fish: json['fish'] as String,
        boxes: (json['boxes'] as num).toInt(),
        kgPerBox: (json['kgPerBox'] as num).toDouble(),
        boxType: boxTypeOf(json),
      );
}

/// What a supplier says is on the way. It is not stock until intake has
/// received it.
class LrEntry {
  /// Also the id of the consignment made at intake, so that one LR can be
  /// received only once.
  final String id;
  final String lrNumber;
  final String vehicleNumber;
  final String originLocation;
  final String supplierName;
  final SettlementType settlementType;
  final double commissionPercent;
  final DateTime lrDate;
  final List<LrLine> lines;

  const LrEntry({
    this.id = '',
    required this.lrNumber,
    this.vehicleNumber = '',
    required this.originLocation,
    required this.supplierName,
    required this.settlementType,
    this.commissionPercent = 0,
    required this.lrDate,
    required this.lines,
  });

  int get totalBoxes => lines.fold(0, (sum, l) => sum + l.boxes);

  Map<String, dynamic> toJson() => {
        'lrNumber': lrNumber.trim(),
        'vehicleNumber': vehicleNumber.trim(),
        'originLocation': originLocation.trim(),
        'supplierName': supplierName.trim(),
        'settlementType': settlementType.name,
        'commissionPercent':
            settlementType == SettlementType.commission ? commissionPercent : 0,
        'lrDate': lrDate.toIso8601String(),
        'lines': lines.map((l) => l.toJson()).toList(),
      };

  factory LrEntry.fromJson(Map<String, dynamic> json) => LrEntry(
        id: json['id'] as String,
        lrNumber: json['lrNumber'] as String,
        vehicleNumber: json['vehicleNumber'] as String? ?? '',
        originLocation: json['originLocation'] as String,
        supplierName: json['supplierName'] as String,
        settlementType:
            SettlementType.values.byName(json['settlementType'] as String),
        commissionPercent: (json['commissionPercent'] as num?)?.toDouble() ?? 0,
        lrDate: DateTime.parse(json['lrDate'] as String),
        lines: (json['lines'] as List)
            .map((l) => LrLine.fromJson((l as Map).cast()))
            .toList(),
      );
}

/// Boxes that belong to a supplier and have to go back to them.
class SupplierBoxes {
  final String id;
  final String code;
  final String supplierName;
  final String source; // LR or vehicle number
  final int boxes;
  final int returnedBoxes;
  final DateTime receivedAt;

  const SupplierBoxes({
    required this.id,
    required this.code,
    required this.supplierName,
    required this.source,
    required this.boxes,
    required this.returnedBoxes,
    required this.receivedAt,
  });

  int get pending => (boxes - returnedBoxes).clamp(0, boxes);

  factory SupplierBoxes.fromJson(Map<String, dynamic> json) => SupplierBoxes(
        id: json['id'] as String,
        code: json['code'] as String,
        supplierName: json['supplierName'] as String? ?? '',
        source: json['source'] as String? ?? '',
        boxes: (json['boxes'] as num).toInt(),
        returnedBoxes: (json['returnedBoxes'] as num?)?.toInt() ?? 0,
        receivedAt: DateTime.parse(json['receivedAt'] as String),
      );
}
