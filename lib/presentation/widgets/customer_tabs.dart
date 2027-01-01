import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/auth/user_directory_service.dart';
import '../../core/market/billing_service.dart';
import '../../core/market/masters_service.dart';
import 'master_list.dart';
import 'ui_kit.dart';

/// Areas customers belong to, and who collects payments in each of them.
class LocationsTab extends StatefulWidget {
  const LocationsTab({super.key});

  @override
  State<LocationsTab> createState() => _LocationsTabState();
}

class _LocationsTabState extends State<LocationsTab>
    with AutomaticKeepAliveClientMixin {
  final _name = TextEditingController();
  Set<String> _collectorIds = {};

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final masters = context.read<MastersService>();
    final saved = await trySave(
        context,
        () =>
            masters.saveLocation(name: _name.text, collectorIds: _collectorIds),
        'Location saved');
    if (!saved || !mounted) return;
    _name.clear();
    setState(() => _collectorIds = {});
  }

  void _edit(LocationMaster location) {
    final masters = context.read<MastersService>();
    final name = TextEditingController(text: location.name);
    // People who may no longer collect are dropped on the next save.
    final possible =
        context.read<UserDirectoryService>().collectors.map((u) => u.id);
    final picked = location.collectorIds.where(possible.contains).toSet();
    showFormDialog(
      context,
      title: 'Edit Location',
      fields: (setState) => [
        NameField(name, 'Location Name'),
        _CollectorPicker(picked: picked, onChanged: () => setState(() {})),
      ],
      onSave: () async {
        await masters.saveLocation(
            id: location.id, name: name.text, collectorIds: picked);
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final masters = context.watch<MastersService>();
    final dir = context.watch<UserDirectoryService>();
    return FormAndList(
      form: FormCard(title: 'Add Location', children: [
        NameField(_name, 'Location Name'),
        _CollectorPicker(
            picked: _collectorIds, onChanged: () => setState(() {})),
        ElevatedButton.icon(
          onPressed: _add,
          icon: const Icon(Icons.add_location_alt_outlined),
          label: const Text('Save Location'),
        ),
      ]),
      list: SearchList<LocationMaster>(
        items: masters.locations,
        searchText: (l) => l.name,
        empty: 'No locations yet. Add one before the first customer.',
        itemBuilder: (l) {
          final customers =
              masters.mainCustomers.where((c) => c.locationId == l.id).length;
          return MasterCard(
            kind: 'Location',
            name: l.name,
            note: [
              counted(customers, 'customer'),
              l.collectorIds.isEmpty
                  ? 'No collector'
                  : l.collectorIds
                      .map((id) => dir.userById(id)?.name ?? '-')
                      .join(', '),
            ].join(' • '),
            alert: l.collectorIds.isEmpty,
            icon: Icons.map_outlined,
            onEdit: () => _edit(l),
            blocked: () =>
                customers > 0 ? 'customers exist in this location' : null,
            onDelete: () => masters.deleteLocation(l.id),
          );
        },
      ),
    );
  }
}

/// Changes [picked] directly.
class _CollectorPicker extends StatelessWidget {
  final Set<String> picked;
  final VoidCallback onChanged;
  const _CollectorPicker({required this.picked, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final collectors = context.watch<UserDirectoryService>().collectors;
    if (collectors.isEmpty) {
      return const EmptyNote(
          'No payment collectors yet. Create a user with the Payment Collector role.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Who collects payments here?'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final u in collectors)
              FilterChip(
                label: Text(u.name),
                selected: picked.contains(u.id),
                onSelected: (v) {
                  v ? picked.add(u.id) : picked.remove(u.id);
                  onChanged();
                },
              ),
          ],
        ),
      ],
    );
  }
}

class MainCustomersTab extends StatefulWidget {
  const MainCustomersTab({super.key});

  @override
  State<MainCustomersTab> createState() => _MainCustomersTabState();
}

class _MainCustomersTabState extends State<MainCustomersTab>
    with AutomaticKeepAliveClientMixin {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  String? _locationId;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save(String name, String phone, String? locationId,
      {MainCustomerMaster? old}) async {
    final masters = context.read<MastersService>();
    if (name.trim().isEmpty) throw StateError('Enter the customer name.');
    if (masters.locations.isEmpty) {
      throw StateError('Add a location in the Locations tab first.');
    }
    if (!masters.locations.any((l) => l.id == locationId)) {
      throw StateError('Select the location.');
    }
    // Balances are kept by name, so a new name would leave them behind.
    if (old != null &&
        name.trim().toLowerCase() != old.name.toLowerCase() &&
        context.read<BillingService>().hasHistory(old.name)) {
      throw StateError('Cannot rename: bills or payments exist.');
    }
    await masters.saveMainCustomer(
        id: old?.id, name: name, phone: phone, locationId: locationId!);
  }

  Future<void> _add() async {
    final saved = await trySave(context,
        () => _save(_name.text, _phone.text, _locationId), 'Customer saved');
    if (!saved) return;
    _name.clear();
    _phone.clear();
  }

  void _edit(MainCustomerMaster c) {
    final name = TextEditingController(text: c.name);
    final phone = TextEditingController(text: c.phone);
    String? locationId = c.locationId;
    showFormDialog(
      context,
      title: 'Edit Main Customer',
      fields: (setState) => [
        NameField(name, 'Name'),
        PhoneField(phone),
        _LocationField(
            value: locationId,
            onChanged: (v) => setState(() => locationId = v)),
      ],
      onSave: () async {
        await _save(name.text, phone.text, locationId, old: c);
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final masters = context.watch<MastersService>();
    return FormAndList(
      form: FormCard(title: 'Add Main Customer', children: [
        NameField(_name, 'Main Customer Name'),
        PhoneField(_phone),
        // Stays picked: customers are usually added area by area.
        _LocationField(
            value: _locationId,
            onChanged: (v) => setState(() => _locationId = v)),
        ElevatedButton.icon(
          onPressed: _add,
          icon: const Icon(Icons.person_add_outlined),
          label: const Text('Save Main Customer'),
        ),
      ]),
      list: SearchList<MainCustomerMaster>(
        items: masters.mainCustomers,
        hint: 'Search name, phone or location',
        searchText: (c) =>
            '${c.name} ${c.phone} ${masters.locationById(c.locationId)?.name ?? 'No location'}',
        empty: 'No customers yet.',
        itemBuilder: (c) {
          final location = masters.locationById(c.locationId);
          return MasterCard(
            kind: 'Main Customer',
            name: c.name,
            note: [
              location?.name ?? 'No location',
              c.phone.isEmpty ? 'No phone' : c.phone,
            ].join(' • '),
            alert: location == null,
            icon: Icons.store_outlined,
            onEdit: () => _edit(c),
            blocked: () =>
                masters.subCustomers.any((s) => s.mainCustomerId == c.id) ||
                        context.read<BillingService>().hasHistory(c.name)
                    ? 'sub-customers, bills or payments exist'
                    : null,
            onDelete: () => masters.deleteMainCustomer(c.id),
          );
        },
      ),
    );
  }
}

class SubCustomersTab extends StatefulWidget {
  const SubCustomersTab({super.key});

  @override
  State<SubCustomersTab> createState() => _SubCustomersTabState();
}

class _SubCustomersTabState extends State<SubCustomersTab>
    with AutomaticKeepAliveClientMixin {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  String? _mainId;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final masters = context.read<MastersService>();
    final saved = await trySave(context, () async {
      final main = masters.mainCustomers.where((m) => m.id == _mainId);
      if (main.isEmpty) throw StateError('Select the main customer.');
      await masters.addSubCustomer(main.first.id, _name.text, _phone.text);
    }, 'Sub-customer saved');
    if (!saved) return;
    _name.clear();
    _phone.clear();
  }

  bool _hasHistory(MainCustomerMaster? main, SubCustomerMaster s) =>
      main != null &&
      context.read<BillingService>().hasHistory('${main.name} → ${s.name}');

  void _edit(MainCustomerMaster? main, SubCustomerMaster s) {
    final masters = context.read<MastersService>();
    final name = TextEditingController(text: s.name);
    final phone = TextEditingController(text: s.phone);
    showFormDialog(
      context,
      title: 'Edit Sub-Customer',
      fields: (_) => [NameField(name, 'Name'), PhoneField(phone)],
      onSave: () async {
        if (name.text.trim().toLowerCase() != s.name.toLowerCase() &&
            _hasHistory(main, s)) {
          return 'Cannot rename: bills or payments exist.';
        }
        await masters.updateSubCustomer(s.id, name.text, phone.text);
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final masters = context.watch<MastersService>();
    final mains = {for (final m in masters.mainCustomers) m.id: m};
    return FormAndList(
      form: FormCard(title: 'Add Sub-Customer', children: [
        PickField(
          label: 'Under Main Customer',
          value: _mainId,
          options: [
            for (final m in mains.values) (id: m.id, title: m.name, note: ''),
          ],
          onPicked: (v) => setState(() => _mainId = v),
        ),
        NameField(_name, 'Sub-Customer Name'),
        PhoneField(_phone),
        ElevatedButton.icon(
          onPressed: _add,
          icon: const Icon(Icons.group_add_outlined),
          label: const Text('Save Sub-Customer'),
        ),
      ]),
      list: SearchList<SubCustomerMaster>(
        items: masters.subCustomers,
        hint: 'Search sub-customer or main customer',
        searchText: (s) =>
            '${s.name} ${s.phone} ${mains[s.mainCustomerId]?.name}',
        empty: 'No sub-customers yet.',
        itemBuilder: (s) {
          final main = mains[s.mainCustomerId];
          return MasterCard(
            kind: 'Sub-Customer',
            name: s.name,
            note: [
              'Under ${main?.name ?? '-'}',
              if (s.phone.isNotEmpty) s.phone,
            ].join(' • '),
            icon: Icons.group_outlined,
            onEdit: () => _edit(main, s),
            blocked: () =>
                _hasHistory(main, s) ? 'bills or payments exist' : null,
            onDelete: () => masters.deleteSubCustomer(s.id),
          );
        },
      ),
    );
  }
}

class _LocationField extends StatelessWidget {
  final String? value;
  final ValueChanged<String?> onChanged;
  const _LocationField({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final locations = context.watch<MastersService>().locations;
    return DropdownButtonFormField<String>(
      isExpanded: true,
      value: locations.any((l) => l.id == value) ? value : null,
      decoration: const InputDecoration(labelText: 'Location'),
      items: [
        for (final l in locations)
          DropdownMenuItem(value: l.id, child: Text(l.name)),
      ],
      onChanged: onChanged,
    );
  }
}
