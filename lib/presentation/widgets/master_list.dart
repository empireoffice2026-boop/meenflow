import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'ui_kit.dart';

/// One saved master with Edit and Delete.
class MasterCard extends StatelessWidget {
  /// What it is, for the buttons: "Edit Origin".
  final String kind;
  final String name;
  final String note;
  final bool alert;
  final IconData icon;
  final VoidCallback onEdit;

  /// Why it cannot be deleted, or null.
  final String? Function() blocked;
  final Future<void> Function() onDelete;

  const MasterCard({
    super.key,
    required this.kind,
    required this.name,
    this.note = '',
    this.alert = false,
    required this.icon,
    required this.onEdit,
    required this.blocked,
    required this.onDelete,
  });

  Future<void> _delete(BuildContext context) async {
    final reason = blocked();
    if (reason != null) {
      showMessage(context, 'Cannot delete: $reason.', error: true);
      return;
    }
    final sure = await confirm(context,
        title: 'Delete $name?',
        text: 'This $kind is not used anywhere yet.',
        yes: 'Delete',
        no: 'Keep');
    if (sure) await onDelete();
  }

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: Icon(icon, color: AppTheme.deepTeal),
          title:
              Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: note.isEmpty
              ? null
              : Text(note,
                  style:
                      alert ? const TextStyle(color: AppTheme.dueText) : null),
          trailing: Wrap(
            children: [
              IconButton(
                tooltip: 'Edit $kind',
                icon: const Icon(Icons.edit_outlined),
                onPressed: onEdit,
              ),
              IconButton(
                tooltip: 'Delete $kind',
                icon: const Icon(Icons.delete_outline, color: AppTheme.dueText),
                onPressed: () => _delete(context),
              ),
            ],
          ),
        ),
      );
}

/// Runs [save]; shows what is wrong, or [done]. True when it was saved.
Future<bool> trySave(
    BuildContext context, Future<void> Function() save, String done) async {
  try {
    await save();
    if (context.mounted) showMessage(context, done);
    return true;
  } on StateError catch (e) {
    if (context.mounted) showMessage(context, e.message, error: true);
    return false;
  }
}

class PhoneField extends StatelessWidget {
  final TextEditingController controller;
  const PhoneField(this.controller, {super.key});

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        keyboardType: TextInputType.phone,
        decoration: const InputDecoration(labelText: 'Phone (WhatsApp)'),
      );
}

class NameField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final ValueChanged<String>? onSubmitted;
  const NameField(this.controller, this.label, {super.key, this.onSubmitted});

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: label),
        onSubmitted: onSubmitted,
      );
}
