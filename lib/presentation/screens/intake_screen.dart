import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/auth/current_access.dart';
import '../../core/auth/user_directory_service.dart';
import '../../core/market/market_operations_service.dart';
import '../../core/market/masters_service.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/role_user.dart';
import '../../domain/entities/vehicle_consignment.dart';

class IntakeScreen extends StatefulWidget {
  const IntakeScreen({super.key});

  @override
  State<IntakeScreen> createState() => _IntakeScreenState();
}

class _IntakeScreenState extends State<IntakeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _lrCtrl = TextEditingController();
  final _vehicleCtrl = TextEditingController();
  final _originCtrl = TextEditingController();
  final _supplierCtrl = TextEditingController();
  final _commissionCtrl = TextEditingController(text: '6');
  final _speciesCtrl = TextEditingController();
  final _boxesCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _costCtrl = TextEditingController();
  final _bottomPriceCtrl = TextEditingController();

  SettlementType _settlement = SettlementType.commission;
  final List<ConsignmentFishItem> _pendingItems = [];
  bool _withLR = true;
  String? _selectedLrId;
  String? _selectedSupplierId;
  bool _saving = false;

  @override
  void dispose() {
    _lrCtrl.dispose();
    _vehicleCtrl.dispose();
    _originCtrl.dispose();
    _supplierCtrl.dispose();
    _commissionCtrl.dispose();
    _speciesCtrl.dispose();
    _boxesCtrl.dispose();
    _weightCtrl.dispose();
    _costCtrl.dispose();
    _bottomPriceCtrl.dispose();
    super.dispose();
  }

  void _addFishToVehicle() {
    final species = _speciesCtrl.text.trim();
    final boxes = int.tryParse(_boxesCtrl.text.trim());
    final weight = double.tryParse(_weightCtrl.text.trim());
    final cost = double.tryParse(_costCtrl.text.trim());
    final bottom = double.tryParse(_bottomPriceCtrl.text.trim());
    if (species.isEmpty ||
        boxes == null ||
        weight == null ||
        cost == null ||
        bottom == null ||
        ![weight, cost, bottom].every((n) => n.isFinite) ||
        boxes <= 0 ||
        weight <= 0 ||
        cost < 0 ||
        bottom < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'Fill Fish Species, Boxes, Weight, Cost & Bottom Price with valid amounts')),
      );
      return;
    }
    setState(() {
      _pendingItems.add(ConsignmentFishItem(
        id: '',
        species: species,
        totalBoxes: boxes,
        weightKg: weight,
        costPerKg: cost,
        bottomPricePerKg: bottom,
      ));
      _speciesCtrl.clear();
      _boxesCtrl.clear();
      _weightCtrl.clear();
      _costCtrl.clear();
      _bottomPriceCtrl.clear();
    });
  }

  Future<void> _acceptVehicle() async {
    if (_saving) return;
    _saving = true;
    try {
      await _saveVehicle();
    } finally {
      _saving = false;
    }
  }

  Future<void> _saveVehicle() async {
    if (_vehicleCtrl.text.trim().isEmpty ||
        _originCtrl.text.trim().isEmpty ||
        _supplierCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter Vehicle No., Origin & Supplier')),
      );
      return;
    }
    if (_pendingItems.isEmpty) {
      _addFishToVehicle();
      if (_pendingItems.isEmpty) return;
    }
    await context.read<MarketOperationsService>().acceptVehicle(
          lrNumber: _lrCtrl.text,
          vehicleNumber: _vehicleCtrl.text,
          originLocation: _originCtrl.text,
          supplierName: _supplierCtrl.text,
          settlementType: _settlement,
          commissionPercent: double.tryParse(_commissionCtrl.text.trim()) ?? 0,
          items: List.of(_pendingItems),
        );
    if (!mounted) return;
    setState(() {
      _pendingItems.clear();
      _selectedSupplierId = null;
    });
    _lrCtrl.clear();
    _vehicleCtrl.clear();
    _originCtrl.clear();
    _supplierCtrl.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Vehicle consignment accepted')),
    );
  }

  void _showAllocateDialog(
      VehicleConsignment consignment, ConsignmentFishItem item) {
    final salespeople = context.read<UserDirectoryService>().salespeople;
    if (salespeople.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Create a Salesperson user first.')),
      );
      return;
    }
    String selectedUserId = salespeople.first.id;
    final boxesCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Allocate ${item.species}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
                'Available: ${item.remainingBoxes} boxes (${consignment.originLocation})'),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: selectedUserId,
              decoration: const InputDecoration(labelText: 'Salesperson'),
              items: salespeople
                  .map(
                      (u) => DropdownMenuItem(value: u.id, child: Text(u.name)))
                  .toList(),
              onChanged: (v) {
                if (v != null) selectedUserId = v;
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: boxesCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Boxes to Allocate'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final boxes = int.tryParse(boxesCtrl.text.trim()) ?? 0;
              final sp = salespeople.firstWhere((u) => u.id == selectedUserId);
              try {
                await context.read<MarketOperationsService>().allocateBoxes(
                      consignmentId: consignment.id,
                      fishItemId: item.id,
                      salespersonId: sp.id,
                      salespersonName: sp.name,
                      boxes: boxes,
                    );
                if (ctx.mounted) Navigator.pop(ctx);
              } catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(
                        content: Text(e.toString()),
                        backgroundColor: Colors.red),
                  );
                }
              }
            },
            child: const Text('Allocate'),
          ),
        ],
      ),
    );
  }

  void _showBottomPriceDialog(
      VehicleConsignment consignment, ConsignmentFishItem item) {
    final priceCtrl =
        TextEditingController(text: item.bottomPricePerKg.toStringAsFixed(0));
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Set Bottom Price • ${item.species}'),
        content: TextField(
          controller: priceCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Bottom Price (₹/kg)'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final price = double.tryParse(priceCtrl.text.trim());
              if (price != null && price > 0) {
                await context.read<MarketOperationsService>().updateBottomPrice(
                      consignmentId: consignment.id,
                      fishItemId: item.id,
                      newBottomPrice: price,
                    );
                if (ctx.mounted) Navigator.pop(ctx);
              }
            },
            child: const Text('Update Price'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketOperationsService>();
    final access = context.watchAccess();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Vehicle Intake & Box Allocation',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: AppTheme.textDark,
            ),
          ),
          const SizedBox(height: 12),
          if (access.can(AppPermission.acceptVehicles))
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Vehicle Intake',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.bold)),
                          SegmentedButton<bool>(
                            // The tick makes it too wide for a phone.
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(
                                  value: true, label: Text('With LR')),
                              ButtonSegment(
                                  value: false, label: Text('Without LR')),
                            ],
                            selected: {_withLR},
                            onSelectionChanged: (s) =>
                                setState(() => _withLR = s.first),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (_withLR) ...[
                        Builder(
                          builder: (context) {
                            final lrList = market.consignments
                                .where((c) => c.lrNumber.isNotEmpty)
                                .toList();
                            if (lrList.isEmpty) {
                              return const Text(
                                'No LRs recorded yet. Create an LR in the LR tab first, or switch to "Without LR".',
                                style: TextStyle(color: AppTheme.textMuted),
                              );
                            }
                            if (_selectedLrId == null ||
                                !lrList.any((c) => c.id == _selectedLrId)) {
                              _selectedLrId = lrList.first.id;
                            }
                            final selectedLr =
                                lrList.firstWhere((c) => c.id == _selectedLrId);
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  value: _selectedLrId,
                                  decoration: const InputDecoration(
                                      labelText: 'Select LR to Match Vehicle'),
                                  items: lrList
                                      .map((c) => DropdownMenuItem(
                                            value: c.id,
                                            child: Text(
                                                '${c.lrLabel} • ${c.vehicleNumber} (${c.supplierName})'),
                                          ))
                                      .toList(),
                                  onChanged: (v) =>
                                      setState(() => _selectedLrId = v),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Matched: ${selectedLr.vehicleNumber} from ${selectedLr.originLocation} • ${selectedLr.items.length} fish items ready below for Bottom Price & Allocation.',
                                  style: const TextStyle(
                                      fontSize: 13, color: AppTheme.deepTeal),
                                ),
                              ],
                            );
                          },
                        ),
                      ] else ...[
                        TextFormField(
                          controller: _lrCtrl,
                          decoration: const InputDecoration(
                              labelText: 'LR Number (from WhatsApp)'),
                        ),
                        const SizedBox(height: 10),
                        if (context
                            .watch<MastersService>()
                            .suppliers
                            .isNotEmpty) ...[
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            value: _selectedSupplierId,
                            decoration: const InputDecoration(
                                labelText:
                                    'Select Supplier (Auto-fills Origin & Comm)'),
                            items: context
                                .watch<MastersService>()
                                .suppliers
                                .map((s) => DropdownMenuItem(
                                      value: s.id,
                                      child: Text(
                                          '${s.name} (${s.originLocation})'),
                                    ))
                                .toList(),
                            onChanged: (id) {
                              final sup = context
                                  .read<MastersService>()
                                  .suppliers
                                  .where((s) => s.id == id)
                                  .firstOrNull;
                              if (sup != null) {
                                setState(() {
                                  _selectedSupplierId = sup.id;
                                  _supplierCtrl.text = sup.name;
                                  _originCtrl.text = sup.originLocation;
                                  _settlement = sup.isCommission
                                      ? SettlementType.commission
                                      : SettlementType.cash;
                                  _commissionCtrl.text = sup
                                      .defaultCommissionPercent
                                      .toStringAsFixed(0);
                                });
                              }
                            },
                          ),
                          const SizedBox(height: 10),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _vehicleCtrl,
                                decoration: const InputDecoration(
                                    labelText: 'Vehicle No.'),
                                validator: (v) => v == null || v.trim().isEmpty
                                    ? 'Required'
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextFormField(
                                controller: _originCtrl,
                                decoration:
                                    const InputDecoration(labelText: 'Origin'),
                                validator: (v) => v == null || v.trim().isEmpty
                                    ? 'Required'
                                    : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _supplierCtrl,
                          decoration: const InputDecoration(
                              labelText: 'Supplier / Agent Name'),
                          validator: (v) =>
                              v == null || v.trim().isEmpty ? 'Required' : null,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<SettlementType>(
                                isExpanded: true,
                                value: _settlement,
                                decoration: const InputDecoration(
                                    labelText: 'Settlement'),
                                items: const [
                                  DropdownMenuItem(
                                    value: SettlementType.commission,
                                    child: Text('Commission'),
                                  ),
                                  DropdownMenuItem(
                                    value: SettlementType.cash,
                                    child: Text('Cash'),
                                  ),
                                ],
                                onChanged: (v) => setState(() => _settlement =
                                    v ?? SettlementType.commission),
                              ),
                            ),
                            if (_settlement == SettlementType.commission) ...[
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextFormField(
                                  controller: _commissionCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                      labelText: 'Comm %'),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _speciesCtrl,
                          decoration:
                              const InputDecoration(labelText: 'Fish Species'),
                          validator: (v) =>
                              v == null || v.trim().isEmpty ? 'Required' : null,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _boxesCtrl,
                                keyboardType: TextInputType.number,
                                decoration:
                                    const InputDecoration(labelText: 'Boxes'),
                                validator: (v) => int.tryParse(v ?? '') == null
                                    ? 'Number'
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextFormField(
                                controller: _weightCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                    labelText: 'Weight (kg)'),
                                validator: (v) =>
                                    double.tryParse(v ?? '') == null
                                        ? 'kg'
                                        : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _costCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                    labelText: 'Cost ₹/kg'),
                                validator: (v) =>
                                    double.tryParse(v ?? '') == null
                                        ? 'Cost'
                                        : null,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextFormField(
                                controller: _bottomPriceCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                    labelText: 'Bottom ₹/kg'),
                                validator: (v) =>
                                    double.tryParse(v ?? '') == null
                                        ? 'Price'
                                        : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _addFishToVehicle,
                              icon: const Icon(Icons.add),
                              label: const Text('Add Fish'),
                            ),
                            ElevatedButton.icon(
                              onPressed: _acceptVehicle,
                              icon: const Icon(Icons.local_shipping),
                              label: const Text('Accept Vehicle'),
                            ),
                          ],
                        ),
                        if (_pendingItems.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: _pendingItems
                                .map((item) => Chip(
                                      label: Text(
                                          '${item.species} • ${item.totalBoxes} boxes • ${item.weightKg}kg'),
                                      onDeleted: () => setState(
                                          () => _pendingItems.remove(item)),
                                    ))
                                .toList(),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 20),
          Text(
            'Accepted Vehicles (${market.consignments.length})',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ...market.consignments.map((c) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${c.lrNumber.isNotEmpty ? '${c.lrLabel} • ' : ''}${c.vehicleNumber} • ${c.originLocation}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                          ),
                          Chip(
                            label: Text(
                              c.settlementType == SettlementType.commission
                                  ? 'Commission ${c.commissionPercent.toStringAsFixed(0)}%'
                                  : 'Cash',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                      Text('Supplier: ${c.supplierName}',
                          style: const TextStyle(
                              fontSize: 12, color: AppTheme.textMuted)),
                      const Divider(),
                      ...c.items.map((item) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.species,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 15)),
                                const SizedBox(height: 2),
                                Text(
                                  '${item.remainingBoxes}/${item.totalBoxes} boxes unallocated • Bottom ₹${item.bottomPricePerKg.toStringAsFixed(0)}/kg',
                                  style: const TextStyle(
                                      fontSize: 13, color: AppTheme.textMuted),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    if (access
                                        .can(AppPermission.setBottomPrice))
                                      OutlinedButton(
                                        onPressed: () =>
                                            _showBottomPriceDialog(c, item),
                                        child: const Text('Bottom Price'),
                                      ),
                                    if (access.can(AppPermission.allocateBoxes))
                                      ElevatedButton(
                                        onPressed: item.remainingBoxes > 0
                                            ? () => _showAllocateDialog(c, item)
                                            : null,
                                        child: const Text('Allocate'),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          )),
                    ],
                  ),
                ),
              )),
        ],
      ),
    );
  }
}
