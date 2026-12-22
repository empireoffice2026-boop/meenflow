import 'dart:convert';
import '../../core/sync/sync_outbox.dart';

/// Phase 1 Firebase Firestore implementation of [CloudSyncAdapter].
///
/// To activate:
/// 1. Run `flutter pub add firebase_core firebase_auth cloud_firestore`
/// 2. Run `flutterfire configure` to generate `firebase_options.dart`
/// 3. Initialize Firebase in `main.dart` and replace `SimulatedCloudSyncAdapter()`
///    with `FirebaseSyncAdapter()`.
class FirebaseSyncAdapter implements CloudSyncAdapter {
  @override
  Future<void> pushOutboxItem(SyncOutboxItem item) async {
    final payload = jsonDecode(item.payloadJson) as Map<String, dynamic>;
    final collectionName = switch (item.entityType) {
      SyncEntityType.fishLot => 'fish_lots',
      SyncEntityType.saleInvoice => 'sale_invoices',
      SyncEntityType.ledgerEntry => 'ledger_entries',
    };

    // Tenant-isolated Firestore path:
    // tenants/{tenantId}/{collectionName}/{entityId}
    final docId = payload['id'] as String? ?? item.id;
    final path = 'tenants/${item.tenantId}/$collectionName/$docId';

    // Replace with:
    // await FirebaseFirestore.instance.doc(path).set(payload, SetOptions(merge: true));
    throw UnimplementedError(
      'Firebase not yet configured. Target path ready: $path',
    );
  }
}
