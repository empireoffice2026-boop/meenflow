import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/market/crate_service.dart';
import '../../core/theme/app_theme.dart';

class CratesScreen extends StatefulWidget {
  const CratesScreen({super.key});

  @override
  State<CratesScreen> createState() => _CratesScreenState();
}

class _CratesScreenState extends State<CratesScreen> {
  final _crateCountCtrl = TextEditingController();
  String _filter = 'All'; // 'All', 'Available', 'Dispatched'

  @override
  void dispose() {
    _crateCountCtrl.dispose();
    super.dispose();
  }

  void _showDispatchDialog(NumberedCrate crate) {
    final assignCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Dispatch ${crate.crateNumber}'),
        content: TextField(
          controller: assignCtrl,
          decoration:
              const InputDecoration(labelText: 'Salesperson / Customer Name'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (assignCtrl.text.trim().isEmpty) return;
              await context
                  .read<CrateService>()
                  .dispatchCrate(crate.id, assignCtrl.text);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Dispatch'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final crateSvc = context.watch<CrateService>();
    final available =
        crateSvc.crates.where((c) => c.status == CrateStatus.available).length;
    final dispatched = crateSvc.crates.length - available;
    final filteredCrates = crateSvc.crates.where((c) {
      if (_filter == 'Available') return c.status == CrateStatus.available;
      if (_filter == 'Dispatched') return c.status == CrateStatus.dispatched;
      return true;
    }).toList();

    return SizedBox.expand(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Numbered Crate Tracking',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: AppTheme.textDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Available: $available • Dispatched: $dispatched',
              style: const TextStyle(color: AppTheme.textMuted),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                FilterChip(
                  label: Text('All (${crateSvc.crates.length})'),
                  selected: _filter == 'All',
                  onSelected: (_) => setState(() => _filter = 'All'),
                ),
                FilterChip(
                  label: Text('Available ($available)'),
                  selected: _filter == 'Available',
                  onSelected: (_) => setState(() => _filter = 'Available'),
                ),
                FilterChip(
                  label: Text('Dispatched ($dispatched)'),
                  selected: _filter == 'Dispatched',
                  onSelected: (_) => setState(() => _filter = 'Dispatched'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _crateCountCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: 'No. of Crates (Auto CR-)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton.icon(
                      onPressed: () async {
                        final count =
                            int.tryParse(_crateCountCtrl.text.trim()) ?? 0;
                        if (count <= 0 || count > CrateService.maxBatch) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text(
                                    'Enter 1 to ${CrateService.maxBatch} crates')),
                          );
                          return;
                        }
                        await crateSvc.addCratesBatch(count);
                        _crateCountCtrl.clear();
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Generate'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            ...filteredCrates.map((c) {
              final isAvail = c.status == CrateStatus.available;
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isAvail
                        ? Colors.green.withOpacity(0.12)
                        : AppTheme.coralOrange.withOpacity(0.12),
                    child: Icon(
                      Icons.inventory,
                      color: isAvail
                          ? Colors.green.shade700
                          : AppTheme.coralOrange,
                    ),
                  ),
                  title: Text(c.crateNumber,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(isAvail
                      ? 'Available in Company'
                      : 'Dispatched to: ${c.assignedTo ?? '-'}'),
                  trailing: isAvail
                      ? OutlinedButton(
                          onPressed: () => _showDispatchDialog(c),
                          child: const Text('Dispatch'),
                        )
                      : ElevatedButton(
                          onPressed: () => crateSvc.collectCrate(c.id),
                          style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green.shade700),
                          child: const Text('Collect'),
                        ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
