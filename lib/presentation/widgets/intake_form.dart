import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/market/market_operations_service.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/lr_entry.dart';
import '../../domain/entities/vehicle_consignment.dart';
import 'box_widgets.dart';
import 'lot_line_form.dart';
import 'source_fields.dart';
import 'ui_kit.dart';

/// Receives a vehicle, either by checking it against an LR or without one.
class IntakeForm extends StatefulWidget {
  const IntakeForm({super.key});

  @override
  State<IntakeForm> createState() => _IntakeFormState();
}

class _IntakeFormState extends State<IntakeForm> {
  bool _withLR = true;
  String? _lrId;

  @override
  Widget build(BuildContext context) {
    final pending = context.watch<MarketOperationsService>().pendingLrs;
    final lr =
        pending.where((l) => l.id == _lrId).firstOrNull ?? pending.firstOrNull;
    return FormCard(
      title: 'Vehicle Intake',
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('With LR')),
            ButtonSegment(value: false, label: Text('Without LR')),
          ],
          selected: {_withLR},
          onSelectionChanged: (s) => setState(() => _withLR = s.first),
        ),
        if (!_withLR)
          const _ReceiveForm(key: ValueKey('no-lr'))
        else if (lr == null)
          const EmptyNote(
              'No LR is waiting. Enter it in the LR tab first, or switch to "Without LR".')
        else ...[
          PickField(
            label: 'LR No.',
            value: lr.id,
            options: [
              for (final l in pending)
                (
                  id: l.id,
                  title: [l.lrNumber, l.supplierName]
                      .where((s) => s.isNotEmpty)
                      .join(' • '),
                  note: [
                    formatDay(l.lrDate),
                    l.vehicleNumber,
                    l.originLocation,
                    counted(l.totalBoxes, 'box', 'boxes')
                  ].where((s) => s.isNotEmpty).join(' • '),
                ),
            ],
            onPicked: (v) => setState(() => _lrId = v),
          ),
          // A corrected LR starts the check again.
          _ReceiveForm(key: ValueKey('${lr.id}${lr.toJson()}'), lr: lr),
        ],
      ],
    );
  }
}

/// One LR line being compared with what is on the vehicle.
class _Check {
  final LrLine line;
  final TextEditingController boxes;

  /// What the scale says, when the LR has it wrong.
  final TextEditingController kg;
  final cost = TextEditingController();
  String boxType;
  bool ok = false;
  _Check(this.line)
      : boxes = TextEditingController(text: '${line.boxes}'),
        boxType = line.boxType,
        kg = TextEditingController(text: formatNumber(line.kgPerBox));
}

class _ReceiveForm extends StatefulWidget {
  final LrEntry? lr;
  const _ReceiveForm({super.key, this.lr});

  @override
  State<_ReceiveForm> createState() => _ReceiveFormState();
}

class _ReceiveFormState extends State<_ReceiveForm> {
  final _lineForm = GlobalKey<LotLineFormState>();
  final _source = SourceController();
  final _codeCtrl = TextEditingController();
  final _codeBoxesCtrl = TextEditingController();
  late final List<_Check> _checks;
  final List<LotLine> _extra = [];
  final List<({String code, int boxes})> _supplierBoxes = [];
  bool _showExtra = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _checks = [for (final l in widget.lr?.lines ?? const []) _Check(l)];
    _source.vehicle.text = widget.lr?.vehicleNumber ?? '';
  }

  @override
  void dispose() {
    for (final c in _checks) {
      c.boxes.dispose();
      c.kg.dispose();
      c.cost.dispose();
    }
    _source.dispose();
    _codeCtrl.dispose();
    _codeBoxesCtrl.dispose();
    super.dispose();
  }

  bool _addSupplierBoxes() {
    final code = _codeCtrl.text.trim();
    final boxes = int.tryParse(_codeBoxesCtrl.text.trim());
    if (code.isEmpty || boxes == null || boxes <= 0) {
      showMessage(context, 'Enter the Box Code and how many boxes',
          error: true);
      return false;
    }
    setState(() => _supplierBoxes.add((code: code, boxes: boxes)));
    _codeCtrl.clear();
    _codeBoxesCtrl.clear();
    return true;
  }

  Future<void> _save() async {
    if (_saving) return;
    final lr = widget.lr;
    final form = _lineForm.currentState;
    if (form != null && form.hasInput && !form.add()) return;
    if ((_codeCtrl.text.trim().isNotEmpty ||
            _codeBoxesCtrl.text.trim().isNotEmpty) &&
        !_addSupplierBoxes()) {
      return;
    }
    if (lr == null) {
      final problem = _source.problem ??
          (_source.vehicle.text.trim().isEmpty
              ? 'Enter the Vehicle No.'
              : null);
      if (problem != null) {
        showMessage(context, problem, error: true);
        return;
      }
    }
    if (_checks.any((c) => !c.ok)) {
      showMessage(context, 'Count each fish and tick it first', error: true);
      return;
    }
    final now = DateTime.now();
    final lots = <ConsignmentFishItem>[];
    void add(String id, String fish, int boxes, double kg, double cost,
            String boxType) =>
        lots.add(ConsignmentFishItem(
          id: id,
          fish: fish,
          species: lotName(
            fish: fish,
            kgPerBox: kg,
            source: lr?.lrNumber ?? _source.vehicle.text,
            date: lr?.lrDate ?? now,
            boxType: boxType,
          ),
          boxType: boxType,
          totalBoxes: boxes,
          kgPerBox: kg,
          weightKg: kg * boxes,
          costPerKg: cost,
          // Fixed later by whoever allocates.
          bottomPricePerKg: 0,
        ));
    for (final c in _checks) {
      final boxes = int.tryParse(c.boxes.text.trim());
      if (boxes == null || boxes < 0) {
        showMessage(context, 'Enter the boxes received for ${c.line.fish}',
            error: true);
        return;
      }
      if (boxes == 0) continue;
      final kg = positiveNumber(c.kg.text);
      final costText = c.cost.text.trim();
      final cost = costText.isEmpty ? 0.0 : positiveNumber(costText);
      if (kg == null || cost == null) {
        showMessage(context, 'Check the kg and cost of ${c.line.fish}',
            error: true);
        return;
      }
      add(c.line.id, c.line.fish, boxes, kg, cost, c.boxType);
    }
    for (final e in _extra) {
      add('', e.fish, e.boxes, e.kg, e.cost, e.boxType);
    }
    if (lots.isEmpty) {
      showMessage(context, 'Add at least one fish with boxes', error: true);
      return;
    }
    _saving = true;
    // This form is gone as soon as the LR is received.
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<MarketOperationsService>().acceptVehicle(
            lrId: lr?.id,
            lrNumber: lr?.lrNumber ?? '',
            vehicleNumber: _source.vehicle.text,
            originLocation: lr?.originLocation ?? _source.origin.text,
            supplierName: lr?.supplierName ?? _source.supplier.text,
            settlementType: lr?.settlementType ?? _source.settlement.type,
            commissionPercent:
                lr?.commissionPercent ?? _source.settlement.value!,
            items: lots,
            supplierBoxes: List.of(_supplierBoxes),
          );
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
            const SnackBar(content: Text('Vehicle received into stock')));
      if (!mounted) return;
      setState(() {
        _extra.clear();
        _supplierBoxes.clear();
        _source.clear();
      });
    } on StateError catch (e) {
      messenger.showSnackBar(SnackBar(
          content: Text(e.message), backgroundColor: AppTheme.dueText));
    } finally {
      _saving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final lr = widget.lr;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: spaced([
        if (lr != null) ...[
          Text(
              '${lr.supplierName} • ${lr.originLocation} • ${formatDay(lr.lrDate)}\n${lr.settlementType == SettlementType.cash ? 'Cash' : 'Commission ${formatNumber(lr.commissionPercent)}%'}',
              style: const TextStyle(
                  fontWeight: FontWeight.w600, color: AppTheme.deepTeal)),
          TextField(
            controller: _source.vehicle,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Vehicle No.'),
          ),
          const Text('Count and tick each fish',
              style: TextStyle(fontWeight: FontWeight.bold)),
          for (final c in _checks)
            _checkRow(c, lr.settlementType == SettlementType.cash),
          if (!_showExtra && _extra.isEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _showExtra = true),
                icon: const Icon(Icons.add),
                label: const Text('Fish not on the LR'),
              ),
            ),
        ] else
          SourceFields(_source, onChanged: () => setState(() {})),
        if (lr == null || _showExtra || _extra.isNotEmpty) ...[
          LotLineForm(
            key: _lineForm,
            askCost: true,
            onAdd: (line) => setState(() => _extra.add(line)),
          ),
          if (_extra.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in _extra)
                  InputChip(
                    label: Text(
                        '${e.fish} ${formatNumber(e.kg)}kg • ${boxCount(e.boxes, e.boxType)}'),
                    onDeleted: () => setState(() => _extra.remove(e)),
                  ),
              ],
            ),
        ],
        const Divider(height: 8),
        const Text("Supplier's boxes to return (if any)",
            style: TextStyle(fontWeight: FontWeight.bold)),
        FieldPair(
          TextField(
            controller: _codeCtrl,
            decoration: const InputDecoration(labelText: 'Box Code'),
          ),
          NumberField(_codeBoxesCtrl, 'How many'),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: _addSupplierBoxes,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add Box Code'),
          ),
        ),
        if (_supplierBoxes.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final b in _supplierBoxes)
                InputChip(
                  label:
                      Text('${b.code} • ${counted(b.boxes, 'box', 'boxes')}'),
                  onDeleted: () => setState(() => _supplierBoxes.remove(b)),
                ),
            ],
          ),
        ElevatedButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.local_shipping),
          label: const Text('Receive into Stock'),
        ),
      ]),
    );
  }

  Widget _checkRow(_Check c, bool askCost) {
    final got = int.tryParse(c.boxes.text.trim());
    final diff = got == null ? 0 : got - c.line.boxes;
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 8, 10, 12),
      decoration: BoxDecoration(
        color: c.ok ? AppTheme.tealTint : null,
        border: Border.all(color: AppTheme.line),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Checkbox(
                value: c.ok,
                semanticLabel: '${c.line.fish} counted',
                onChanged: (v) => setState(() => c.ok = v ?? false),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${c.line.fish} ${formatNumber(c.line.kgPerBox)}kg',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(
                      diff == 0
                          ? 'LR: ${counted(c.line.boxes, 'box', 'boxes')}'
                          : 'LR: ${counted(c.line.boxes, 'box', 'boxes')} • ${diff.abs()} ${diff < 0 ? 'short' : 'extra'}',
                      style: TextStyle(
                          fontSize: 12,
                          color: diff == 0
                              ? AppTheme.textMuted
                              : AppTheme.dueText),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Column(
              children: spaced([
                FieldPair(
                  NumberField(c.boxes, 'Received',
                      onChanged: (_) => setState(() {})),
                  NumberField(c.kg, 'Kg / Box', decimal: true),
                ),
                if (askCost)
                  FieldPair(
                    BoxTypeField(
                        value: c.boxType,
                        onChanged: (v) => setState(() => c.boxType = v)),
                    NumberField(c.cost, 'Cost ₹/kg (optional)', decimal: true),
                  )
                else
                  BoxTypeField(
                      value: c.boxType,
                      onChanged: (v) => setState(() => c.boxType = v)),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
