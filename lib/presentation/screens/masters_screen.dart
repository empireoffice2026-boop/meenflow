import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/market/market_operations_service.dart';
import '../../core/market/masters_service.dart';
import '../../domain/entities/lr_entry.dart';
import '../../domain/entities/vehicle_consignment.dart';
import '../widgets/customer_tabs.dart';
import '../widgets/master_list.dart';
import '../widgets/source_fields.dart';
import '../widgets/ui_kit.dart';

class MastersScreen extends StatelessWidget {
  const MastersScreen({super.key});

  @override
  Widget build(BuildContext context) => const DefaultTabController(
        length: 6,
        child: Column(
          children: [
            ColoredBox(
              color: Colors.white,
              child: SizedBox(
                width: double.infinity,
                child: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    Tab(text: 'Fish Items'),
                    Tab(text: 'Suppliers'),
                    Tab(text: 'Origins'),
                    Tab(text: 'Locations'),
                    Tab(text: 'Main Customers'),
                    Tab(text: 'Sub-Customers'),
                  ],
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _FishTab(),
                  _SuppliersTab(),
                  _OriginsTab(),
                  LocationsTab(),
                  MainCustomersTab(),
                  SubCustomersTab(),
                ],
              ),
            ),
          ],
        ),
      );
}

class _FishTab extends StatefulWidget {
  const _FishTab();

  @override
  State<_FishTab> createState() => _FishTabState();
}

class _FishTabState extends State<_FishTab> with AutomaticKeepAliveClientMixin {
  final _name = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final masters = context.read<MastersService>();
    if (await trySave(
        context, () => masters.addFishItem(_name.text), 'Fish saved')) {
      _name.clear();
    }
  }

  void _edit(FishItemMaster i) {
    final masters = context.read<MastersService>();
    final name = TextEditingController(text: i.name);
    showFormDialog(
      context,
      title: 'Edit Fish Item',
      fields: (_) => [NameField(name, 'Fish Name')],
      onSave: () async {
        await masters.updateFishItem(i.id, name.text);
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final masters = context.watch<MastersService>();
    return FormAndList(
      form: FormCard(title: 'Add Fish Item', children: [
        NameField(_name, 'Fish Name', onSubmitted: (_) => _add()),
        ElevatedButton.icon(
          onPressed: _add,
          icon: const Icon(Icons.add),
          label: const Text('Save Fish Item'),
        ),
      ]),
      list: SearchList<FishItemMaster>(
        items: masters.items,
        searchText: (i) => i.name,
        empty: 'No fish yet.',
        itemBuilder: (i) => MasterCard(
          kind: 'Fish Item',
          name: i.name,
          icon: Icons.set_meal_outlined,
          onEdit: () => _edit(i),
          blocked: () =>
              context.read<MarketOperationsService>().usesFish(i.name)
                  ? 'LRs or stock exist for this fish'
                  : null,
          onDelete: () => masters.deleteFishItem(i.id),
        ),
      ),
    );
  }
}

class _SupplierInput {
  final name = TextEditingController();
  final phone = TextEditingController();
  final origin = TextEditingController();
  final settlement = SettlementController();

  List<Widget> fields(void Function(VoidCallback) setState) => [
        NameField(name, 'Supplier / Party Name'),
        FieldPair(
          PhoneField(phone),
          OriginField(origin, onChanged: () => setState(() {})),
        ),
        SettlementFields(settlement, onChanged: () => setState(() {})),
      ];

  void dispose() {
    name.dispose();
    phone.dispose();
    origin.dispose();
    settlement.percent.dispose();
  }
}

class _SuppliersTab extends StatefulWidget {
  const _SuppliersTab();

  @override
  State<_SuppliersTab> createState() => _SuppliersTabState();
}

class _SuppliersTabState extends State<_SuppliersTab>
    with AutomaticKeepAliveClientMixin {
  final _new = _SupplierInput();

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _new.dispose();
    super.dispose();
  }

  Future<void> _save(_SupplierInput i, {String? id}) async {
    final masters = context.read<MastersService>();
    final problem = i.settlement.problem;
    if (problem != null) throw StateError(problem);
    final save = id == null
        ? masters.addSupplier
        : ({
            required String name,
            required String phone,
            required String originLocation,
            required bool isCommission,
            required double commissionPercent,
          }) =>
            masters.updateSupplier(
                id: id,
                name: name,
                phone: phone,
                originLocation: originLocation,
                isCommission: isCommission,
                commissionPercent: commissionPercent);
    await save(
      name: i.name.text,
      phone: i.phone.text,
      originLocation: i.origin.text,
      isCommission: i.settlement.type == SettlementType.commission,
      commissionPercent: i.settlement.value!,
    );
  }

  Future<void> _add() async {
    if (!await trySave(context, () => _save(_new), 'Supplier saved')) return;
    _new.name.clear();
    _new.phone.clear();
    if (mounted) setState(_new.origin.clear);
  }

  void _edit(SupplierMaster s) {
    final input = _SupplierInput()
      ..name.text = s.name
      ..phone.text = s.phone
      ..origin.text = s.originLocation
      ..settlement.set(
          s.isCommission ? SettlementType.commission : SettlementType.cash,
          s.defaultCommissionPercent);
    showFormDialog(
      context,
      title: 'Edit Supplier',
      fields: input.fields,
      onSave: () async {
        await _save(input, id: s.id);
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final masters = context.watch<MastersService>();
    return FormAndList(
      form: FormCard(title: 'Add Supplier', children: [
        ..._new.fields(setState),
        ElevatedButton.icon(
          onPressed: _add,
          icon: const Icon(Icons.add),
          label: const Text('Save Supplier'),
        ),
      ]),
      list: SearchList<SupplierMaster>(
        items: masters.suppliers,
        searchText: (s) => '${s.name} ${s.originLocation} ${s.phone}',
        empty: 'No suppliers yet.',
        itemBuilder: (s) => MasterCard(
          kind: 'Supplier',
          name: s.name,
          note: [
            s.originLocation,
            s.isCommission
                ? 'Commission ${formatNumber(s.defaultCommissionPercent)}%'
                : 'Cash',
            s.phone,
          ].where((t) => t.isNotEmpty).join(' • '),
          icon: Icons.local_shipping_outlined,
          onEdit: () => _edit(s),
          blocked: () =>
              context.read<MarketOperationsService>().usesSupplier(s.name)
                  ? 'LRs or vehicles exist for this supplier'
                  : null,
          onDelete: () => masters.deleteSupplier(s.id),
        ),
      ),
    );
  }
}

class _OriginsTab extends StatefulWidget {
  const _OriginsTab();

  @override
  State<_OriginsTab> createState() => _OriginsTabState();
}

class _OriginsTabState extends State<_OriginsTab>
    with AutomaticKeepAliveClientMixin {
  final _name = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final masters = context.read<MastersService>();
    if (await trySave(
        context, () => masters.addOrigin(_name.text), 'Origin saved')) {
      _name.clear();
    }
  }

  void _edit(String origin) {
    final masters = context.read<MastersService>();
    final name = TextEditingController(text: origin);
    showFormDialog(
      context,
      title: 'Edit Origin',
      fields: (_) => [NameField(name, 'Origin')],
      onSave: () async {
        await masters.updateOrigin(origin, name.text);
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final masters = context.watch<MastersService>();
    return FormAndList(
      form: FormCard(title: 'Add Origin', children: [
        NameField(_name, 'Origin (e.g. Goa)', onSubmitted: (_) => _add()),
        ElevatedButton.icon(
          onPressed: _add,
          icon: const Icon(Icons.add),
          label: const Text('Save Origin'),
        ),
      ]),
      list: SearchList<String>(
        items: masters.origins,
        searchText: (o) => o,
        empty: 'No origins yet.',
        itemBuilder: (o) => MasterCard(
          kind: 'Origin',
          name: o,
          icon: Icons.location_on_outlined,
          onEdit: () => _edit(o),
          blocked: () => masters.suppliers.any((s) =>
                      s.originLocation.toLowerCase() == o.toLowerCase()) ||
                  context.read<MarketOperationsService>().usesOrigin(o)
              ? 'suppliers, LRs or vehicles use this origin'
              : null,
          onDelete: () => masters.deleteOrigin(o),
        ),
      ),
    );
  }
}
