import 'package:uuid/uuid.dart';

import '../../domain/entities/lr_entry.dart';
import '../../domain/entities/sale_invoice.dart';
import '../../domain/entities/vehicle_consignment.dart';
import '../cloud/cloud_backend.dart';
import '../cloud/cloud_service.dart';
import '../cloud/write_queue.dart';

class MarketOperationsService extends CloudService {
  static const _lrsCol = 'lrs';
  static const _supplierBoxesCol = 'supplierBoxes';
  static const _consignmentsCol = 'consignments';
  static const _allocationsCol = 'allocations';
  static const _costsCol = 'itemCosts';
  final Uuid _uuid = const Uuid();

  List<Map<String, dynamic>> _consignmentRecords = [];
  List<Map<String, dynamic>> _allocationRecords = [];
  Map<String, double> _costs = {};
  bool _canSeeCosts = false;

  List<LrEntry> _lrs = [];
  List<VehicleConsignment> _consignments = [];
  List<BoxAllocation> _allocations = [];
  Map<String, ConsignmentFishItem> _lots = {};

  MarketOperationsService(super.queue);

  /// Every LR entered, newest first.
  List<LrEntry> get lrs => List.unmodifiable(_lrs);

  /// LRs that intake has not received yet.
  List<LrEntry> get pendingLrs =>
      _lrs.where((l) => consignmentById(l.id) == null).toList();

  VehicleConsignment? consignmentById(String id) =>
      _consignments.where((c) => c.id == id).firstOrNull;

  /// Newest first.
  List<VehicleConsignment> get consignments => List.unmodifiable(_consignments);
  List<BoxAllocation> get allocations => List.unmodifiable(_allocations);

  @override
  void startWatching() {
    watchList(
        _lrsCol,
        (r) => _lrs = parseAll(r, LrEntry.fromJson)
          ..sort((a, b) {
            final byDate = b.lrDate.compareTo(a.lrDate);
            return byDate != 0 ? byDate : b.lrNumber.compareTo(a.lrNumber);
          }));
    watchList(_consignmentsCol, (r) {
      _consignmentRecords = r;
      _rebuild();
    });
    watchList(_allocationsCol, (r) {
      _allocationRecords = r;
      _rebuild();
    });
    if (_canSeeCosts) _watchCosts();
  }

  /// Purchase cost is only readable for some roles.
  void setCostAccess(bool allowed) {
    if (!isAttached || allowed == _canSeeCosts) return;
    _canSeeCosts = allowed;
    if (allowed) {
      _watchCosts();
    } else {
      stopWatching(_costsCol);
      _costs = {};
      _rebuild();
      notifyListeners();
    }
  }

  void _watchCosts() => watchList(_costsCol, (r) {
        _costs = {
          for (final c in r)
            c['id'] as String: (c['costPerKg'] as num).toDouble(),
        };
        _rebuild();
      });

  @override
  void clear() {
    _lrs = [];
    _consignmentRecords = [];
    _allocationRecords = [];
    _costs = {};
    _canSeeCosts = false;
    _consignments = [];
    _allocations = [];
    _lots = {};
  }

  void _rebuild() {
    final bottoms = <String, double>{};
    final sorted = [..._consignmentRecords]..sort((a, b) {
        final byDate = '${b['acceptedAt']}'.compareTo('${a['acceptedAt']}');
        return byDate != 0
            ? byDate
            : '${b['createdAt']}'.compareTo('${a['createdAt']}');
      });
    _consignments = parseAll(sorted, (r) {
      final allocated = r['allocated'] as Map;
      final bottom = r['bottom'] as Map;
      return VehicleConsignment.fromJson({
        ...r,
        'items': (r['items'] as List).map((raw) {
          final id = (raw as Map)['id'] as String;
          bottoms[id] = (bottom[id] as num?)?.toDouble() ?? 0;
          return <String, dynamic>{
            ...raw,
            'allocatedBoxes': allocated[id],
            'bottomPricePerKg': bottoms[id],
            'costPerKg': _costs[id] ?? 0,
          };
        }).toList(),
      });
    });
    _lots = {
      for (final c in _consignments)
        for (final i in c.items) i.id: i,
    };
    _allocations = parseAll(
        _allocationRecords,
        (r) => BoxAllocation.fromJson({
              ...r,
              'bottomPricePerKg': bottoms[r['fishItemId']] ?? 0,
            })).where((a) => a.allocatedBoxes > 0).toList()
      ..sort((a, b) => b.allocatedAt.compareTo(a.allocatedAt));
  }

  String nextLrNumber() {
    final numbers = [
      ..._lrs.map((l) => l.lrNumber),
      ..._consignments.map((c) => c.lrNumber),
    ].map((n) =>
        int.tryParse(
            RegExp(r'^LR-(\d+)$').firstMatch(n.trim())?.group(1) ?? '') ??
        0);
    return 'LR-${numbers.fold(1000, (a, b) => a > b ? a : b) + 1}';
  }

  bool isLrNumberUsed(String number, {String exceptId = ''}) {
    final key = number.trim().toLowerCase();
    return _lrs.any((l) =>
            l.id != exceptId && l.lrNumber.trim().toLowerCase() == key) ||
        _consignments.any(
            (c) => c.id != exceptId && c.lrNumber.trim().toLowerCase() == key);
  }

  /// Saves a new LR, or a corrected one that is not received yet. This does
  /// not add any stock.
  Future<void> saveLr(LrEntry lr) async {
    if (lr.lines.isEmpty) throw StateError('Add at least one fish.');
    if (lr.id.isNotEmpty && consignmentById(lr.id) != null) {
      throw StateError('${lr.lrNumber} is already received.');
    }
    if (isLrNumberUsed(lr.lrNumber, exceptId: lr.id)) {
      throw StateError('${lr.lrNumber} is already used. Enter another LR No.');
    }
    final id = lr.id.isEmpty ? _uuid.v4() : lr.id;
    final opId = _uuid.v4();
    await queue.submit(UnsentRecord(
      opId: opId,
      kind: 'LR',
      title: 'LR entry ${lr.lrNumber.trim()}',
      collection: _lrsCol,
      id: id,
      writes: [
        RecordWrite.set(_lrsCol, id, {
          ...lr.toJson(),
          'opId': opId,
          'lines': [
            for (final l in lr.lines)
              l.copyWith(id: l.id.isEmpty ? _uuid.v4() : l.id).toJson(),
          ],
        }),
      ],
    ));
  }

  Future<void> deleteLr(String id) async {
    if (consignmentById(id) != null) return;
    queue.submitSimple([RecordWrite.delete(_lrsCol, id)]);
  }

  /// Turns an arrived vehicle into stock. With [lrId] it receives that LR;
  /// the server refuses it if another phone already did.
  Future<void> acceptVehicle({
    String? lrId,
    List<({String code, int boxes})> supplierBoxes = const [],
    String lrNumber = '',
    required String vehicleNumber,
    required String originLocation,
    required String supplierName,
    required SettlementType settlementType,
    required double commissionPercent,
    required List<ConsignmentFishItem> items,
    DateTime? acceptedAt,
  }) async {
    if (lrId != null && consignmentById(lrId) != null) {
      throw StateError('This LR is already received.');
    }
    final id = lrId ?? _uuid.v4();
    final opId = _uuid.v4();
    final now = DateTime.now();
    final saved = [
      for (final i in items) (id: i.id.isEmpty ? _uuid.v4() : i.id, item: i)
    ];
    final label = lrNumber.trim().isEmpty ? vehicleNumber : lrNumber;
    await queue.submit(UnsentRecord(
      opId: opId,
      kind: 'intake',
      title: 'Vehicle intake ${label.trim()}',
      collection: _consignmentsCol,
      id: id,
      writes: [
        RecordWrite.set(_consignmentsCol, id, {
          'opId': opId,
          'lrNumber': lrNumber.trim(),
          'vehicleNumber': vehicleNumber.trim(),
          'originLocation': originLocation.trim(),
          'supplierName': supplierName.trim(),
          'settlementType': settlementType.name,
          'commissionPercent': settlementType == SettlementType.commission
              ? commissionPercent
              : 0,
          'acceptedAt': (acceptedAt ?? now).toIso8601String(),
          'createdAt': now.toIso8601String(),
          'items': [
            for (final s in saved)
              {
                'id': s.id,
                'species': s.item.species,
                'fish': s.item.fish,
                'totalBoxes': s.item.totalBoxes,
                'kgPerBox': s.item.kgPerBox,
                'weightKg': s.item.weightKg,
                'boxType': s.item.boxType,
              },
          ],
          'totals': {for (final s in saved) s.id: s.item.totalBoxes},
          'allocated': {for (final s in saved) s.id: 0},
          'bottom': {for (final s in saved) s.id: s.item.bottomPricePerKg},
        }),
        for (final s in saved)
          if (s.item.costPerKg > 0)
            RecordWrite.set(_costsCol, s.id, {'costPerKg': s.item.costPerKg}),
        for (final b in supplierBoxes)
          RecordWrite.set(_supplierBoxesCol, _uuid.v4(), {
            'consignmentId': id,
            'code': b.code.trim(),
            'supplierName': supplierName.trim(),
            'source': label.trim(),
            'boxes': b.boxes,
            'returnedBoxes': 0,
            'receivedAt': now.toIso8601String(),
          }),
      ],
    ));
  }

  Future<void> allocateBoxes({
    required String consignmentId,
    required String fishItemId,
    required String salespersonId,
    required String salespersonName,
    required int boxes,
  }) async {
    final c = _consignments.where((c) => c.id == consignmentId).firstOrNull;
    if (c == null) throw StateError('Vehicle consignment not found.');
    final item = c.items.where((i) => i.id == fishItemId).firstOrNull;
    if (item == null) throw StateError('Fish item not found.');
    if (boxes <= 0 || boxes > item.remainingBoxes) {
      throw StateError('Only ${item.remainingBoxes} boxes available.');
    }
    final id = _uuid.v4();
    queue.submitSimple([
      RecordWrite.set(_allocationsCol, id, {
        'consignmentId': c.id,
        'fishItemId': item.id,
        'vehicleNumber': c.vehicleNumber,
        'originLocation': c.originLocation,
        'species': item.species,
        'salespersonId': salespersonId,
        'salespersonName': salespersonName,
        'allocatedBoxes': boxes,
        'soldBoxes': 0,
        'allocatedAt': DateTime.now().toIso8601String(),
      }),
      _moveStock(c.id, item.id, id, boxes),
    ]);
  }

  RecordWrite _moveStock(
          String consignmentId, String itemId, String allocationId, int by) =>
      RecordWrite.update(
        _consignmentsCol,
        consignmentId,
        {'lastAllocationId': allocationId},
        increments: {'allocated.$itemId': by},
      );

  Future<void> updateBottomPrice({
    required String consignmentId,
    required String fishItemId,
    required double newBottomPrice,
  }) async {
    queue.submitSimple([
      RecordWrite.update(_consignmentsCol, consignmentId,
          {'bottom.$fishItemId': newBottomPrice}),
    ]);
  }

  /// End-of-day: Salesperson returns unsold boxes back to the company. The
  /// sold part stays, so LR reports still show what was sold.
  Future<void> returnUnsoldBoxes(String allocationId) async {
    final alloc = _allocations.where((a) => a.id == allocationId).firstOrNull;
    if (alloc == null || alloc.availableBoxes <= 0) return;
    final unsold = alloc.availableBoxes;
    queue.submitSimple([
      RecordWrite.update(_allocationsCol, alloc.id, const {},
          increments: {'allocatedBoxes': -unsold}),
      _moveStock(alloc.consignmentId, alloc.fishItemId, alloc.id, -unsold),
    ]);
  }

  String boxTypeOfLot(String lotId) => _lots[lotId]?.boxType ?? defaultBoxType;

  /// The usual box types and every other one typed before.
  List<String> get boxTypes => {
        ...commonBoxTypes,
        for (final l in _lrs)
          for (final i in l.lines) i.boxType,
        for (final i in _lots.values) i.boxType,
      }.toList();

  /// The lot a bill or an allocation came from.
  ConsignmentFishItem? lotById(String id) => _lots[id];

  /// Something already recorded uses this fish, supplier or origin.
  bool usesFish(String name) =>
      _lrs.any((l) => l.lines.any((i) => _same(i.fish, name))) ||
      _lots.values.any((i) => _same(i.fish.isEmpty ? i.species : i.fish, name));
  bool usesSupplier(String name) =>
      _lrs.any((l) => _same(l.supplierName, name)) ||
      _consignments.any((c) => _same(c.supplierName, name));
  bool usesOrigin(String name) =>
      _lrs.any((l) => _same(l.originLocation, name)) ||
      _consignments.any((c) => _same(c.originLocation, name));

  static bool _same(String a, String b) =>
      a.trim().toLowerCase() == b.trim().toLowerCase();

  /// Plain fish name for a bill, so reports can add its lots together.
  Map<String, String> get fishByLot => {
        for (final c in _consignments)
          for (final i in c.items)
            if (i.fish.isNotEmpty) i.id: i.fish,
      };

  /// Earnings from bills that can be traced to a consignment item.
  ///
  /// Commission consignments earn their commission %. Cash consignments earn
  /// the sale value minus cost. Bills with no known cost are only counted in
  /// [untracedBills], never guessed.
  ({double commission, double margin, int untracedBills}) earnings(
      Iterable<SaleInvoice> invoices) {
    final byItem = {
      for (final c in _consignments)
        for (final i in c.items) i.id: (consignment: c, item: i),
    };
    var commission = 0.0;
    var margin = 0.0;
    var untraced = 0;
    for (final inv in invoices) {
      final src = byItem[inv.lotId];
      if (src == null) {
        untraced++;
      } else if (src.consignment.settlementType == SettlementType.commission) {
        commission += inv.totalAmount * src.consignment.commissionPercent / 100;
      } else if (src.item.costPerKg > 0) {
        margin += inv.totalAmount - inv.weightKg * src.item.costPerKg;
      } else {
        untraced++;
      }
    }
    return (commission: commission, margin: margin, untracedBills: untraced);
  }
}
