import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloud/write_queue.dart';
import '../../core/connectivity/connectivity_service.dart';
import '../../core/market/billing_service.dart';
import '../../core/theme/app_theme.dart';
import 'ui_kit.dart';

/// Subtle status bar that only appears when offline, sending, or when the
/// server refused something a person must look at.
class SyncStatusBanner extends StatelessWidget {
  const SyncStatusBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final isOnline = context.watch<ConnectivityService>().isOnline;
    final queue = context.watch<WriteQueue>();
    final refused = queue.refused.length;
    final pending = queue.pendingCount;

    return Column(
      children: [
        if (refused > 0)
          _bar(
            color: AppTheme.dueText,
            icon: Icons.error_outline,
            text: '$refused not accepted • Tap to review',
            onTap: () => showDialog<void>(
              context: context,
              builder: (_) => const _RefusedDialog(),
            ),
          ),
        if (queue.lastError != null)
          _bar(
            color: AppTheme.dueText,
            icon: Icons.undo,
            text: '${queue.lastError} • Tap to close',
            onTap: queue.clearLastError,
          ),
        if (!isOnline)
          _bar(
            color: const Color(0xFF8A5A00),
            icon: Icons.cloud_off,
            text: pending == 0
                ? 'No internet connection'
                : 'No internet connection • $pending saved on this device',
          )
        else if (pending > 0)
          _bar(
            color: AppTheme.deepTeal,
            icon: Icons.sync,
            text: 'Sending ${counted(pending, 'update')}...',
          ),
      ],
    );
  }

  Widget _bar({
    required Color color,
    required IconData icon,
    required String text,
    VoidCallback? onTap,
  }) =>
      Material(
        color: color,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                Icon(icon, color: Colors.white, size: 16),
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
          ),
        ),
      );
}

class _RefusedDialog extends StatefulWidget {
  const _RefusedDialog();

  @override
  State<_RefusedDialog> createState() => _RefusedDialogState();
}

class _RefusedDialogState extends State<_RefusedDialog> {
  String? _message;
  bool _busy = false;

  Future<void> _retry(UnsentRecord record) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await context.read<BillingService>().retry(record);
    } catch (_) {
      _message = 'Could not reach the server. Try again with internet.';
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _discard(UnsentRecord record) async {
    final queue = context.read<WriteQueue>();
    final sure = await confirm(context,
        title: 'Delete this record?',
        text: '${record.title}\n\nIt was never saved for the company '
            'and cannot be brought back.',
        yes: 'Delete',
        no: 'Keep');
    if (sure) await queue.discard(record);
  }

  @override
  Widget build(BuildContext context) {
    final refused = context.watch<WriteQueue>().refused;
    return AlertDialog(
      title: const Text('Not accepted'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (refused.isEmpty) const Text('Nothing left to review.'),
            for (final r in refused) ...[
              Text(r.title,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              Text(r.error ?? ''),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                      onPressed: _busy ? null : () => _retry(r),
                      child: const Text('Send again')),
                  TextButton(
                      onPressed: _busy ? null : () => _discard(r),
                      child: const Text('Delete')),
                ],
              ),
              const SizedBox(height: 8),
            ],
            if (_message != null)
              Text(_message!, style: const TextStyle(color: AppTheme.dueText)),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close')),
      ],
    );
  }
}
