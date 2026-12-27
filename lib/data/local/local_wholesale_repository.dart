import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../core/connectivity/connectivity_service.dart';
import '../../core/sync/sync_outbox.dart';
import '../../domain/entities/fish_lot.dart';
import '../../domain/entities/ledger_entry.dart';
import '../../domain/entities/sale_invoice.dart';
import '../../domain/repositories/wholesale_repository.dart';

class LocalWholesaleRepository extends ChangeNotifier
    implements WholesaleRepository {
  static const _lotsKey = 'meenflow_lots_v1';
  static const _invoicesKey = 'meenflow_invoices_v1';
  static const _ledgerKey = 'meenflow_ledger_v1';
  static const _outboxKey = 'meenflow_outbox_v1';

  final ConnectivityService _connectivity;
  final CloudSyncAdapter _cloudAdapter;
  final SyncStatusNotifier _syncStatus;
  final Uuid _uuid = const Uuid();

  SharedPreferences? _prefs;
  List<FishLot> _lots = [];
  List<SaleInvoice> _invoices = [];
  List<LedgerEntry> _ledgerEntries = [];
  List<SyncOutboxItem> _outbox = [];
  bool _syncInProgress = false;

  LocalWholesaleRepository({
    required ConnectivityService connectivity,
    required CloudSyncAdapter cloudAdapter,
    required SyncStatusNotifier syncStatus,
  })  : _connectivity = connectivity,
        _cloudAdapter = cloudAdapter,
        _syncStatus = syncStatus {
    _connectivity.addListener(_onConnectivityChanged);
  }

  @override
  List<FishLot> get lots => List.unmodifiable(_lots);

  @override
  List<SaleInvoice> get invoices => List.unmodifiable(_invoices);

  @override
  List<LedgerEntry> get ledgerEntries => List.unmodifiable(_ledgerEntries);

  @override
  Map<String, double> get customerBalances {
    final names = <String, String>{};
    final totals = <String, double>{};
    // Oldest first, so the name used on the original bill is the one shown.
    for (final e in _ledgerEntries.reversed) {
      if (e.partyType != LedgerPartyType.customer) continue;
      final key = e.partyName.trim().toLowerCase();
      names.putIfAbsent(key, () => e.partyName.trim());
      totals[key] = (totals[key] ?? 0) + e.debitAmount - e.creditAmount;
    }
    return {for (final k in totals.keys) names[k]!: totals[k]!};
  }

  @override
  String nextInvoiceNumber() {
    var maxNum = 1000;
    for (final inv in _invoices) {
      final m = RegExp(r'^MF-(\d+)$').firstMatch(inv.invoiceNumber);
      final v = int.tryParse(m?.group(1) ?? '') ?? 0;
      if (v > maxNum) maxNum = v;
    }
    return 'MF-${maxNum + 1}';
  }

  void _onConnectivityChanged() {
    if (_connectivity.isOnline && _outbox.isNotEmpty) {
      syncPending();
    }
  }

  @override
  Future<void> initialize() async {
    _prefs = await SharedPreferences.getInstance();
    _loadFromPrefs();
    if (_lots.isEmpty) {
      _seedInitialDemoData();
      await _persistAll();
    }
    _syncStatus.update(pendingCount: _outbox.length);
    if (_connectivity.isOnline && _outbox.isNotEmpty) {
      await syncPending();
    }
    notifyListeners();
  }

  void _loadFromPrefs() {
    final lotsRaw = _prefs?.getString(_lotsKey);
    if (lotsRaw != null) {
      _lots = (jsonDecode(lotsRaw) as List)
          .map((e) => FishLot.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    final invRaw = _prefs?.getString(_invoicesKey);
    if (invRaw != null) {
      _invoices = (jsonDecode(invRaw) as List)
          .map((e) => SaleInvoice.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    final ledgerRaw = _prefs?.getString(_ledgerKey);
    if (ledgerRaw != null) {
      _ledgerEntries = (jsonDecode(ledgerRaw) as List)
          .map((e) => LedgerEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    final outboxRaw = _prefs?.getString(_outboxKey);
    if (outboxRaw != null) {
      _outbox = (jsonDecode(outboxRaw) as List)
          .map((e) => SyncOutboxItem.fromJson(e as Map<String, dynamic>))
          .toList();
    }
  }

  void _seedInitialDemoData() {
    final now = DateTime.now();
    _lots = [
      FishLot(
        id: _uuid.v4(),
        tenantId: 'demo-harbor-01',
        species: 'Seer Fish (Neymeen)',
        grade: 'A - Export',
        supplierOrBoat: 'Boat Al-Ameen #14',
        crateCount: 18,
        netWeightKg: 360.0,
        availableWeightKg: 280.0,
        costPerKg: 540.0,
        intakeDate: now.subtract(const Duration(hours: 5)),
        isSynced: true,
      ),
      FishLot(
        id: _uuid.v4(),
        tenantId: 'demo-harbor-01',
        species: 'Indian Mackerel (Ayila)',
        grade: 'A',
        supplierOrBoat: 'Harbor Auction Lot #08',
        crateCount: 30,
        netWeightKg: 600.0,
        availableWeightKg: 450.0,
        costPerKg: 190.0,
        intakeDate: now.subtract(const Duration(hours: 3)),
        isSynced: true,
      ),
      FishLot(
        id: _uuid.v4(),
        tenantId: 'demo-harbor-01',
        species: 'Tiger Prawns',
        grade: 'Export',
        supplierOrBoat: 'Coastal Trawler #03',
        crateCount: 10,
        netWeightKg: 150.0,
        availableWeightKg: 150.0,
        costPerKg: 720.0,
        intakeDate: now.subtract(const Duration(hours: 1)),
        isSynced: true,
      ),
    ];
  }

  Future<void> _persistAll() async {
    await _prefs?.setString(
        _lotsKey, jsonEncode(_lots.map((e) => e.toJson()).toList()));
    await _prefs?.setString(
        _invoicesKey, jsonEncode(_invoices.map((e) => e.toJson()).toList()));
    await _prefs?.setString(
        _ledgerKey, jsonEncode(_ledgerEntries.map((e) => e.toJson()).toList()));
    await _prefs?.setString(
        _outboxKey, jsonEncode(_outbox.map((e) => e.toJson()).toList()));
  }

  void _enqueue(
      SyncEntityType type, SyncAction action, Map<String, dynamic> data) {
    _outbox.add(
      SyncOutboxItem(
        id: _uuid.v4(),
        tenantId: (data['tenantId'] as String?) ?? 'demo-harbor-01',
        entityType: type,
        action: action,
        payloadJson: jsonEncode(data),
        createdAt: DateTime.now(),
      ),
    );
    _syncStatus.update(pendingCount: _outbox.length);
  }

  @override
  Future<void> addFishLot(FishLot lot) async {
    _lots.insert(0, lot);
    _enqueue(SyncEntityType.fishLot, SyncAction.create, lot.toJson());
    await _persistAll();
    notifyListeners();
    if (_connectivity.isOnline) {
      await syncPending();
    }
  }

  @override
  Future<void> recordSale(
    SaleInvoice invoice, {
    bool fromAllocation = false,
  }) async {
    if (!fromAllocation) {
      final lotIndex = _lots.indexWhere((l) => l.id == invoice.lotId);
      if (lotIndex == -1) {
        throw StateError('Selected fish lot not found.');
      }
      final lot = _lots[lotIndex];
      if (invoice.weightKg > lot.availableWeightKg) {
        throw StateError(
            'Insufficient stock: ${lot.availableWeightKg.toStringAsFixed(1)} kg available.');
      }

      _lots[lotIndex] = lot.copyWith(
        availableWeightKg: lot.availableWeightKg - invoice.weightKg,
        crateCount:
            (lot.crateCount - invoice.cratesIssued).clamp(0, lot.crateCount),
      );
    }
    _invoices.insert(0, invoice);
    _enqueue(SyncEntityType.saleInvoice, SyncAction.create, invoice.toJson());

    if (invoice.balanceDue > 0) {
      final entry = LedgerEntry(
        id: _uuid.v4(),
        tenantId: invoice.tenantId,
        partyName: invoice.customerName,
        partyType: LedgerPartyType.customer,
        debitAmount: invoice.balanceDue,
        creditAmount: 0,
        note: 'Credit balance for ${invoice.invoiceNumber}',
        createdAt: DateTime.now(),
      );
      _ledgerEntries.insert(0, entry);
      _enqueue(SyncEntityType.ledgerEntry, SyncAction.create, entry.toJson());
    }

    await _persistAll();
    notifyListeners();
    if (_connectivity.isOnline) {
      await syncPending();
    }
  }

  @override
  Future<void> addLedgerPayment({
    required String tenantId,
    required String partyName,
    required LedgerPartyType partyType,
    required double amount,
    required String note,
  }) async {
    final entry = LedgerEntry(
      id: _uuid.v4(),
      tenantId: tenantId,
      partyName: partyName,
      partyType: partyType,
      debitAmount: 0,
      creditAmount: amount,
      note: note,
      createdAt: DateTime.now(),
    );
    _ledgerEntries.insert(0, entry);
    _enqueue(SyncEntityType.ledgerEntry, SyncAction.create, entry.toJson());
    await _persistAll();
    notifyListeners();
    if (_connectivity.isOnline) {
      await syncPending();
    }
  }

  @override
  Future<void> syncPending() async {
    if (_syncInProgress || !_connectivity.isOnline || _outbox.isEmpty) return;

    _syncInProgress = true;
    _syncStatus.update(isSyncing: true, lastSyncError: null);
    try {
      // Each item is tried once per run. Items queued while a push is awaiting
      // stay in _outbox and are picked up before the loop ends.
      final attempted = <String>{};
      while (_connectivity.isOnline) {
        final item =
            _outbox.where((i) => !attempted.contains(i.id)).firstOrNull;
        if (item == null) break;
        attempted.add(item.id);
        try {
          await _cloudAdapter.pushOutboxItem(item);
          _outbox.removeWhere((i) => i.id == item.id);
        } catch (e) {
          final idx = _outbox.indexWhere((i) => i.id == item.id);
          if (idx != -1) {
            _outbox[idx] = item.copyWith(
              retryCount: item.retryCount + 1,
              lastError: e.toString(),
            );
          }
        }
      }

      if (_outbox.isEmpty) {
        _lots = _lots.map((e) => e.copyWith(isSynced: true)).toList();
        _invoices = _invoices.map((e) => e.copyWith(isSynced: true)).toList();
        _ledgerEntries =
            _ledgerEntries.map((e) => e.copyWith(isSynced: true)).toList();
      }
      await _persistAll();
    } finally {
      _syncInProgress = false;
      _syncStatus.update(
        pendingCount: _outbox.length,
        isSyncing: false,
        lastSyncedAt: _outbox.isEmpty ? DateTime.now() : null,
        lastSyncError: _outbox.isNotEmpty ? _outbox.last.lastError : null,
      );
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _connectivity.removeListener(_onConnectivityChanged);
    super.dispose();
  }
}
