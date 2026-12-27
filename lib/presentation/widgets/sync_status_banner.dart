import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/connectivity/connectivity_service.dart';
import '../../core/sync/sync_outbox.dart';

/// Subtle status bar that only appears when offline or actively syncing.
/// No manual offline/online toggle buttons.
class SyncStatusBanner extends StatelessWidget {
  const SyncStatusBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final isOnline = context.watch<ConnectivityService>().isOnline;
    final syncStatus = context.watch<SyncStatusNotifier>();

    if (isOnline && !syncStatus.isSyncing && syncStatus.pendingCount == 0) {
      return const SizedBox.shrink();
    }

    final bgColor =
        !isOnline ? Colors.amber.shade800 : Colors.blueGrey.shade700;
    final text = !isOnline
        ? 'No internet connection • Changes saved locally (${syncStatus.pendingCount} pending)'
        : 'Syncing ${syncStatus.pendingCount} pending updates...';

    return Container(
      width: double.infinity,
      color: bgColor,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          Icon(
            isOnline ? Icons.sync : Icons.cloud_off,
            color: Colors.white,
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w500,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
