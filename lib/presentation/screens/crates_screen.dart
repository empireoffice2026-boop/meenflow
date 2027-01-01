import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/auth/user_directory_service.dart';
import '../../core/market/crate_service.dart';
import '../../core/market/masters_service.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/lr_entry.dart';
import '../widgets/box_widgets.dart';
import '../widgets/ui_kit.dart';

/// For the person who keeps the boxes: the boxes the fish went out in, the
/// company's own numbered crates, and suppliers' boxes to be returned.
class CratesScreen extends StatelessWidget {
  const CratesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final toReturn = context
        .watch<CrateService>()
        .supplierBoxes
        .fold<int>(0, (sum, b) => sum + b.pending);
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          ColoredBox(
            color: Colors.white,
            child: TabBar(
              isScrollable: MediaQuery.sizeOf(context).width < 420,
              tabAlignment: MediaQuery.sizeOf(context).width < 420
                  ? TabAlignment.start
                  : TabAlignment.fill,
              tabs: [
                const Tab(text: 'Fish Boxes'),
                const Tab(text: 'Numbered Crates'),
                Tab(text: 'Supplier Boxes ($toReturn)'),
              ],
            ),
          ),
          const Expanded(
            child: TabBarView(
                children: [FishBoxesTab(), _OurCrates(), _SupplierBoxesList()]),
          ),
        ],
      ),
    );
  }
}

class _OurCrates extends StatefulWidget {
  const _OurCrates();

  @override
  State<_OurCrates> createState() => _OurCratesState();
}

class _OurCratesState extends State<_OurCrates>
    with AutomaticKeepAliveClientMixin {
  final _countCtrl = TextEditingController();
  final Set<String> _picked = {};

  /// Null shows all crates.
  CrateStatus? _filter;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _countCtrl.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final crates = context.read<CrateService>();
    final count = int.tryParse(_countCtrl.text.trim()) ?? 0;
    if (count <= 0 || count > CrateService.maxBatch) {
      showMessage(context, 'Enter 1 to ${CrateService.maxBatch} crates',
          error: true);
      return;
    }
    await crates.addCratesBatch(count);
    _countCtrl.clear();
    if (mounted) showMessage(context, '${counted(count, 'crate')} added');
  }

  Future<void> _give(List<String> ids) async {
    final salespeople = context.read<UserDirectoryService>().salespeople;
    if (salespeople.isEmpty) {
      showMessage(context, 'Create a Salesperson user first.', error: true);
      return;
    }
    final crates = context.read<CrateService>();
    final labels = context.read<MastersService>().customerLabels;
    final names = {for (final u in salespeople) u.name};
    var salesperson = names.length == 1 ? names.single : null;
    var customer = '';
    final given = await showFormDialog(
      context,
      title: ids.length == 1
          ? 'Give ${ids.single}'
          : 'Give ${counted(ids.length, 'crate')}',
      save: 'Give',
      fields: (setState) => [
        PickField(
          label: 'Salesperson',
          value: salesperson,
          options: [for (final n in names) (id: n, title: n, note: '')],
          onPicked: (v) => setState(() => salesperson = v),
        ),
        PickField(
          label: 'For Customer (optional)',
          value: customer,
          options: [
            (id: '', title: 'Not decided', note: ''),
            for (final c in labels) (id: c, title: c, note: ''),
          ],
          onPicked: (v) => setState(() => customer = v),
        ),
      ],
      onSave: () async {
        if (salesperson == null) return 'Select the salesperson';
        await crates.giveCrates(ids,
            salesperson: salesperson!, customer: customer);
        return null;
      },
    );
    if (given && mounted) setState(_picked.clear);
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    try {
      await action();
      if (!mounted) return;
      setState(_picked.clear);
      showMessage(context, done);
    } on StateError catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    }
  }

  Future<void> _delete(List<String> ids) async {
    final crates = context.read<CrateService>();
    final what = counted(ids.length, 'crate');
    final sure = await confirm(context,
        title: 'Delete $what?',
        text: 'For crates that are broken, lost or added by mistake.',
        yes: 'Delete',
        no: 'Keep');
    if (sure) await _run(() => crates.deleteCrates(ids), '$what deleted');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final service = context.watch<CrateService>();
    final all = service.crates;
    List<NumberedCrate> having(CrateStatus s) =>
        all.where((c) => c.status == s).toList();
    final free = having(CrateStatus.available);
    final out = having(CrateStatus.dispatched);
    final shown = _filter == null ? all : having(_filter!);
    // Another phone may have moved some of them already.
    List<String> pickedOf(List<NumberedCrate> l) => [
          for (final c in l.reversed)
            if (_picked.contains(c.id)) c.id
        ];
    final pickedFree = pickedOf(free);
    final pickedOut = pickedOf(out);
    final allPicked =
        shown.isNotEmpty && shown.every((c) => _picked.contains(c.id));

    return FormAndList(
      form: FormCard(
        title: 'Add Crates',
        children: [
          const Text('New crates are numbered automatically (CR-).',
              style: TextStyle(color: AppTheme.textMuted)),
          NumberField(_countCtrl, 'No. of Crates'),
          ElevatedButton.icon(
            onPressed: _add,
            icon: const Icon(Icons.add),
            label: const Text('Generate'),
          ),
        ],
      ),
      list: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (name, status, count) in [
                ('All', null, all.length),
                ('Available', CrateStatus.available, free.length),
                ('Given', CrateStatus.dispatched, out.length),
              ])
                ChoiceChip(
                  label: Text('$name ($count)'),
                  selected: _filter == status,
                  onSelected: (_) => setState(() => _filter = status),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (shown.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton(
                  onPressed: () => setState(() => allPicked
                      ? _picked.clear()
                      : _picked.addAll(shown.map((c) => c.id))),
                  child: Text(allPicked ? 'Clear ticks' : 'Tick all'),
                ),
                if (pickedFree.isEmpty && pickedOut.isEmpty)
                  const Text('Tick crates to give or collect.',
                      style: TextStyle(color: AppTheme.textMuted)),
                if (pickedFree.isNotEmpty) ...[
                  ElevatedButton.icon(
                    onPressed: () => _give(pickedFree),
                    icon: const Icon(Icons.outbox, size: 18),
                    label: Text('Give ${pickedFree.length} to Salesperson'),
                  ),
                  OutlinedButton(
                    onPressed: () => _delete(pickedFree),
                    child: Text('Delete ${pickedFree.length}'),
                  ),
                ],
                if (pickedOut.isNotEmpty)
                  ElevatedButton.icon(
                    onPressed: () => _run(
                        () => service.collectCrates(pickedOut),
                        '${counted(pickedOut.length, 'crate')} collected'),
                    icon: const Icon(Icons.move_to_inbox, size: 18),
                    label: Text('Collect ${pickedOut.length} back'),
                  ),
              ],
            ),
          const SizedBox(height: 10),
          SearchList<NumberedCrate>(
            items: shown,
            hint: 'Search crate, salesperson or customer',
            searchText: (c) => '${c.crateNumber} ${c.assignedTo ?? ''}',
            empty: 'No crates here.',
            itemBuilder: (c) {
              final isFree = c.status == CrateStatus.available;
              return Card(
                child: CheckboxListTile(
                  value: _picked.contains(c.id),
                  onChanged: (v) => setState(() =>
                      v == true ? _picked.add(c.id) : _picked.remove(c.id)),
                  secondary: Icon(
                      isFree ? Icons.inventory_2_outlined : Icons.outbox,
                      color: isFree ? AppTheme.okText : AppTheme.dueText),
                  title: Text(c.crateNumber,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(isFree
                      ? 'In the company'
                      : 'With ${c.assignedTo ?? '-'} since ${formatDay(c.updatedAt)}'),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SupplierBoxesList extends StatelessWidget {
  const _SupplierBoxesList();

  Future<void> _return(BuildContext context, SupplierBoxes b) async {
    final crates = context.read<CrateService>();
    final count = TextEditingController(text: '${b.pending}');
    await showFormDialog(
      context,
      title: 'Return ${b.code} to ${b.supplierName}',
      save: 'Return',
      fields: (_) => [NumberField(count, 'Boxes returned (of ${b.pending})')],
      onSave: () async {
        await crates.returnSupplierBoxes(
            b.id, int.tryParse(count.text.trim()) ?? 0);
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: SearchList<SupplierBoxes>(
              items: context.watch<CrateService>().supplierBoxes,
              hint: 'Search box code, supplier or LR',
              searchText: (b) => '${b.code} ${b.supplierName} ${b.source}',
              empty:
                  'No supplier boxes yet. Intake enters the box code and count when a vehicle arrives.',
              itemBuilder: (b) => Card(
                child: ListTile(
                  title: Text('${b.code} • ${b.supplierName}',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${b.source} • ${formatDay(b.receivedAt)}\n'
                      'Received ${b.boxes} • Returned ${b.returnedBoxes} • Left ${b.pending}'),
                  isThreeLine: true,
                  trailing: b.pending == 0
                      ? const Icon(Icons.check_circle,
                          color: AppTheme.okText, semanticLabel: 'All returned')
                      : OutlinedButton(
                          onPressed: () => _return(context, b),
                          child: const Text('Return'),
                        ),
                ),
              ),
            ),
          ),
        ),
      );
}
