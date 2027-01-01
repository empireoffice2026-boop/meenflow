import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/auth/current_access.dart';
import '../../core/auth/user_directory_service.dart';
import '../../core/market/market_operations_service.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/lr_entry.dart';
import '../../domain/entities/role_user.dart';
import '../../domain/entities/vehicle_consignment.dart';
import '../widgets/box_widgets.dart';
import '../widgets/intake_form.dart';
import '../widgets/ui_kit.dart';

/// Receiving vehicles, then sharing the lots out and fixing the lowest price.
/// Each person sees only the part their role allows.
class IntakeScreen extends StatefulWidget {
  const IntakeScreen({super.key});

  @override
  State<IntakeScreen> createState() => _IntakeScreenState();
}

class _IntakeScreenState extends State<IntakeScreen> {
  bool _inStockOnly = true;

  Future<void> _allocate(VehicleConsignment c, ConsignmentFishItem item) async {
    final salespeople = context.read<UserDirectoryService>().salespeople;
    if (salespeople.isEmpty) {
      showMessage(context, 'Create a Salesperson user first.', error: true);
      return;
    }
    final market = context.read<MarketOperationsService>();
    final boxes = TextEditingController();
    var who = salespeople.length == 1 ? salespeople.single.id : null;
    await showFormDialog(
      context,
      title: 'Allocate',
      save: 'Allocate',
      fields: (setState) => [
        Text('${item.species}\n'
            '${boxCount(item.remainingBoxes, item.boxType)} available. '
            'The boxes go to the salesperson with the fish.'),
        PickField(
          label: 'Salesperson',
          value: who,
          options: [
            for (final u in salespeople) (id: u.id, title: u.name, note: ''),
          ],
          onPicked: (v) => setState(() => who = v),
        ),
        NumberField(boxes, 'Boxes to Allocate'),
      ],
      onSave: () async {
        final person = salespeople.where((u) => u.id == who).firstOrNull;
        if (person == null) return 'Select the salesperson';
        await market.allocateBoxes(
          consignmentId: c.id,
          fishItemId: item.id,
          salespersonId: person.id,
          salespersonName: person.name,
          boxes: int.tryParse(boxes.text.trim()) ?? 0,
        );
        return null;
      },
    );
  }

  Future<void> _setPrice(VehicleConsignment c, ConsignmentFishItem item) async {
    final market = context.read<MarketOperationsService>();
    final price = TextEditingController(
        text: item.bottomPricePerKg > 0
            ? formatNumber(item.bottomPricePerKg)
            : '');
    await showFormDialog(
      context,
      title: 'Bottom Price',
      save: 'Update Price',
      fields: (_) => [
        Text(item.species),
        NumberField(price, 'Bottom Price (₹/kg)',
            decimal: true, autofocus: true),
      ],
      onSave: () async {
        final n = positiveNumber(price.text);
        if (n == null) return 'Enter a price above 0';
        await market.updateBottomPrice(
            consignmentId: c.id, fishItemId: item.id, newBottomPrice: n);
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketOperationsService>();
    final access = context.watchAccess();
    final stock = [
      for (final c in market.consignments)
        if (!_inStockOnly || c.boxesLeft > 0) c
    ];
    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'Stock by Vehicle (${stock.length})',
          trailing: FilterChip(
            label: const Text('With boxes left'),
            selected: _inStockOnly,
            onSelected: (v) => setState(() => _inStockOnly = v),
          ),
        ),
        SearchList<VehicleConsignment>(
          items: stock,
          hint: 'Search LR, vehicle, supplier or fish',
          searchText: (c) =>
              '${c.title} ${c.supplierName} ${c.items.map((i) => i.species).join(' ')}',
          itemBuilder: (c) => _vehicle(c, access),
          empty: _inStockOnly
              ? 'No boxes left to allocate.'
              : 'No vehicle received yet.',
        ),
      ],
    );
    return access.can(AppPermission.acceptVehicles)
        ? FormAndList(form: const IntakeForm(), list: list)
        : SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: list,
              ),
            ),
          );
  }

  Widget _vehicle(VehicleConsignment c, CurrentAccess access) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(c.title,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15)),
                  ),
                  const SizedBox(width: 8),
                  Tag(c.settlementType == SettlementType.commission
                      ? 'Commission ${formatNumber(c.commissionPercent)}%'
                      : 'Cash'),
                ],
              ),
              const SizedBox(height: 2),
              Text('${c.supplierName} • ${formatWhen(c.acceptedAt)}',
                  style:
                      const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
              for (final item in c.items) ...[
                const Divider(),
                LayoutBuilder(builder: (context, size) {
                  final info = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.species,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(
                        '${item.remainingBoxes}/${item.totalBoxes} boxes not allocated • ${item.boxType}',
                        style: const TextStyle(
                            fontSize: 13, color: AppTheme.textMuted),
                      ),
                      Text(
                        item.bottomPricePerKg > 0
                            ? 'Bottom ₹${formatNumber(item.bottomPricePerKg)}/kg'
                            : 'Bottom price not set',
                        style: TextStyle(
                            fontSize: 13,
                            color: item.bottomPricePerKg > 0
                                ? AppTheme.textMuted
                                : AppTheme.dueText),
                      ),
                    ],
                  );
                  final actions = Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (access.can(AppPermission.setBottomPrice))
                        OutlinedButton(
                          onPressed: () => _setPrice(c, item),
                          child: const Text('Bottom Price'),
                        ),
                      if (access.can(AppPermission.allocateBoxes))
                        ElevatedButton(
                          onPressed: item.remainingBoxes > 0
                              ? () => _allocate(c, item)
                              : null,
                          child: const Text('Allocate'),
                        ),
                    ],
                  );
                  if (size.maxWidth >= 560) {
                    return Row(children: [Expanded(child: info), actions]);
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [info, const SizedBox(height: 8), actions],
                  );
                }),
              ],
            ],
          ),
        ),
      );
}
