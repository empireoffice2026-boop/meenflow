import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../domain/entities/vehicle_consignment.dart';

class MarketOperationsService extends ChangeNotifier {
  static const _consignmentsKey = 'meenflow_consignments_v1';
  static const _allocationsKey = 'meenflow_allocations_v1';
  final Uuid _uuid = const Uuid();

  List<VehicleConsignment> _consignments = [];
  List<BoxAllocation> _allocations = [];

  List<VehicleConsignment> get consignments => List.unmodifiable(_consignments);
  List<BoxAllocation> get allocations => List.unmodifiable(_allocations);

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final cRaw = prefs.getString(_consignmentsKey);
    final aRaw = prefs.getString(_allocationsKey);

    if (cRaw != null) {
      _consignments = (jsonDecode(cRaw) as List)
          .map((e) => VehicleConsignment.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    if (aRaw != null) {
      _allocations = (jsonDecode(aRaw) as List)
          .map((e) => BoxAllocation.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    if (_consignments.isEmpty) {
      _seedDefaults();
      await _persist();
    }
    notifyListeners();
  }

  void _seedDefaults() {
    final now = DateTime.now();
    _consignments = [
      VehicleConsignment(
        id: 'veh-goa-01',
        vehicleNumber: 'GA-07-T-4421',
        originLocation: 'Goa',
        supplierName: 'Goa Marine Suppliers',
        settlementType: SettlementType.commission,
        commissionPercent: 6.0,
        acceptedAt: now.subtract(const Duration(hours: 4)),
        items: const [
          ConsignmentFishItem(
            id: 'item-goa-1',
            species: 'King Fish (Neymeen)',
            totalBoxes: 25,
            allocatedBoxes: 10,
            weightKg: 500,
            costPerKg: 520,
            bottomPricePerKg: 560,
          ),
          ConsignmentFishItem(
            id: 'item-goa-2',
            species: 'Indian Mackerel (Ayila)',
            totalBoxes: 40,
            allocatedBoxes: 15,
            weightKg: 800,
            costPerKg: 180,
            bottomPricePerKg: 210,
          ),
        ],
      ),
      VehicleConsignment(
        id: 'veh-ekm-01',
        vehicleNumber: 'KL-07-CX-8812',
        originLocation: 'Ernakulam',
        supplierName: 'Cochin Harbor Agents',
        settlementType: SettlementType.cash,
        commissionPercent: 0,
        acceptedAt: now.subtract(const Duration(hours: 2)),
        items: const [
          ConsignmentFishItem(
            id: 'item-ekm-1',
            species: 'Tiger Prawns',
            totalBoxes: 15,
            allocatedBoxes: 5,
            weightKg: 225,
            costPerKg: 700,
            bottomPricePerKg: 760,
          ),
        ],
      ),
    ];

    _allocations = [
      BoxAllocation(
        id: 'alloc-1',
        consignmentId: 'veh-goa-01',
        fishItemId: 'item-goa-1',
        vehicleNumber: 'GA-07-T-4421',
        originLocation: 'Goa',
        species: 'King Fish (Neymeen)',
        salespersonId: 'user-sales-1',
        salespersonName: 'Rashid (Sales)',
        allocatedBoxes: 10,
        bottomPricePerKg: 560,
        allocatedAt: now.subtract(const Duration(hours: 3)),
      ),
      BoxAllocation(
        id: 'alloc-2',
        consignmentId: 'veh-goa-01',
        fishItemId: 'item-goa-2',
        vehicleNumber: 'GA-07-T-4421',
        originLocation: 'Goa',
        species: 'Indian Mackerel (Ayila)',
        salespersonId: 'user-sales-2',
        salespersonName: 'Nizar (Sales)',
        allocatedBoxes: 15,
        bottomPricePerKg: 210,
        allocatedAt: now.subtract(const Duration(hours: 2)),
      ),
    ];
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_consignmentsKey,
        jsonEncode(_consignments.map((e) => e.toJson()).toList()));
    await prefs.setString(
        _allocationsKey, jsonEncode(_allocations.map((e) => e.toJson()).toList()));
  }

  Future<void> acceptVehicle({
    String lrNumber = '',
    required String vehicleNumber,
    required String originLocation,
    required String supplierName,
    required SettlementType settlementType,
    required double commissionPercent,
    required List<ConsignmentFishItem> items,
  }) async {
    final consignment = VehicleConsignment(
      id: _uuid.v4(),
      lrNumber: lrNumber.trim(),
      vehicleNumber: vehicleNumber.trim(),
      originLocation: originLocation.trim(),
      supplierName: supplierName.trim(),
      settlementType: settlementType,
      commissionPercent:
          settlementType == SettlementType.commission ? commissionPercent : 0,
      acceptedAt: DateTime.now(),
      items: items
          .map((i) => ConsignmentFishItem(
                id: _uuid.v4(),
                species: i.species,
                totalBoxes: i.totalBoxes,
                weightKg: i.weightKg,
                costPerKg: i.costPerKg,
                bottomPricePerKg: i.bottomPricePerKg,
              ))
          .toList(),
    );
    _consignments.insert(0, consignment);
    await _persist();
    notifyListeners();
  }

  Future<void> allocateBoxes({
    required String consignmentId,
    required String fishItemId,
    required String salespersonId,
    required String salespersonName,
    required int boxes,
  }) async {
    final cIndex = _consignments.indexWhere((c) => c.id == consignmentId);
    if (cIndex == -1) throw StateError('Vehicle consignment not found.');
    final c = _consignments[cIndex];
    final iIndex = c.items.indexWhere((i) => i.id == fishItemId);
    if (iIndex == -1) throw StateError('Fish item not found.');
    final item = c.items[iIndex];

    if (boxes <= 0 || boxes > item.remainingBoxes) {
      throw StateError('Only ${item.remainingBoxes} boxes available.');
    }

    final updatedItems = List<ConsignmentFishItem>.from(c.items);
    updatedItems[iIndex] =
        item.copyWith(allocatedBoxes: item.allocatedBoxes + boxes);
    _consignments[cIndex] = c.copyWith(items: updatedItems);

    _allocations.insert(
      0,
      BoxAllocation(
        id: _uuid.v4(),
        consignmentId: c.id,
        fishItemId: item.id,
        vehicleNumber: c.vehicleNumber,
        originLocation: c.originLocation,
        species: item.species,
        salespersonId: salespersonId,
        salespersonName: salespersonName,
        allocatedBoxes: boxes,
        bottomPricePerKg: item.bottomPricePerKg,
        allocatedAt: DateTime.now(),
      ),
    );
    await _persist();
    notifyListeners();
  }

  Future<void> updateBottomPrice({
    required String consignmentId,
    required String fishItemId,
    required double newBottomPrice,
  }) async {
    final cIndex = _consignments.indexWhere((c) => c.id == consignmentId);
    if (cIndex == -1) return;
    final c = _consignments[cIndex];
    final updatedItems = c.items
        .map((i) => i.id == fishItemId
            ? i.copyWith(bottomPricePerKg: newBottomPrice)
            : i)
        .toList();
    _consignments[cIndex] = c.copyWith(items: updatedItems);

    _allocations = _allocations
        .map((a) => a.fishItemId == fishItemId
            ? a.copyWith(bottomPricePerKg: newBottomPrice)
            : a)
        .toList();
    await _persist();
    notifyListeners();
  }

  /// End-of-day: Salesperson returns unsold boxes back to the company.
  Future<void> returnUnsoldBoxes(String allocationId) async {
    final aIndex = _allocations.indexWhere((a) => a.id == allocationId);
    if (aIndex == -1) return;
    final alloc = _allocations[aIndex];
    final unsold = alloc.availableBoxes;
    if (unsold <= 0) return;

    final cIndex =
        _consignments.indexWhere((c) => c.id == alloc.consignmentId);
    if (cIndex != -1) {
      final c = _consignments[cIndex];
      final updatedItems = c.items.map((i) {
        if (i.id == alloc.fishItemId) {
          return i.copyWith(
            allocatedBoxes: (i.allocatedBoxes - unsold).clamp(0, i.totalBoxes),
          );
        }
        return i;
      }).toList();
      _consignments[cIndex] = c.copyWith(items: updatedItems);
    }

    _allocations.removeAt(aIndex);
    await _persist();
    notifyListeners();
  }

  /// Deducts sold boxes from a salesperson's allocation when a bill is generated.
  Future<void> recordAllocatedSale(String allocationId, int boxesSold) async {
    if (boxesSold <= 0) return;
    final aIndex = _allocations.indexWhere((a) => a.id == allocationId);
    if (aIndex == -1) return;
    final alloc = _allocations[aIndex];
    final newSold = (alloc.soldBoxes + boxesSold).clamp(0, alloc.allocatedBoxes);
    _allocations[aIndex] = alloc.copyWith(soldBoxes: newSold);
    await _persist();
    notifyListeners();
  }
}
