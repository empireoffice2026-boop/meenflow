import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/auth/current_access.dart';
import '../../core/auth/user_directory_service.dart';
import '../../core/market/billing_service.dart';
import '../../core/market/crate_service.dart';
import '../../core/market/market_operations_service.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/box_move.dart';
import 'ui_kit.dart';

/// "12 boxes (Crate)".
String boxCount(int n, String type) => '${counted(n, 'box', 'boxes')} ($type)';

/// Crate, thermocol, or any other type that is typed in.
class BoxTypeField extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const BoxTypeField({super.key, required this.value, required this.onChanged});

  static const _other = '';

  Future<void> _typeOther(BuildContext context) async {
    final name = TextEditingController();
    final saved = await showFormDialog(
      context,
      title: 'Other box type',
      save: 'Use',
      fields: (_) => [
        TextField(
          controller: name,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Box Type Name'),
        ),
      ],
      onSave: () async => name.text.trim().isEmpty ? 'Enter the name' : null,
    );
    // Without a new name the field goes back to the old choice.
    onChanged(saved ? name.text.trim() : value);
  }

  @override
  Widget build(BuildContext context) {
    final types = {
      ...context.watch<MarketOperationsService>().boxTypes,
      value,
    };
    return DropdownButtonFormField<String>(
      isExpanded: true,
      key: UniqueKey(),
      value: value,
      decoration: const InputDecoration(labelText: 'Box Type'),
      items: [
        for (final t in types)
          DropdownMenuItem(
              value: t, child: Text(t, overflow: TextOverflow.ellipsis)),
        const DropdownMenuItem(value: _other, child: Text('Other type')),
      ],
      onChanged: (v) =>
          v == _other ? _typeOther(context) : onChanged(v ?? value),
    );
  }
}

extension BoxHoldingsContext on BuildContext {
  /// Everyone who has fish boxes now.
  List<BoxHolding> watchBoxHoldings() {
    final market = watch<MarketOperationsService>();
    final dir = watch<UserDirectoryService>();
    return boxHoldings(
      allocations: market.allocations,
      invoices: watch<BillingService>().invoices,
      moves: watch<CrateService>().moves,
      boxTypeOfLot: market.boxTypeOfLot,
      sellerName: (uid) => dir.userById(uid)?.name ?? '-',
    );
  }
}

/// Who has how many boxes, with a button to record them coming back.
class BoxHolderList extends StatelessWidget {
  final List<BoxHolding> holdings;

  /// A salesperson collects from customers into their own count. Empty for
  /// the box keeper, who collects into the company.
  final String toSeller;
  final String empty;

  const BoxHolderList({
    super.key,
    required this.holdings,
    this.toSeller = '',
    required this.empty,
  });

  Future<void> _collect(BuildContext context, BoxHolding h) async {
    final crates = context.read<CrateService>();
    final me = context.readAccess().user?.id ?? '';
    final count = TextEditingController(text: '${h.empty}');
    final saved = await showFormDialog(
      context,
      title: 'Collect from ${h.name}',
      save: 'Collect',
      fields: (_) => [
        Text('Has ${boxCount(h.empty, h.boxType)}'),
        NumberField(count, 'Boxes Collected'),
      ],
      onSave: () async {
        await crates.collectBoxes(h,
            boxes: int.tryParse(count.text.trim()) ?? 0,
            by: me,
            toSeller: toSeller);
        return null;
      },
    );
    if (saved && context.mounted) showMessage(context, 'Boxes collected');
  }

  @override
  Widget build(BuildContext context) => SearchList<BoxHolding>(
        items: holdings,
        hint: 'Search name or box type',
        searchText: (h) => '${h.name} ${h.boxType}',
        empty: empty,
        itemBuilder: (h) => Card(
          child: ListTile(
            leading: Icon(
                h.kind == HolderKind.customer
                    ? Icons.store_outlined
                    : Icons.person_outline,
                color: AppTheme.deepTeal),
            title: Text(h.name,
                style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text([
              if (h.empty > 0) '${boxCount(h.empty, h.boxType)} to collect',
              if (h.full > 0) '${boxCount(h.full, h.boxType)} with fish',
            ].join('\n')),
            trailing: h.empty > 0
                ? OutlinedButton(
                    onPressed: () => _collect(context, h),
                    child: const Text('Collect'),
                  )
                : null,
          ),
        ),
      );
}

/// The box keeper's view: all fish boxes outside, and what came back.
class FishBoxesTab extends StatelessWidget {
  const FishBoxesTab({super.key});

  Future<void> _undo(BuildContext context, BoxMove m) async {
    final crates = context.read<CrateService>();
    final sure = await confirm(context,
        title: 'Undo this collection?',
        text: '${boxCount(m.boxes, m.boxType)} will again be with '
            '${m.fromName}.',
        yes: 'Undo');
    if (sure) await crates.undoMove(m.id);
  }

  @override
  Widget build(BuildContext context) {
    final holdings = context.watchBoxHoldings();
    final dir = context.watch<UserDirectoryService>();
    final totals = <String, int>{};
    for (final h in holdings) {
      totals[h.boxType] = (totals[h.boxType] ?? 0) + h.empty + h.full;
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionTitle('Boxes Outside'),
              if (totals.isNotEmpty) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in totals.entries) Tag('${t.key}: ${t.value}'),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              BoxHolderList(
                holdings: holdings,
                empty: 'All fish boxes are in the company.',
              ),
              const SizedBox(height: 20),
              const SectionTitle('Collected'),
              SearchList<BoxMove>(
                items: context.watch<CrateService>().moves,
                hint: 'Search name or box type',
                searchText: (m) => '${m.fromName} ${m.boxType}',
                empty: 'No boxes collected yet.',
                itemBuilder: (m) => Card(
                  child: ListTile(
                    title: Text(
                        '${boxCount(m.boxes, m.boxType)} from ${m.fromName}'),
                    subtitle: Text([
                      formatWhen(m.createdAt),
                      m.to.isEmpty
                          ? 'To the company'
                          : 'To ${dir.userById(m.to)?.name ?? '-'}',
                    ].join(' • ')),
                    trailing: TextButton(
                      onPressed: () => _undo(context, m),
                      child: const Text('Undo'),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
