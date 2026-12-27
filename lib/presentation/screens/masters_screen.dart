import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/market/market_operations_service.dart';
import '../../core/market/masters_service.dart';
import '../../core/theme/app_theme.dart';
import '../../data/local/local_wholesale_repository.dart';

class MastersScreen extends StatefulWidget {
  const MastersScreen({super.key});

  @override
  State<MastersScreen> createState() => _MastersScreenState();
}

class _MastersScreenState extends State<MastersScreen> {
  final _unitNameCtrl = TextEditingController();
  final _unitKgCtrl = TextEditingController(text: '25');
  final _originNameCtrl = TextEditingController();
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
    _originNameCtrl.dispose();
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
    if (!masters.mainCustomers.any((c) => c.id == _selectedMainId)) {
      _selectedMainId = masters.mainCustomers.firstOrNull?.id;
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
                Tab(icon: Icon(Icons.local_shipping), text: 'Suppliers'),
                Tab(icon: Icon(Icons.location_on), text: 'Origins'),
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
                              const SizedBox(height: 12),
                              ElevatedButton.icon(
                                onPressed: () async {
                                  if (_itemNameCtrl.text.trim().isEmpty) return;
                                  await masters.addFishItem(
                                      _itemNameCtrl.text, 25, 0);
                                  _itemNameCtrl.clear();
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
                              trailing: Wrap(
                                spacing: 4,
                                children: [
                                  IconButton(
                                    tooltip: 'Edit Fish',
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () {
                                      final ctrl =
                                          TextEditingController(text: i.name);
                                      showDialog(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: const Text('Edit Fish Name'),
                                          content: TextField(
                                            controller: ctrl,
                                            decoration: const InputDecoration(
                                                labelText: 'Fish Name'),
                                          ),
                                          actions: [
                                            TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx),
                                                child: const Text('Cancel')),
                                            ElevatedButton(
                                              onPressed: () async {
                                                await masters.updateFishItem(
                                                    i.id, ctrl.text);
                                                if (ctx.mounted) {
                                                  Navigator.pop(ctx);
                                                }
                                              },
                                              child: const Text('Save'),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    tooltip: 'Delete Fish',
                                    icon: const Icon(Icons.delete_outline,
                                        color: Colors.red),
                                    onPressed: () async {
                                      final market = context
                                          .read<MarketOperationsService>();
                                      final repo = context
                                          .read<LocalWholesaleRepository>();
                                      final nameLower = i.name.toLowerCase();
                                      final hasConsignmentTx =
                                          market.consignments.any((c) => c.items
                                              .any((item) => item.species
                                                  .toLowerCase()
                                                  .contains(nameLower)));
                                      final hasInvoiceTx = repo.invoices.any(
                                          (inv) => inv.species
                                              .toLowerCase()
                                              .contains(nameLower));
                                      if (hasConsignmentTx || hasInvoiceTx) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                                'Cannot delete: transactions exist under this fish.'),
                                            backgroundColor: Colors.red,
                                          ),
                                        );
                                        return;
                                      }
                                      await masters.deleteFishItem(i.id);
                                    },
                                  ),
                                ],
                              ),
                            ),
                          )),
                    ],
                  ),
                ),

                // Tab 2: Suppliers & Commission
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
                                      onChanged: (v) =>
                                          setState(() => _supIsCommission = v),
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
                              trailing: Wrap(
                                spacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Chip(
                                    label: Text(s.isCommission
                                        ? 'Comm ${s.defaultCommissionPercent.toStringAsFixed(0)}%'
                                        : 'Cash'),
                                  ),
                                  IconButton(
                                    tooltip: 'Edit Supplier',
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () {
                                      final nCtrl =
                                          TextEditingController(text: s.name);
                                      final pCtrl =
                                          TextEditingController(text: s.phone);
                                      final oCtrl = TextEditingController(
                                          text: s.originLocation);
                                      showDialog(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: const Text('Edit Supplier'),
                                          content: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              TextField(
                                                  controller: nCtrl,
                                                  decoration:
                                                      const InputDecoration(
                                                          labelText: 'Name')),
                                              const SizedBox(height: 8),
                                              TextField(
                                                  controller: pCtrl,
                                                  decoration:
                                                      const InputDecoration(
                                                          labelText: 'Phone')),
                                              const SizedBox(height: 8),
                                              TextField(
                                                  controller: oCtrl,
                                                  decoration:
                                                      const InputDecoration(
                                                          labelText: 'Origin')),
                                            ],
                                          ),
                                          actions: [
                                            TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx),
                                                child: const Text('Cancel')),
                                            ElevatedButton(
                                              onPressed: () async {
                                                await masters.updateSupplier(
                                                  id: s.id,
                                                  name: nCtrl.text,
                                                  phone: pCtrl.text,
                                                  originLocation: oCtrl.text,
                                                  isCommission: s.isCommission,
                                                  commissionPercent: s
                                                      .defaultCommissionPercent,
                                                );
                                                if (ctx.mounted) {
                                                  Navigator.pop(ctx);
                                                }
                                              },
                                              child: const Text('Save'),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    tooltip: 'Delete Supplier',
                                    icon: const Icon(Icons.delete_outline,
                                        color: Colors.red),
                                    onPressed: () async {
                                      final hasTx = context
                                          .read<MarketOperationsService>()
                                          .consignments
                                          .any((c) =>
                                              c.supplierName.toLowerCase() ==
                                              s.name.toLowerCase());
                                      if (hasTx) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                                'Cannot delete: transactions exist under this supplier.'),
                                            backgroundColor: Colors.red,
                                          ),
                                        );
                                        return;
                                      }
                                      await masters.deleteSupplier(s.id);
                                    },
                                  ),
                                ],
                              ),
                            ),
                          )),
                    ],
                  ),
                ),

                // Tab 3: Origins Master
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _originNameCtrl,
                                  decoration: const InputDecoration(
                                      labelText: 'Origin Name (e.g. Goa)'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              ElevatedButton.icon(
                                onPressed: () async {
                                  if (_originNameCtrl.text.trim().isEmpty) {
                                    return;
                                  }
                                  await masters.addOrigin(_originNameCtrl.text);
                                  _originNameCtrl.clear();
                                },
                                icon: const Icon(Icons.add),
                                label: const Text('Add'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      ...masters.origins.map((o) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: const Icon(Icons.location_on,
                                  color: AppTheme.deepTeal),
                              title: Text(o,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              trailing: Wrap(
                                spacing: 4,
                                children: [
                                  IconButton(
                                    tooltip: 'Edit Origin',
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () {
                                      final ctrl =
                                          TextEditingController(text: o);
                                      showDialog(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: const Text('Edit Origin'),
                                          content: TextField(
                                            controller: ctrl,
                                            decoration: const InputDecoration(
                                                labelText: 'Origin Name'),
                                          ),
                                          actions: [
                                            TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx),
                                                child: const Text('Cancel')),
                                            ElevatedButton(
                                              onPressed: () async {
                                                try {
                                                  await masters.updateOrigin(
                                                      o, ctrl.text);
                                                } on StateError catch (e) {
                                                  if (!ctx.mounted) return;
                                                  ScaffoldMessenger.of(ctx)
                                                      .showSnackBar(SnackBar(
                                                    content: Text(e.message),
                                                    backgroundColor: Colors.red,
                                                  ));
                                                  return;
                                                }
                                                if (ctx.mounted) {
                                                  Navigator.pop(ctx);
                                                }
                                              },
                                              child: const Text('Save'),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    tooltip: 'Delete Origin',
                                    icon: const Icon(Icons.delete_outline,
                                        color: Colors.red),
                                    onPressed: () async {
                                      final hasTx = context
                                          .read<MarketOperationsService>()
                                          .consignments
                                          .any((c) =>
                                              c.originLocation.toLowerCase() ==
                                              o.toLowerCase());
                                      if (hasTx) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                                'Cannot delete: vehicles exist under this origin.'),
                                            backgroundColor: Colors.red,
                                          ),
                                        );
                                        return;
                                      }
                                      await masters.deleteOrigin(o);
                                    },
                                  ),
                                ],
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
                              subtitle:
                                  Text(c.phone.isEmpty ? 'No phone' : c.phone),
                              trailing: Wrap(
                                spacing: 4,
                                children: [
                                  IconButton(
                                    tooltip: 'Edit Main Customer',
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () {
                                      final nCtrl =
                                          TextEditingController(text: c.name);
                                      final pCtrl =
                                          TextEditingController(text: c.phone);
                                      showDialog(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title:
                                              const Text('Edit Main Customer'),
                                          content: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              TextField(
                                                  controller: nCtrl,
                                                  decoration:
                                                      const InputDecoration(
                                                          labelText: 'Name')),
                                              const SizedBox(height: 8),
                                              TextField(
                                                  controller: pCtrl,
                                                  decoration:
                                                      const InputDecoration(
                                                          labelText: 'Phone')),
                                            ],
                                          ),
                                          actions: [
                                            TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx),
                                                child: const Text('Cancel')),
                                            ElevatedButton(
                                              onPressed: () async {
                                                await masters
                                                    .updateMainCustomer(c.id,
                                                        nCtrl.text, pCtrl.text);
                                                if (ctx.mounted) {
                                                  Navigator.pop(ctx);
                                                }
                                              },
                                              child: const Text('Save'),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    tooltip: 'Delete Main Customer',
                                    icon: const Icon(Icons.delete_outline,
                                        color: Colors.red),
                                    onPressed: () async {
                                      final hasSub = masters.subCustomers
                                          .any((s) => s.mainCustomerId == c.id);
                                      final hasInv = context
                                          .read<LocalWholesaleRepository>()
                                          .invoices
                                          .any((inv) => inv.customerName
                                              .toLowerCase()
                                              .contains(c.name.toLowerCase()));
                                      if (hasSub || hasInv) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                                'Cannot delete: sub-customers or invoices exist.'),
                                            backgroundColor: Colors.red,
                                          ),
                                        );
                                        return;
                                      }
                                      await masters.deleteMainCustomer(c.id);
                                    },
                                  ),
                                ],
                              ),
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
                                  isExpanded: true,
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
                            subtitle: Text('Under: ${parent?.name ?? 'Main'}'),
                            trailing: Wrap(
                              spacing: 4,
                              children: [
                                IconButton(
                                  tooltip: 'Edit Sub-Customer',
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: () {
                                    final nCtrl =
                                        TextEditingController(text: s.name);
                                    final pCtrl =
                                        TextEditingController(text: s.phone);
                                    showDialog(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                        title: const Text('Edit Sub-Customer'),
                                        content: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            TextField(
                                                controller: nCtrl,
                                                decoration:
                                                    const InputDecoration(
                                                        labelText: 'Name')),
                                            const SizedBox(height: 8),
                                            TextField(
                                                controller: pCtrl,
                                                decoration:
                                                    const InputDecoration(
                                                        labelText: 'Phone')),
                                          ],
                                        ),
                                        actions: [
                                          TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(ctx),
                                              child: const Text('Cancel')),
                                          ElevatedButton(
                                            onPressed: () async {
                                              await masters.updateSubCustomer(
                                                  s.id, nCtrl.text, pCtrl.text);
                                              if (ctx.mounted) {
                                                Navigator.pop(ctx);
                                              }
                                            },
                                            child: const Text('Save'),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                                IconButton(
                                  tooltip: 'Delete Sub-Customer',
                                  icon: const Icon(Icons.delete_outline,
                                      color: Colors.red),
                                  onPressed: () async {
                                    final hasInv = context
                                        .read<LocalWholesaleRepository>()
                                        .invoices
                                        .any((inv) => inv.customerName
                                            .toLowerCase()
                                            .contains(s.name.toLowerCase()));
                                    if (hasInv) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                              'Cannot delete: invoices exist under this sub-customer.'),
                                          backgroundColor: Colors.red,
                                        ),
                                      );
                                      return;
                                    }
                                    await masters.deleteSubCustomer(s.id);
                                  },
                                ),
                              ],
                            ),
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
