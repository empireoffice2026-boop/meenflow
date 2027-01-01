import 'lr_entry.dart';
import 'sale_invoice.dart';
import 'vehicle_consignment.dart';

enum HolderKind { salesperson, customer }

/// Empty fish boxes that came back from a customer or a salesperson.
class BoxMove {
  final String id;
  final String boxType;
  final int boxes;
  final HolderKind fromKind;

  /// A salesperson's user id, or a customer's name in lower case.
  final String from;
  final String fromName;

  /// The salesperson who picked them up, or empty for the company.
  final String to;
  final String createdBy;
  final DateTime createdAt;

  const BoxMove({
    required this.id,
    required this.boxType,
    required this.boxes,
    required this.fromKind,
    required this.from,
    required this.fromName,
    this.to = '',
    this.createdBy = '',
    required this.createdAt,
  });

  factory BoxMove.fromJson(Map<String, dynamic> json) => BoxMove(
        id: json['id'] as String,
        boxType: boxTypeOf(json),
        boxes: (json['boxes'] as num).toInt(),
        fromKind: HolderKind.values.byName(json['fromKind'] as String),
        from: json['from'] as String,
        fromName: json['fromName'] as String? ?? '',
        to: json['to'] as String? ?? '',
        createdBy: json['createdBy'] as String? ?? '',
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

/// Boxes of one type that one person has now.
class BoxHolding {
  final HolderKind kind;
  final String key;
  final String name;
  final String boxType;

  /// Still with fish in them: these come back with "Return Unsold".
  int full = 0;

  /// To be collected.
  int empty = 0;

  BoxHolding(this.kind, this.key, this.name, this.boxType);
}

/// Who has the boxes. They follow the fish: to the salesperson when it is
/// allocated, to the customer when the bill says they took them, and back
/// when somebody collects them.
List<BoxHolding> boxHoldings({
  required Iterable<BoxAllocation> allocations,
  required Iterable<SaleInvoice> invoices,
  required Iterable<BoxMove> moves,
  required String Function(String lotId) boxTypeOfLot,
  String Function(String uid)? sellerName,
}) {
  final result = <String, BoxHolding>{};
  BoxHolding at(HolderKind kind, String key, String name, String type) =>
      result.putIfAbsent('${kind.name}|$key|${type.toLowerCase()}',
          () => BoxHolding(kind, key, name, type));
  final sellerOf = <String, BoxAllocation>{};
  for (final a in allocations) {
    sellerOf[a.id] = a;
    at(HolderKind.salesperson, a.salespersonId, a.salespersonName,
        boxTypeOfLot(a.fishItemId))
      ..full += a.availableBoxes
      ..empty += a.soldBoxes;
  }
  for (final i in invoices) {
    if (i.boxesTaken <= 0) continue;
    final a = sellerOf[i.allocationId];
    if (a != null) {
      at(HolderKind.salesperson, a.salespersonId, a.salespersonName,
              boxTypeOfLot(a.fishItemId))
          .empty -= i.boxesTaken;
    }
    at(HolderKind.customer, i.customerName.trim().toLowerCase(),
            i.customerName.trim(), i.boxType)
        .empty += i.boxesTaken;
  }
  for (final m in moves) {
    at(m.fromKind, m.from, m.fromName, m.boxType).empty -= m.boxes;
    if (m.to.isNotEmpty) {
      at(HolderKind.salesperson, m.to, sellerName?.call(m.to) ?? m.to,
              m.boxType)
          .empty += m.boxes;
    }
  }
  return result.values.where((h) => h.empty > 0 || h.full > 0).toList()
    ..sort((a, b) => b.empty != a.empty
        ? b.empty.compareTo(a.empty)
        : a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}
