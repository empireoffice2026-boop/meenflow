import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/market/masters_service.dart';
import '../../domain/entities/lr_entry.dart';
import 'box_widgets.dart';
import 'ui_kit.dart';

typedef LotLine = ({
  String fish,
  int boxes,
  double kg,
  double cost,
  String boxType
});

/// Fish, boxes, their type and weight per box. Used for an LR and at intake.
class LotLineForm extends StatefulWidget {
  final bool askCost;
  final ValueChanged<LotLine> onAdd;

  const LotLineForm({super.key, required this.onAdd, this.askCost = false});

  @override
  State<LotLineForm> createState() => LotLineFormState();
}

class LotLineFormState extends State<LotLineForm> {
  static const _other = '';
  final _fishCtrl = TextEditingController();
  final _boxesCtrl = TextEditingController();
  final _kgCtrl = TextEditingController();
  final _costCtrl = TextEditingController();
  String? _itemId;

  /// Stays for the next fish: a vehicle usually has one type.
  String _boxType = defaultBoxType;

  @override
  void dispose() {
    _fishCtrl.dispose();
    _boxesCtrl.dispose();
    _kgCtrl.dispose();
    _costCtrl.dispose();
    super.dispose();
  }

  /// Something was typed that is not added yet.
  bool get hasInput =>
      _boxesCtrl.text.trim().isNotEmpty || _kgCtrl.text.trim().isNotEmpty;

  /// Adds what is typed. False, with a message, if it is not complete.
  bool add() {
    final master = context
        .read<MastersService>()
        .items
        .where((i) => i.id == _itemId)
        .firstOrNull;
    final fish = master?.name ?? _fishCtrl.text.trim();
    final boxes = int.tryParse(_boxesCtrl.text.trim());
    final kg = positiveNumber(_kgCtrl.text);
    final costText = widget.askCost ? _costCtrl.text.trim() : '';
    final cost = costText.isEmpty ? 0.0 : positiveNumber(costText);
    if (fish.isEmpty || boxes == null || boxes <= 0 || kg == null) {
      showMessage(context, 'Select the fish and enter Boxes & Kg / Box',
          error: true);
      return false;
    }
    if (cost == null) {
      showMessage(context, 'Enter a valid cost', error: true);
      return false;
    }
    widget.onAdd(
        (fish: fish, boxes: boxes, kg: kg, cost: cost, boxType: _boxType));
    setState(() {
      _boxesCtrl.clear();
      _kgCtrl.clear();
      _costCtrl.clear();
      _fishCtrl.clear();
    });
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final items = context.watch<MastersService>().items;
    if (_itemId != _other && !items.any((i) => i.id == _itemId)) {
      _itemId = null;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: spaced([
        if (items.isNotEmpty)
          PickField(
            label: 'Fish',
            value: _itemId,
            options: [
              for (final i in items) (id: i.id, title: i.name, note: ''),
              (id: _other, title: 'Other fish', note: 'Type the name'),
            ],
            onPicked: (v) => setState(() => _itemId = v),
          ),
        if (items.isEmpty || _itemId == _other)
          TextField(
            controller: _fishCtrl,
            decoration: const InputDecoration(labelText: 'Fish Name'),
          ),
        FieldPair(
          NumberField(_boxesCtrl, 'Boxes'),
          NumberField(_kgCtrl, 'Kg / Box', decimal: true),
        ),
        if (widget.askCost)
          FieldPair(
            BoxTypeField(
                value: _boxType,
                onChanged: (v) => setState(() => _boxType = v)),
            NumberField(_costCtrl, 'Cost ₹/kg (optional)', decimal: true),
          )
        else
          BoxTypeField(
              value: _boxType, onChanged: (v) => setState(() => _boxType = v)),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: add,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add Fish'),
          ),
        ),
      ]),
    );
  }
}
