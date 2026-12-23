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
  final _unitNameCtrl = TextEditingController();
  final _unitKgCtrl = TextEditingController(text: '25');
  final _supNameCtrl = TextEditingController();
  final _supPhoneCtrl = TextEditingController();
  final _supOriginCtrl = TextEditingController();
  final _supCommCtrl = TextEditingController(text: '6');
  bool _supIsCommission = true;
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
    _unitNameCtrl.dispose();
    _unitKgCtrl.dispose();
    _supNameCtrl.dispose();
    _supPhoneCtrl.dispose();
    _supOriginCtrl.dispose();
    _supCommCtrl.dispose();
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

    return DefaultTabController(
      length: 5,
      child: Column(
        children: [
          Container(
            color: Colors.white,
            child: const TabBar(
              isScrollable: true,
              labelColor: AppTheme.deepTeal,
              unselectedLabelColor: AppTheme.textMuted,
              indicatorColor: AppTheme.deepTeal,
              tabs: [
                Tab(icon: Icon(Icons.set_meal), text: 'Fish Items'),
                Tab(icon: Icon(Icons.straighten), text: 'Units'),
                Tab(icon: Icon(Icons.local_shipping), text: 'Suppliers'),
                Tab(icon: Icon(Icons.store), text: 'Main Customers'),
                Tab(icon: Icon(Icons.group), text: 'Sub-Customers'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                // Tab 1: Fish Items
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Add Fish Item Master',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(height: 12),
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
                                      decoration: const InputDecoration(
                                          labelText: 'kg / Box'),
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
                              const SizedBox(height: 12),
                              ElevatedButton.icon(
                                onPressed: () async {
                                  final kg =
                                      double.tryParse(_itemKgCtrl.text) ?? 25;
                                  final price =
                                      double.tryParse(_itemPriceCtrl.text) ??
                                          200;
                                  if (_itemNameCtrl.text.trim().isEmpty) return;
                                  await masters.addFishItem(
                                      _itemNameCtrl.text, kg, price);
                                  _itemNameCtrl.clear();
                                  _itemPriceCtrl.clear();
                                },
                                icon: const Icon(Icons.add),
                                label: const Text('Save Fish Item'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      ...masters.items.map((i) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: const Icon(Icons.set_meal,
                                  color: AppTheme.deepTeal),
                              title: Text(i.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              subtitle: Text(
                                  '${i.defaultKgPerBox.toStringAsFixed(0)} kg/box • Bottom ₹${i.defaultBottomPrice.toStringAsFixed(0)}/kg'),
                            ),
                          )),
                    ],
                  ),
                ),

                // Tab 2: Units (Multiple Units)
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Add Unit Master',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    flex: 2,
                                    child: TextField(
                                      controller: _unitNameCtrl,
                                      decoration: const InputDecoration(
                                          labelText: 'Unit Name'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: TextField(
                                      controller: _unitKgCtrl,
                                      keyboardType: TextInputType.number,
                                      decoration: const InputDecoration(
                                          labelText: 'Kg Eq.'),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton.icon(
                                onPressed: () async {
                                  final kg =
                                      double.tryParse(_unitKgCtrl.text) ?? 1;
                                  if (_unitNameCtrl.text.trim().isEmpty) return;
                                  await masters.addUnit(
                                      _unitNameCtrl.text, kg);
                                  _unitNameCtrl.clear();
                                },
                                icon: const Icon(Icons.add),
                                label: const Text('Save Unit'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      ...masters.units.map((u) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: const Icon(Icons.straighten,
                                  color: AppTheme.deepTeal),
                              title: Text(u.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              trailing: Text(
                                '${u.kgEquivalent.toStringAsFixed(0)} kg',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.deepTeal),
                              ),
                            ),
                          )),
                    ],
                  ),
                ),

                // Tab 3: Suppliers & Commission
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Add Supplier Master',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _supNameCtrl,
                                decoration: const InputDecoration(
                                    labelText: 'Supplier / Party Name'),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _supPhoneCtrl,
                                      keyboardType: TextInputType.phone,
                                      decoration: const InputDecoration(
                                          labelText: 'Phone'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: TextField(
                                      controller: _supOriginCtrl,
                                      decoration: const InputDecoration(
                                          labelText: 'Origin (e.g. Goa)'),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: SwitchListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: const Text('Commission'),
                                      value: _supIsCommission,
                                      onChanged: (v) => setState(
                                          () => _supIsCommission = v),
                                    ),
                                  ),
                                  if (_supIsCommission) ...[
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: TextField(
                                        controller: _supCommCtrl,
                                        keyboardType: TextInputType.number,
                                        decoration: const InputDecoration(
                                            labelText: 'Comm %'),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton.icon(
                                onPressed: () async {
                                  if (_supNameCtrl.text.trim().isEmpty) return;
                                  await masters.addSupplier(
                                    name: _supNameCtrl.text,
                                    phone: _supPhoneCtrl.text,
                                    originLocation: _supOriginCtrl.text,
                                    isCommission: _supIsCommission,
                                    commissionPercent:
                                        double.tryParse(_supCommCtrl.text) ?? 6,
                                  );
                                  _supNameCtrl.clear();
                                  _supPhoneCtrl.clear();
                                  _supOriginCtrl.clear();
                                },
                                icon: const Icon(Icons.add),
                                label: const Text('Save Supplier'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      ...masters.suppliers.map((s) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: const Icon(Icons.local_shipping,
                                  color: AppTheme.deepTeal),
                              title: Text(s.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              subtitle: Text(
                                  '${s.originLocation} • ${s.phone.isEmpty ? 'No phone' : s.phone}'),
                              trailing: Chip(
                                label: Text(s.isCommission
                                    ? 'Comm ${s.defaultCommissionPercent.toStringAsFixed(0)}%'
                                    : 'Cash'),
                              ),
                            ),
                          )),
                    ],
                  ),
                ),

                // Tab 4: Main Customers
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Add Main Customer',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _mainNameCtrl,
                                decoration: const InputDecoration(
                                    labelText: 'Main Customer Name'),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _mainPhoneCtrl,
                                keyboardType: TextInputType.phone,
                                decoration: const InputDecoration(
                                    labelText: 'Phone Number'),
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton.icon(
                                onPressed: () async {
                                  if (_mainNameCtrl.text.trim().isEmpty) return;
                                  await masters.addMainCustomer(
                                      _mainNameCtrl.text, _mainPhoneCtrl.text);
                                  _mainNameCtrl.clear();
                                  _mainPhoneCtrl.clear();
                                },
                                icon: const Icon(Icons.person_add),
                                label: const Text('Save Main Customer'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      ...masters.mainCustomers.map((c) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: const Icon(Icons.store,
                                  color: AppTheme.deepTeal),
                              title: Text(c.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              subtitle: Text(
                                  c.phone.isEmpty ? 'No phone' : c.phone),
                            ),
                          )),
                    ],
                  ),
                ),

                // Tab 3: Sub-Customers
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Add Sub-Customer',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(height: 12),
                              if (masters.mainCustomers.isNotEmpty)
                                DropdownButtonFormField<String>(
                                  value: _selectedMainId,
                                  decoration: const InputDecoration(
                                      labelText: 'Under Main Customer'),
                                  items: masters.mainCustomers
                                      .map((c) => DropdownMenuItem(
                                          value: c.id, child: Text(c.name)))
                                      .toList(),
                                  onChanged: (v) =>
                                      setState(() => _selectedMainId = v),
                                ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _subNameCtrl,
                                decoration: const InputDecoration(
                                    labelText: 'Sub-Customer Name'),
                              ),
                              const SizedBox(height: 12),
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
                                label: const Text('Save Sub-Customer'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      ...masters.subCustomers.map((s) {
                        final parent = masters.mainCustomers
                            .where((m) => m.id == s.mainCustomerId)
                            .firstOrNull;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: const Icon(Icons.group,
                                color: AppTheme.coralOrange),
                            title: Text(s.name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                            subtitle:
                                Text('Under: ${parent?.name ?? 'Main'}'),
                          ),
                        );
                      }),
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
