import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/connectivity/connectivity_service.dart';
import '../../core/sync/sync_outbox.dart';
import '../../data/local/local_wholesale_repository.dart';

class SyncStatusBanner extends StatelessWidget {
  const SyncStatusBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final connectivity = context.watch<ConnectivityService>();
    final syncStatus = context.watch<SyncStatusNotifier>();
    final repo = context.read<LocalWholesaleRepository>();

    final isOnline = connectivity.isOnline;
    final bgColor = !isOnline
        ? Colors.amber.shade800
        : (syncStatus.pendingCount > 0
            ? Colors.blue.shade700
            : Colors.teal.shade700);

    return Container(
      width: double.infinity,
      color: bgColor,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 6,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isOnline ? Icons.cloud_done : Icons.cloud_off,
                color: Colors.white,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                isOnline
                    ? (syncStatus.isSyncing
                        ? 'Syncing ${syncStatus.pendingCount} items...'
                        : 'Online • ${syncStatus.pendingCount} pending sync')
                    : 'Offline Mode • Changes saved locally (${syncStatus.pendingCount} queued)',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isOnline && syncStatus.pendingCount > 0 && !syncStatus.isSyncing)
                TextButton.icon(
                  onPressed: () => repo.syncPending(),
                  icon: const Icon(Icons.sync, color: Colors.white, size: 16),
                  label: const Text('Sync Now',
                      style: TextStyle(color: Colors.white)),
                ),
              TextButton.icon(
                onPressed: () => connectivity.toggleSimulateOffline(),
                icon: Icon(
                  connectivity.isSimulatingOffline
                      ? Icons.wifi
                      : Icons.wifi_off,
                  color: Colors.white,
                  size: 16,
                ),
                label: Text(
                  connectivity.isSimulatingOffline
                      ? 'Go Online'
                      : 'Simulate Offline',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
