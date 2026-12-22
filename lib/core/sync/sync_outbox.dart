import 'dart:convert';
import 'package:flutter/foundation.dart';

enum SyncEntityType { fishLot, saleInvoice, ledgerEntry }

enum SyncAction { create, update, delete }

class SyncOutboxItem {
  final String id;
  final String tenantId;
  final SyncEntityType entityType;
  final SyncAction action;
  final String payloadJson;
  final DateTime createdAt;
  final int retryCount;
  final String? lastError;

  const SyncOutboxItem({
    required this.id,
    required this.tenantId,
    required this.entityType,
    required this.action,
    required this.payloadJson,
    required this.createdAt,
    this.retryCount = 0,
    this.lastError,
  });

  SyncOutboxItem copyWith({int? retryCount, String? lastError}) {
    return SyncOutboxItem(
      id: id,
      tenantId: tenantId,
      entityType: entityType,
      action: action,
      payloadJson: payloadJson,
      createdAt: createdAt,
      retryCount: retryCount ?? this.retryCount,
      lastError: lastError ?? this.lastError,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'tenantId': tenantId,
        'entityType': entityType.name,
        'action': action.name,
        'payloadJson': payloadJson,
        'createdAt': createdAt.toIso8601String(),
        'retryCount': retryCount,
        'lastError': lastError,
      };

  factory SyncOutboxItem.fromJson(Map<String, dynamic> json) => SyncOutboxItem(
        id: json['id'] as String,
        tenantId: json['tenantId'] as String,
        entityType: SyncEntityType.values.byName(json['entityType'] as String),
        action: SyncAction.values.byName(json['action'] as String),
        payloadJson: json['payloadJson'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        retryCount: (json['retryCount'] as num?)?.toInt() ?? 0,
        lastError: json['lastError'] as String?,
      );
}

/// Cloud-agnostic sync adapter interface.
/// Phase 1: Implement with Firebase Firestore.
/// Phase 2: Swap to REST/GraphQL/Supabase/AWS without touching domain or UI.
abstract class CloudSyncAdapter {
  Future<void> pushOutboxItem(SyncOutboxItem item);
}

/// Default no-op/simulated cloud adapter for local-first operation before Firebase keys are wired.
class SimulatedCloudSyncAdapter implements CloudSyncAdapter {
  @override
  Future<void> pushOutboxItem(SyncOutboxItem item) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    debugPrint('[CloudSync] Synced ${item.entityType.name} (${item.id})');
  }
}

class SyncStatusNotifier extends ChangeNotifier {
  int _pendingCount = 0;
  bool _isSyncing = false;
  DateTime? _lastSyncedAt;
  String? _lastSyncError;

  int get pendingCount => _pendingCount;
  bool get isSyncing => _isSyncing;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  String? get lastSyncError => _lastSyncError;

  void update({
    int? pendingCount,
    bool? isSyncing,
    DateTime? lastSyncedAt,
    String? lastSyncError,
  }) {
    _pendingCount = pendingCount ?? _pendingCount;
    _isSyncing = isSyncing ?? _isSyncing;
    _lastSyncedAt = lastSyncedAt ?? _lastSyncedAt;
    _lastSyncError = lastSyncError;
    notifyListeners();
  }
}

String encodeJsonList(List<Map<String, dynamic>> items) => jsonEncode(items);
