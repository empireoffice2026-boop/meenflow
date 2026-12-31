import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/auth/current_access.dart';
import '../../core/auth/user_directory_service.dart';
import '../../core/cloud/write_queue.dart';
import '../../core/export/company_export.dart';
import '../../core/export/save_file.dart';
import '../../core/market/billing_service.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/role_user.dart';

/// Lets the owner keep their own copy of bills and balances.
class ExportDataCard extends StatefulWidget {
  const ExportDataCard({super.key});

  @visibleForTesting
  static Future<void> Function(String name, String text) save = saveTextFile;

  @override
  State<ExportDataCard> createState() => _ExportDataCardState();
}

class _ExportDataCardState extends State<ExportDataCard> {
  ExportKind? _running;

  Future<void> _export(ExportKind kind) async {
    if (_running != null) return;
    if (context.readAccess().user?.roleId != AppRole.ownerId) return;
    final dir = context.read<UserDirectoryService>();
    final queue = context.read<WriteQueue>();
    final store = context.read<BillingService>().store;
    final messenger = ScaffoldMessenger.of(context);
    final names = {for (final u in dir.users) u.id: u.name};
    setState(() => _running = kind);
    try {
      final file =
          await CompanyExport(store, staffName: (uid) => names[uid] ?? uid)
              .build(kind)
              .timeout(const Duration(seconds: 60));
      if (file.rows == 0) {
        messenger.showSnackBar(
            SnackBar(content: Text('${kind.label}: nothing to export yet.')));
        return;
      }
      await ExportDataCard.save(file.name, file.csv);
      final unsent = queue.pendingCount + queue.refused.length;
      messenger.showSnackBar(SnackBar(
        content: Text([
          '${kind.label}: ${file.rows} rows exported.',
          if (unsent > 0)
            '$unsent changes on this device are not saved yet, so they are '
                'not in the file.',
        ].join(' ')),
      ));
    } catch (e) {
      debugPrint('Export failed: $e');
      messenger.showSnackBar(const SnackBar(
        content: Text('Could not export. Check internet and try again.'),
        backgroundColor: Colors.red,
      ));
    } finally {
      if (mounted) setState(() => _running = null);
    }
  }

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Export Data',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              const Text(
                'Download your own copy for Excel or Google Sheets. '
                'Needs internet.',
                style: TextStyle(color: AppTheme.textMuted),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final kind in ExportKind.values)
                    OutlinedButton.icon(
                      onPressed: _running == null ? () => _export(kind) : null,
                      icon: _running == kind
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.download),
                      label: Text(kind.label),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
}
