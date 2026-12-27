import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/market/market_operations_service.dart';
import '../../core/market/masters_service.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/vehicle_consignment.dart';

class LRScreen extends StatefulWidget {
  const LRScreen({super.key});

  @override
  State<LRScreen> createState() => _LRScreenState();
}

class _LRScreenState extends State<LRScreen> {
  final _lrCtrl = TextEditingController();
  final _vehicleCtrl = TextEditingController();
  final _originCtrl = TextEditingController();
  final _supplierCtrl = TextEditingController();
  final _commissionCtrl = TextEditingController(text: '6');
  final _speciesCtrl = TextEditingController();
  String? _selectedMasterItemId;
  final _boxesCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _costCtrl = TextEditingController();
  final _bottomPriceCtrl = TextEditingController();

  SettlementType _settlement = SettlementType.commission;
  final List<ConsignmentFishItem> _pendingItems = [];
  DateTime _lrDate = DateTime.now();
  String? _selectedSupplierId;
  bool _saving = false;

  String _nextLrNumber(List<VehicleConsignment> existing) {
    int maxNum = 1000;
    for (final c in existing) {
      final m = RegExp(r'LR-(\d+)').firstMatch(c.lrNumber);
      if (m != null) {
        final v = int.tryParse(m.group(1) ?? '') ?? 0;
        if (v > maxNum) maxNum = v;
      }
    }
    return 'LR-${maxNum + 1}';
  }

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

  String _supplierCode(String name) {
    final words =
        name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return 'SUP';
    if (words.length == 1) {
      return words.first
          .substring(0, words.first.length >= 3 ? 3 : words.first.length)
          .toUpperCase();
    }
    return words.map((w) => w[0].toUpperCase()).take(4).join();
  }

  void _addItem() {
    final speciesBase = _speciesCtrl.text.trim();
    final boxes = int.tryParse(_boxesCtrl.text.trim());
    final weight = double.tryParse(_weightCtrl.text.trim());
    final cost = double.tryParse(_costCtrl.text.trim()) ?? 0;
    final bottom = double.tryParse(_bottomPriceCtrl.text.trim()) ?? 0;
    if (speciesBase.isEmpty ||
        boxes == null ||
        boxes <= 0 ||
        weight == null ||
        !weight.isFinite ||
        weight <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select Fish Item, Boxes & Weight')),
      );
      return;
    }
    final supCode = _supplierCode(_supplierCtrl.text);
    final lrNo = _lrCtrl.text.trim();
    final lrTag = lrNo.isEmpty
        ? ''
        : (lrNo.toUpperCase().startsWith('LR') ? ' [$lrNo]' : ' [LR $lrNo]');
    final batchName =
        '$supCode $speciesBase ${weight.toStringAsFixed(0)}kg$lrTag';
    setState(() {
      _pendingItems.add(ConsignmentFishItem(
        id: '',
        species: batchName,
        totalBoxes: boxes,
        kgPerBox: weight,
        weightKg: weight * boxes,
        costPerKg: cost,
        bottomPricePerKg: bottom,
      ));
      _boxesCtrl.clear();
      _weightCtrl.clear();
    });
  }

  Future<void> _saveLR() async {
    if (_saving) return;
    _saving = true;
    try {
      await _writeLR();
    } finally {
      _saving = false;
    }
  }

  Future<void> _writeLR() async {
    if (_lrCtrl.text.trim().isEmpty ||
        _vehicleCtrl.text.trim().isEmpty ||
        _supplierCtrl.text.trim().isEmpty ||
        _originCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Enter LR No., Vehicle No., Supplier & Origin')),
      );
      return;
    }
    final market = context.read<MarketOperationsService>();
    final lrNo = _lrCtrl.text.trim();
    if (market.consignments
        .any((c) => c.lrNumber.toLowerCase() == lrNo.toLowerCase())) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('$lrNo is already used. Enter another LR No.'),
            backgroundColor: Colors.red),
      );
      return;
    }
    if (_pendingItems.isEmpty) {
      _addItem();
      if (_pendingItems.isEmpty) return;
    }
    final now = DateTime.now();
    await market.acceptVehicle(
      acceptedAt: DateTime(_lrDate.year, _lrDate.month, _lrDate.day, now.hour,
          now.minute, now.second),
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
      _lrDate = DateTime.now();
    });
    _lrCtrl.clear();
    _vehicleCtrl.clear();
    _originCtrl.clear();
    _supplierCtrl.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('LR saved and ready for vehicle matching')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final masters = context.watch<MastersService>();
    final market = context.watch<MarketOperationsService>();

    if (_lrCtrl.text.trim().isEmpty) {
      _lrCtrl.text = _nextLrNumber(market.consignments);
    }
    if (_selectedMasterItemId == null && masters.items.isNotEmpty) {
      _selectedMasterItemId = masters.items.first.id;
      _speciesCtrl.text = masters.items.first.name;
    }

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Container(
            color: Colors.white,
            child: const TabBar(
              labelColor: AppTheme.deepTeal,
              unselectedLabelColor: AppTheme.textMuted,
              indicatorColor: AppTheme.deepTeal,
              tabs: [
                Tab(icon: Icon(Icons.add_box_outlined), text: 'New LR'),
                Tab(icon: Icon(Icons.list_alt), text: 'LR Reports'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _lrCtrl,
                                  decoration: const InputDecoration(
                                      labelText: 'LR Series No.'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: InkWell(
                                  onTap: () async {
                                    final picked = await showDatePicker(
                                      context: context,
                                      initialDate: _lrDate,
                                      firstDate: DateTime(2024),
                                      lastDate: DateTime(2030),
                                    );
                                    if (picked != null) {
                                      setState(() => _lrDate = picked);
                                    }
                                  },
                                  child: InputDecorator(
                                    decoration: const InputDecoration(
                                        labelText: 'LR Date'),
                                    child: Text(DateFormat('dd MMM yyyy')
                                        .format(_lrDate)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (masters.suppliers.isNotEmpty) ...[
                            DropdownButtonFormField<String>(
                              isExpanded: true,
                              value: _selectedSupplierId,
                              decoration: const InputDecoration(
                                  labelText: 'Supplier * (Required)'),
                              items: masters.suppliers
                                  .map((s) => DropdownMenuItem(
                                        value: s.id,
                                        child: Text(
                                            '${s.name} (${s.originLocation})'),
                                      ))
                                  .toList(),
                              onChanged: (id) {
                                final sup = masters.suppliers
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
                          TextField(
                            controller: _supplierCtrl,
                            decoration: const InputDecoration(
                                labelText: 'Supplier Name * (Required)'),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _vehicleCtrl,
                                  decoration: const InputDecoration(
                                      labelText: 'Vehicle No.'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: masters.origins.isNotEmpty
                                    ? DropdownButtonFormField<String>(
                                        isExpanded: true,
                                        value: _originCtrl.text.isEmpty
                                            ? null
                                            : _originCtrl.text,
                                        decoration: const InputDecoration(
                                            labelText: 'Origin'),
                                        // Include a supplier's origin even if
                                        // it is not in the Origins master.
                                        items: {
                                          ...masters.origins,
                                          if (_originCtrl.text.isNotEmpty)
                                            _originCtrl.text,
                                        }
                                            .map((o) => DropdownMenuItem(
                                                value: o, child: Text(o)))
                                            .toList(),
                                        onChanged: (v) {
                                          if (v != null) {
                                            setState(
                                                () => _originCtrl.text = v);
                                          }
                                        },
                                      )
                                    : TextField(
                                        controller: _originCtrl,
                                        decoration: const InputDecoration(
                                            labelText: 'Origin'),
                                      ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const Divider(),
                          const Text('Item Details (Batch per Weight)',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          if (masters.items.isNotEmpty)
                            DropdownButtonFormField<String>(
                              isExpanded: true,
                              value: _selectedMasterItemId,
                              decoration: const InputDecoration(
                                  labelText: 'Fish Item (from Master)'),
                              items: masters.items
                                  .map((i) => DropdownMenuItem(
                                        value: i.id,
                                        child: Text(i.name),
                                      ))
                                  .toList(),
                              onChanged: (id) {
                                final item = masters.items
                                    .where((i) => i.id == id)
                                    .firstOrNull;
                                if (item != null) {
                                  setState(() {
                                    _selectedMasterItemId = id;
                                    _speciesCtrl.text = item.name;
                                  });
                                }
                              },
                            )
                          else
                            TextField(
                              controller: _speciesCtrl,
                              decoration: const InputDecoration(
                                  labelText: 'Fish Species'),
                            ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _boxesCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration:
                                      const InputDecoration(labelText: 'Boxes'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _weightCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                      labelText: 'Kg / Box'),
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
                                onPressed: _addItem,
                                icon: const Icon(Icons.add),
                                label: const Text('Add Batch'),
                              ),
                              ElevatedButton.icon(
                                onPressed: _saveLR,
                                icon: const Icon(Icons.save),
                                label: const Text('Save LR'),
                              ),
                            ],
                          ),
                          if (_pendingItems.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: _pendingItems
                                  .map((i) => Chip(
                                        label: Text(
                                            '${i.species} (${i.totalBoxes} boxes)'),
                                        onDeleted: () => setState(
                                            () => _pendingItems.remove(i)),
                                      ))
                                  .toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Recorded LRs (${market.consignments.length})',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      ...market.consignments.map((c) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ExpansionTile(
                              leading: const Icon(Icons.receipt_long,
                                  color: AppTheme.deepTeal),
                              title: Text(
                                  '${c.lrNumber.isNotEmpty ? '${c.lrNumber} • ' : ''}${c.vehicleNumber}'),
                              subtitle: Text(
                                  '${DateFormat('dd MMM yyyy').format(c.acceptedAt)} • ${c.supplierName} (${c.originLocation}) • ${c.items.length} batches'),
                              children: c.items.map((item) {
                                final itemAllocs = market.allocations
                                    .where((a) => a.fishItemId == item.id)
                                    .toList();
                                return ExpansionTile(
                                  title: Text(item.species,
                                      style: const TextStyle(fontSize: 14)),
                                  subtitle: Text(
                                      '${item.totalBoxes} boxes • ${item.weightKg.toStringAsFixed(1)} kg • ${item.remainingBoxes} unallocated',
                                      style: const TextStyle(fontSize: 12)),
                                  children: itemAllocs.isEmpty
                                      ? const [
                                          ListTile(
                                            dense: true,
                                            title: Text(
                                              'No allocations or sales yet.',
                                              style: TextStyle(
                                                  fontSize: 12,
                                                  color: AppTheme.textMuted),
                                            ),
                                          ),
                                        ]
                                      : itemAllocs
                                          .map((a) => ListTile(
                                                dense: true,
                                                leading: const Icon(
                                                    Icons.swap_horiz,
                                                    size: 18,
                                                    color:
                                                        AppTheme.coralOrange),
                                                title: Text(
                                                    '${a.salespersonName}: ${a.allocatedBoxes} boxes allocated',
                                                    style: const TextStyle(
                                                        fontSize: 13)),
                                                subtitle: Text(
                                                    'Sold: ${a.soldBoxes} • Available: ${a.availableBoxes} • Min ₹${a.bottomPricePerKg.toStringAsFixed(0)}/kg',
                                                    style: const TextStyle(
                                                        fontSize: 12)),
                                              ))
                                          .toList(),
                                );
                              }).toList(),
                            ),
                          )),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
