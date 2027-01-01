import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/auth/current_access.dart';
import '../../core/market/market_operations_service.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/lr_entry.dart';
import '../../domain/entities/role_user.dart';
import '../../domain/entities/vehicle_consignment.dart';
import '../widgets/box_widgets.dart';
import '../widgets/lot_line_form.dart';
import '../widgets/source_fields.dart';
import '../widgets/ui_kit.dart';

/// LRs are typed in from WhatsApp here. Nothing becomes stock until Intake
/// receives the vehicle.
class LRScreen extends StatefulWidget {
  const LRScreen({super.key});

  @override
  State<LRScreen> createState() => _LRScreenState();
}

class _LRScreenState extends State<LRScreen> {
  final _panes = GlobalKey<FormAndListState>();
  final _lineForm = GlobalKey<LotLineFormState>();
  final _lrCtrl = TextEditingController();
  final _source = SourceController();

  /// The number filled in by the app, as long as nobody typed another one.
  String _autoNumber = '';
  String _editingId = '';
  List<LrLine> _lines = [];
  DateTime _lrDate = DateTime.now();
  bool _saving = false;

  @override
  void dispose() {
    _lrCtrl.dispose();
    _source.dispose();
    super.dispose();
  }

  void _addLine(LotLine n) => setState(() {
        final same = _lines.indexWhere((l) =>
            l.fish == n.fish && l.kgPerBox == n.kg && l.boxType == n.boxType);
        if (same == -1) {
          _lines.add(LrLine(
              fish: n.fish,
              boxes: n.boxes,
              kgPerBox: n.kg,
              boxType: n.boxType));
        } else {
          _lines[same] =
              _lines[same].copyWith(boxes: _lines[same].boxes + n.boxes);
        }
      });

  void _clear() => setState(() {
        _editingId = '';
        _lines = [];
        _lrDate = DateTime.now();
        _autoNumber = '';
        _lrCtrl.clear();
        _source.clear();
      });

  void _edit(LrEntry lr) {
    setState(() {
      _editingId = lr.id;
      _lines = List.of(lr.lines);
      _lrDate = lr.lrDate;
      _autoNumber = '';
      _lrCtrl.text = lr.lrNumber;
      _source
        ..supplierId = null
        ..vehicle.text = lr.vehicleNumber
        ..origin.text = lr.originLocation
        ..supplier.text = lr.supplierName
        ..settlement.set(lr.settlementType, lr.commissionPercent);
    });
    _panes.currentState?.showForm();
  }

  Future<void> _save() async {
    if (_saving) return;
    final problem =
        _lrCtrl.text.trim().isEmpty ? 'Enter the LR No.' : _source.problem;
    if (problem != null) {
      showMessage(context, problem, error: true);
      return;
    }
    final form = _lineForm.currentState!;
    if ((form.hasInput || _lines.isEmpty) && !form.add()) return;
    _saving = true;
    try {
      await context.read<MarketOperationsService>().saveLr(LrEntry(
            id: _editingId,
            lrNumber: _lrCtrl.text,
            vehicleNumber: _source.vehicle.text,
            originLocation: _source.origin.text,
            supplierName: _source.supplier.text,
            settlementType: _source.settlement.type,
            commissionPercent: _source.settlement.value!,
            lrDate: _lrDate,
            lines: List.of(_lines),
          ));
      if (!mounted) return;
      _clear();
      showMessage(context, 'LR saved. It becomes stock after Intake.');
    } on StateError catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    } finally {
      _saving = false;
    }
  }

  Future<void> _delete(LrEntry lr) async {
    final market = context.read<MarketOperationsService>();
    final sure = await confirm(context,
        title: 'Delete ${lr.lrNumber}?',
        text: 'This LR has not been received yet.',
        yes: 'Delete',
        no: 'Keep');
    if (!sure) return;
    await market.deleteLr(lr.id);
    if (mounted && _editingId == lr.id) _clear();
  }

  @override
  Widget build(BuildContext context) {
    final canEnter = context.watchAccess().can(AppPermission.createLR);
    final market = context.watch<MarketOperationsService>();
    if (!canEnter) {
      return SizedBox.expand(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: _reports(market, false),
            ),
          ),
        ),
      );
    }
    if (_editingId.isEmpty && _lrCtrl.text == _autoNumber) {
      _lrCtrl.text = _autoNumber = market.nextLrNumber();
    }
    return FormAndList(
      key: _panes,
      tabs: const ('New LR', 'LR Reports'),
      form: _form(),
      list: _reports(market, true),
    );
  }

  Widget _form() {
    final boxes = _lines.fold<int>(0, (sum, l) => sum + l.boxes);
    final kg = _lines.fold<double>(0, (sum, l) => sum + l.boxes * l.kgPerBox);
    return FormCard(
      title: _editingId.isEmpty ? 'New LR' : 'Edit LR',
      trailing: _editingId.isEmpty
          ? null
          : TextButton(onPressed: _clear, child: const Text('Cancel')),
      children: [
        FieldPair(
          TextField(
            controller: _lrCtrl,
            decoration: const InputDecoration(labelText: 'LR No.'),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _lrDate,
                firstDate: DateTime(2024),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (picked != null) setState(() => _lrDate = picked);
            },
            child: InputDecorator(
              decoration: const InputDecoration(labelText: 'LR Date'),
              child: Text(formatDay(_lrDate)),
            ),
          ),
        ),
        SourceFields(_source, onChanged: () => setState(() {})),
        const Divider(height: 8),
        const Text('Fish in this LR',
            style: TextStyle(fontWeight: FontWeight.bold)),
        LotLineForm(key: _lineForm, onAdd: _addLine),
        if (_lines.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final l in _lines)
                InputChip(
                  label: Text(
                      '${l.fish} ${formatNumber(l.kgPerBox)}kg • ${boxCount(l.boxes, l.boxType)}'),
                  onDeleted: () => setState(() => _lines.remove(l)),
                ),
            ],
          ),
          Text(
              'Total: ${counted(boxes, 'box', 'boxes')} • ${formatNumber(kg)} kg',
              style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
        ElevatedButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.save),
          label: Text(_editingId.isEmpty ? 'Save LR' : 'Save Changes'),
        ),
      ],
    );
  }

  Widget _reports(MarketOperationsService market, bool canEdit) {
    final pending = market.pendingLrs;
    final lrById = {for (final l in market.lrs) l.id: l};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('Waiting for Intake (${pending.length})'),
        SearchList<LrEntry>(
          items: pending,
          hint: 'Search LR, vehicle, supplier or fish',
          searchText: (l) =>
              '${l.lrNumber} ${l.vehicleNumber} ${l.supplierName} ${l.originLocation} ${l.lines.map((i) => i.fish).join(' ')}',
          itemBuilder: (lr) => _pendingCard(lr, canEdit),
          empty: 'Nothing on the way.',
        ),
        const SizedBox(height: 20),
        SectionTitle('Received (${market.consignments.length})'),
        SearchList<VehicleConsignment>(
          items: market.consignments,
          hint: 'Search LR, vehicle, supplier or fish',
          searchText: (c) =>
              '${c.title} ${c.supplierName} ${c.items.map((i) => i.species).join(' ')}',
          itemBuilder: (c) => _receivedCard(market, c, lrById[c.id]),
          empty: 'No vehicle received yet.',
        ),
      ],
    );
  }

  Widget _pendingCard(LrEntry lr, bool canEdit) => Card(
        child: ExpansionTile(
          key: PageStorageKey('lr-${lr.id}'),
          shape: const Border(),
          leading: const Icon(Icons.schedule, color: AppTheme.coralOrange),
          title: Text([lr.lrNumber, lr.vehicleNumber]
              .where((s) => s.isNotEmpty)
              .join(' • ')),
          subtitle: Text(
              '${formatDay(lr.lrDate)} • ${lr.supplierName} (${lr.originLocation}) • ${counted(lr.totalBoxes, 'box', 'boxes')}'),
          children: [
            for (final l in lr.lines)
              ListTile(
                dense: true,
                title: Text('${l.fish} ${formatNumber(l.kgPerBox)}kg'),
                trailing: Text(boxCount(l.boxes, l.boxType)),
              ),
            if (canEdit)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                        onPressed: () => _delete(lr),
                        child: const Text('Delete')),
                    const SizedBox(width: 8),
                    OutlinedButton(
                        onPressed: () => _edit(lr), child: const Text('Edit')),
                  ],
                ),
              ),
          ],
        ),
      );

  Widget _receivedCard(
      MarketOperationsService market, VehicleConsignment c, LrEntry? lr) {
    final got = {for (final i in c.items) i.id: i};
    final ordered = {for (final l in lr?.lines ?? const <LrLine>[]) l.id};
    final differs = [
      for (final l in lr?.lines ?? const <LrLine>[])
        if ((got[l.id]?.totalBoxes ?? 0) != l.boxes)
          '${l.fish}: LR ${counted(l.boxes, 'box', 'boxes')}, received ${got[l.id]?.totalBoxes ?? 0}',
      if (lr != null)
        for (final i in c.items)
          if (!ordered.contains(i.id))
            '${i.fish}: not on the LR, received ${i.totalBoxes}',
    ];
    return Card(
      child: ExpansionTile(
        key: PageStorageKey('received-${c.id}'),
        shape: const Border(),
        leading: const Icon(Icons.receipt_long, color: AppTheme.deepTeal),
        title: Text(c.title),
        subtitle: Text(
            '${formatWhen(c.acceptedAt)} • ${c.supplierName} • ${counted(c.boxesTotal, 'box', 'boxes')}'),
        children: [
          for (final d in differs)
            ListTile(
              dense: true,
              leading: const Icon(Icons.warning_amber,
                  size: 18, color: AppTheme.dueText),
              title: Text(d, style: const TextStyle(color: AppTheme.dueText)),
            ),
          for (final item in c.items) _lotTile(market, item),
        ],
      ),
    );
  }

  Widget _lotTile(MarketOperationsService market, ConsignmentFishItem item) {
    final given =
        market.allocations.where((a) => a.fishItemId == item.id).toList();
    return ExpansionTile(
      key: PageStorageKey('lot-${item.id}'),
      shape: const Border(),
      title: Text(item.species, style: const TextStyle(fontSize: 14)),
      subtitle: Text(
          '${counted(item.totalBoxes, 'box', 'boxes')} • ${formatNumber(item.weightKg)} kg • ${item.remainingBoxes} not allocated',
          style: const TextStyle(fontSize: 12)),
      children: [
        if (given.isEmpty)
          const ListTile(
              dense: true, title: Text('Not given to a salesperson yet.')),
        for (final a in given)
          ListTile(
            dense: true,
            leading: const Icon(Icons.person_outline, size: 18),
            title: Text(
                '${a.salespersonName}: ${counted(a.allocatedBoxes, 'box', 'boxes')}'),
            subtitle: Text('Sold ${a.soldBoxes} • Left ${a.availableBoxes}'),
          ),
      ],
    );
  }
}
