import 'package:flutter/material.dart';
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
  final _boxesCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _costCtrl = TextEditingController();
  final _bottomPriceCtrl = TextEditingController();

  SettlementType _settlement = SettlementType.commission;
  final List<ConsignmentFishItem> _pendingItems = [];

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

  void _addItem() {
    final species = _speciesCtrl.text.trim();
    final boxes = int.tryParse(_boxesCtrl.text.trim());
    final weight = double.tryParse(_weightCtrl.text.trim());
    final cost = double.tryParse(_costCtrl.text.trim()) ?? 0;
    final bottom = double.tryParse(_bottomPriceCtrl.text.trim()) ?? 0;
    if (species.isEmpty || boxes == null || weight == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter Fish Species, Boxes & Weight')),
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

  Future<void> _saveLR() async {
    if (_lrCtrl.text.trim().isEmpty ||
        _vehicleCtrl.text.trim().isEmpty ||
        _supplierCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter LR No., Vehicle No. & Supplier')),
      );
      return;
    }
    if (_pendingItems.isEmpty) {
      _addItem();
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
    setState(() => _pendingItems.clear());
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

    return SizedBox.expand(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'LR Entry (Lorry Receipt)',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: AppTheme.textDark,
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _lrCtrl,
                      decoration: const InputDecoration(
                          labelText: 'LR Number (from WhatsApp)'),
                    ),
                    const SizedBox(height: 10),
                    if (masters.suppliers.isNotEmpty) ...[
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        decoration:
                            const InputDecoration(labelText: 'Supplier'),
                        items: masters.suppliers
                            .map((s) => DropdownMenuItem(
                                  value: s.id,
                                  child:
                                      Text('${s.name} (${s.originLocation})'),
                                ))
                            .toList(),
                        onChanged: (id) {
                          final sup = masters.suppliers
                              .where((s) => s.id == id)
                              .firstOrNull;
                          if (sup != null) {
                            setState(() {
                              _supplierCtrl.text = sup.name;
                              _originCtrl.text = sup.originLocation;
                              _settlement = sup.isCommission
                                  ? SettlementType.commission
                                  : SettlementType.cash;
                              _commissionCtrl.text =
                                  sup.defaultCommissionPercent.toStringAsFixed(0);
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _vehicleCtrl,
                            decoration:
                                const InputDecoration(labelText: 'Vehicle No.'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _originCtrl,
                            decoration:
                                const InputDecoration(labelText: 'Origin'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Divider(),
                    const Text('Item Details',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _speciesCtrl,
                      decoration:
                          const InputDecoration(labelText: 'Fish Species'),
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
                            decoration:
                                const InputDecoration(labelText: 'Weight (kg)'),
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
                          label: const Text('Add Item'),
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
                                      '${i.species} • ${i.totalBoxes} boxes • ${i.weightKg}kg'),
                                  onDeleted: () =>
                                      setState(() => _pendingItems.remove(i)),
                                ))
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Recorded LRs (${market.consignments.length})',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...market.consignments.map((c) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const Icon(Icons.receipt_long,
                        color: AppTheme.deepTeal),
                    title: Text(
                        '${c.lrNumber.isNotEmpty ? 'LR ${c.lrNumber} • ' : ''}${c.vehicleNumber}'),
                    subtitle: Text(
                        '${c.supplierName} (${c.originLocation}) • ${c.items.length} items'),
                  ),
                )),
          ],
        ),
      ),
    );
  }
}
