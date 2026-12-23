import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/market/masters_service.dart';
import '../../core/theme/app_theme.dart';

class MastersScreen extends StatefulWidget {
  const MastersScreen({super.key});

  @override
  State<MastersScreen> createState() => _MastersScreenState();
}

class _MastersScreenState extends State<MastersScreen> {
  final _itemNameCtrl = TextEditingController();
  final _itemKgCtrl = TextEditingController(text: '25');
  final _itemPriceCtrl = TextEditingController();

  final _mainNameCtrl = TextEditingController();
  final _mainPhoneCtrl = TextEditingController();

  final _subNameCtrl = TextEditingController();
  final _subPhoneCtrl = TextEditingController();
  String? _selectedMainId;

  @override
  void dispose() {
    _itemNameCtrl.dispose();
    _itemKgCtrl.dispose();
    _itemPriceCtrl.dispose();
    _mainNameCtrl.dispose();
    _mainPhoneCtrl.dispose();
    _subNameCtrl.dispose();
    _subPhoneCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final masters = context.watch<MastersService>();
    if (_selectedMainId == null && masters.mainCustomers.isNotEmpty) {
      _selectedMainId = masters.mainCustomers.first.id;
    }

    return SizedBox.expand(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Masters (Items, Customers & Sub-Customers)',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppTheme.textDark,
              ),
            ),
            const SizedBox(height: 12),

            // 1. Fish Item Master
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('1. Fish Item Master',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _itemNameCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Fish Name (e.g. Pomfret)'),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _itemKgCtrl,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'kg / Box'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _itemPriceCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                                labelText: 'Bottom ₹/kg'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: () async {
                        final kg = double.tryParse(_itemKgCtrl.text) ?? 25;
                        final price =
                            double.tryParse(_itemPriceCtrl.text) ?? 200;
                        if (_itemNameCtrl.text.trim().isEmpty) return;
                        await masters.addFishItem(
                            _itemNameCtrl.text, kg, price);
                        _itemNameCtrl.clear();
                        _itemPriceCtrl.clear();
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Add Fish Item'),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: masters.items
                          .map((i) => Chip(
                                label: Text(
                                    '${i.name} (${i.defaultKgPerBox.toStringAsFixed(0)}kg/box)'),
                              ))
                          .toList(),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // 2. Main Customer Master
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('2. Main Customer Master',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _mainNameCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Main Customer Name'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _mainPhoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration:
                          const InputDecoration(labelText: 'Phone Number'),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: () async {
                        if (_mainNameCtrl.text.trim().isEmpty) return;
                        await masters.addMainCustomer(
                            _mainNameCtrl.text, _mainPhoneCtrl.text);
                        _mainNameCtrl.clear();
                        _mainPhoneCtrl.clear();
                      },
                      icon: const Icon(Icons.person_add),
                      label: const Text('Add Main Customer'),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: masters.mainCustomers
                          .map((c) => Chip(label: Text(c.name)))
                          .toList(),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // 3. Sub-Customer Master
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('3. Sub-Customer Master',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    if (masters.mainCustomers.isNotEmpty)
                      DropdownButtonFormField<String>(
                        value: _selectedMainId,
                        decoration: const InputDecoration(
                            labelText: 'Under Main Customer'),
                        items: masters.mainCustomers
                            .map((c) => DropdownMenuItem(
                                value: c.id, child: Text(c.name)))
                            .toList(),
                        onChanged: (v) => setState(() => _selectedMainId = v),
                      ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _subNameCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Sub-Customer Name'),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: () async {
                        if (_selectedMainId == null ||
                            _subNameCtrl.text.trim().isEmpty) return;
                        await masters.addSubCustomer(_selectedMainId!,
                            _subNameCtrl.text, _subPhoneCtrl.text);
                        _subNameCtrl.clear();
                        _subPhoneCtrl.clear();
                      },
                      icon: const Icon(Icons.group_add),
                      label: const Text('Add Sub-Customer'),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: masters.subCustomers.map((s) {
                        final parent = masters.mainCustomers
                            .where((m) => m.id == s.mainCustomerId)
                            .firstOrNull;
                        return Chip(
                          label: Text('${parent?.name ?? ''} → ${s.name}'),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
