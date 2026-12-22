import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/theme/app_theme.dart';
import '../../data/local/local_wholesale_repository.dart';
import '../../domain/entities/fish_lot.dart';

class IntakeScreen extends StatefulWidget {
  const IntakeScreen({super.key});

  @override
  State<IntakeScreen> createState() => _IntakeScreenState();
}

class _IntakeScreenState extends State<IntakeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _speciesCtrl = TextEditingController();
  final _gradeCtrl = TextEditingController(text: 'A');
  final _supplierCtrl = TextEditingController();
  final _cratesCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _costCtrl = TextEditingController();

  @override
  void dispose() {
    _speciesCtrl.dispose();
    _gradeCtrl.dispose();
    _supplierCtrl.dispose();
    _cratesCtrl.dispose();
    _weightCtrl.dispose();
    _costCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final repo = context.read<LocalWholesaleRepository>();
    final weight = double.parse(_weightCtrl.text.trim());
    final lot = FishLot(
      id: const Uuid().v4(),
      tenantId: 'demo-harbor-01',
      species: _speciesCtrl.text.trim(),
      grade: _gradeCtrl.text.trim(),
      supplierOrBoat: _supplierCtrl.text.trim(),
      crateCount: int.parse(_cratesCtrl.text.trim()),
      netWeightKg: weight,
      availableWeightKg: weight,
      costPerKg: double.parse(_costCtrl.text.trim()),
      intakeDate: DateTime.now(),
    );

    await repo.addFishLot(lot);
    if (!mounted) return;
    _speciesCtrl.clear();
    _supplierCtrl.clear();
    _cratesCtrl.clear();
    _weightCtrl.clear();
    _costCtrl.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Fish lot recorded (offline-safe)')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<LocalWholesaleRepository>();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Harbor / Boat Intake',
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
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            controller: _speciesCtrl,
                            decoration: const InputDecoration(
                                labelText: 'Fish Species (e.g. King Fish)'),
                            validator: (v) =>
                                v == null || v.trim().isEmpty ? 'Required' : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _gradeCtrl,
                            decoration: const InputDecoration(labelText: 'Grade'),
                            validator: (v) =>
                                v == null || v.trim().isEmpty ? 'Required' : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _supplierCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Boat / Supplier Name'),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _cratesCtrl,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'Crates'),
                            validator: (v) => int.tryParse(v ?? '') == null
                                ? 'Enter number'
                                : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _weightCtrl,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'Net Weight (kg)'),
                            validator: (v) => double.tryParse(v ?? '') == null
                                ? 'Enter kg'
                                : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _costCtrl,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'Cost / kg (₹)'),
                            validator: (v) => double.tryParse(v ?? '') == null
                                ? 'Enter cost'
                                : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ElevatedButton.icon(
                        onPressed: _submit,
                        icon: const Icon(Icons.add),
                        label: const Text('Add Intake Lot'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Recent Intake Lots (${repo.lots.length})',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ...repo.lots.map((lot) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text('${lot.species} • Grade ${lot.grade}'),
                  subtitle: Text(
                      '${lot.supplierOrBoat} • Cost ₹${lot.costPerKg.toStringAsFixed(0)}/kg'),
                  trailing: Text(
                    '${lot.availableWeightKg.toStringAsFixed(1)} / ${lot.netWeightKg.toStringAsFixed(1)} kg',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              )),
        ],
      ),
    );
  }
}
