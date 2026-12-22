import 'package:flutter_test/flutter_test.dart';
import 'package:meenflow/core/connectivity/connectivity_service.dart';
import 'package:meenflow/core/sync/sync_outbox.dart';
import 'package:meenflow/data/local/local_wholesale_repository.dart';
import 'package:meenflow/domain/entities/fish_lot.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Offline-first repository queues writes when offline and syncs online',
      () async {
    SharedPreferences.setMockInitialValues({});
    final connectivity = ConnectivityService();
    connectivity.toggleSimulateOffline(); // Start offline
    final syncStatus = SyncStatusNotifier();
    final repo = LocalWholesaleRepository(
      connectivity: connectivity,
      cloudAdapter: SimulatedCloudSyncAdapter(),
      syncStatus: syncStatus,
    );

    await repo.initialize();
    final initialCount = repo.lots.length;

    await repo.addFishLot(
      FishLot(
        id: 'lot-test-1',
        tenantId: 'demo-harbor-01',
        species: 'Pomfret',
        grade: 'A',
        supplierOrBoat: 'Boat Test',
        crateCount: 5,
        netWeightKg: 100,
        availableWeightKg: 100,
        costPerKg: 400,
        intakeDate: DateTime.now(),
      ),
    );

    expect(repo.lots.length, initialCount + 1);
    expect(syncStatus.pendingCount, 1);

    // Reconnect and verify auto-sync clears outbox
    connectivity.toggleSimulateOffline();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(syncStatus.pendingCount, 0);
  });
}
