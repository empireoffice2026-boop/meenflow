import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/market/masters_service.dart';
import '../../domain/entities/lr_entry.dart';
import '../../domain/entities/vehicle_consignment.dart';
import 'ui_kit.dart';

/// Commission or cash, with the percent.
class SettlementController {
  SettlementType type;
  final percent = TextEditingController();

  SettlementController({this.type = SettlementType.commission, double at = 6}) {
    percent.text = formatNumber(at);
  }

  void set(SettlementType type, double at) {
    this.type = type;
    // Keep the usual percent ready for someone who switches back.
    percent.text = formatNumber(type == SettlementType.commission ? at : 6);
  }

  /// Null when the percent is not valid.
  double? get value {
    if (type == SettlementType.cash) return 0;
    final n = double.tryParse(percent.text.trim());
    return n != null && n >= 0 && n <= 100 ? n : null;
  }

  String? get problem =>
      value == null ? 'Enter a commission from 0 to 100' : null;
}

class SettlementFields extends StatelessWidget {
  final SettlementController controller;
  final VoidCallback onChanged;
  const SettlementFields(this.controller, {super.key, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final type = DropdownButtonFormField<SettlementType>(
      isExpanded: true,
      value: controller.type,
      decoration: const InputDecoration(labelText: 'Settlement'),
      items: const [
        DropdownMenuItem(
            value: SettlementType.commission, child: Text('Commission')),
        DropdownMenuItem(value: SettlementType.cash, child: Text('Cash')),
      ],
      onChanged: (v) {
        controller.type = v ?? SettlementType.commission;
        onChanged();
      },
    );
    return controller.type == SettlementType.cash
        ? type
        : FieldPair(type,
            NumberField(controller.percent, 'Commission %', decimal: true));
  }
}

class OriginField extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onChanged;
  const OriginField(this.controller, {super.key, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final origins = context.watch<MastersService>().origins;
    if (origins.isEmpty) {
      return TextField(
        controller: controller,
        decoration: const InputDecoration(labelText: 'Origin'),
      );
    }
    final current = controller.text.trim();
    return DropdownButtonFormField<String>(
      isExpanded: true,
      key: ValueKey('origin-$current'),
      value: current.isEmpty ? null : current,
      decoration: const InputDecoration(labelText: 'Origin'),
      items: [
        // A supplier's origin may be missing from the Origins master.
        for (final o in {...origins, if (current.isNotEmpty) current})
          DropdownMenuItem(
              value: o, child: Text(o, overflow: TextOverflow.ellipsis)),
      ],
      onChanged: (v) {
        controller.text = v ?? '';
        onChanged();
      },
    );
  }
}

/// Who sent the fish, from where, and how they are paid.
class SourceController {
  static const other = '';
  final supplier = TextEditingController();
  final origin = TextEditingController();
  final vehicle = TextEditingController();
  final settlement = SettlementController();

  /// The chosen supplier master, or [other] for a typed name.
  String? supplierId;

  void clear() {
    supplierId = null;
    supplier.clear();
    origin.clear();
    vehicle.clear();
    settlement.set(SettlementType.commission, 6);
  }

  void dispose() {
    supplier.dispose();
    origin.dispose();
    vehicle.dispose();
    settlement.percent.dispose();
  }

  String? get problem {
    if (supplier.text.trim().isEmpty) return 'Enter the supplier';
    if (origin.text.trim().isEmpty) return 'Enter the origin';
    return settlement.problem;
  }
}

class SourceFields extends StatelessWidget {
  final SourceController controller;
  final VoidCallback onChanged;
  const SourceFields(this.controller, {super.key, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final suppliers = context.watch<MastersService>().suppliers;
    final c = controller;
    // When an LR is opened for editing only the name is known.
    final known = suppliers.any((s) => s.id == c.supplierId)
        ? c.supplierId
        : suppliers
                .where((s) =>
                    s.name.toLowerCase() == c.supplier.text.toLowerCase())
                .firstOrNull
                ?.id ??
            (c.supplierId == SourceController.other ||
                    c.supplier.text.isNotEmpty
                ? SourceController.other
                : null);
    return Column(
      children: spaced([
        if (suppliers.isNotEmpty)
          PickField(
            label: 'Supplier',
            value: known,
            options: [
              for (final s in suppliers)
                (id: s.id, title: s.name, note: s.originLocation),
              (
                id: SourceController.other,
                title: 'Other supplier',
                note: 'Type the name'
              ),
            ],
            onPicked: (id) {
              final s = suppliers.where((s) => s.id == id).firstOrNull;
              c.supplierId = id;
              c.supplier.text = s?.name ?? '';
              if (s != null) {
                c.origin.text = s.originLocation;
                c.settlement.set(
                    s.isCommission
                        ? SettlementType.commission
                        : SettlementType.cash,
                    s.defaultCommissionPercent);
              }
              onChanged();
            },
          ),
        if (suppliers.isEmpty || known == SourceController.other)
          TextField(
            controller: c.supplier,
            decoration: const InputDecoration(labelText: 'Supplier Name'),
          ),
        FieldPair(
          OriginField(c.origin, onChanged: onChanged),
          TextField(
            controller: c.vehicle,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Vehicle No.'),
          ),
        ),
        SettlementFields(c.settlement, onChanged: onChanged),
      ]),
    );
  }
}
