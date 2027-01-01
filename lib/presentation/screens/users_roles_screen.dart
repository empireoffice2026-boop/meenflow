import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/auth/current_access.dart';
import '../../core/auth/user_directory_service.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/role_user.dart';
import '../widgets/ui_kit.dart';

/// Staff with their logins, what each role may do, and the company name.
class UsersRolesScreen extends StatelessWidget {
  const UsersRolesScreen({super.key});

  Future<void> _addUser(BuildContext context, List<AppRole> assignable) async {
    final dir = context.read<UserDirectoryService>();
    final name = TextEditingController();
    final email = TextEditingController();
    final password = TextEditingController();
    String? roleId;
    final saved = await showFormDialog(
      context,
      title: 'Add User',
      save: 'Create User',
      fields: (setState) => [
        TextField(
          controller: name,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Full Name'),
        ),
        _RoleField(
            roles: assignable,
            value: roleId,
            onChanged: (v) => setState(() => roleId = v)),
        TextField(
          controller: email,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Login Email'),
        ),
        TextField(
          controller: password,
          obscureText: true,
          decoration: const InputDecoration(
              labelText: 'Password', helperText: 'At least 6 characters'),
        ),
      ],
      onSave: () async {
        if (name.text.trim().isEmpty) return 'Enter the name';
        if (roleId == null) return 'Select the role';
        if (!email.text.contains('@')) return 'Enter a valid email';
        if (password.text.length < 6) {
          return 'The password needs at least 6 characters';
        }
        try {
          await dir.addUser(
              name: name.text,
              email: email.text,
              password: password.text,
              roleId: roleId!);
          return null;
        } on StateError {
          rethrow; // Its message is shown as it is.
        } catch (_) {
          return 'Could not create the user. Check internet and try again.';
        }
      },
    );
    if (saved && context.mounted) showMessage(context, 'User created');
  }

  Future<void> _editUser(
      BuildContext context, AppUser u, List<AppRole> assignable) async {
    final dir = context.read<UserDirectoryService>();
    final name = TextEditingController(text: u.name);
    String? roleId = u.roleId;
    await showFormDialog(
      context,
      title: 'Edit User',
      fields: (setState) => [
        Text(u.email, style: const TextStyle(color: AppTheme.textMuted)),
        TextField(
          controller: name,
          decoration: const InputDecoration(labelText: 'Full Name'),
        ),
        _RoleField(
            roles: assignable,
            value: roleId,
            onChanged: (v) => setState(() => roleId = v)),
      ],
      onSave: () async {
        if (roleId == null) return 'Select the role';
        await dir.updateUser(u.id, name: name.text, roleId: roleId!);
        return null;
      },
    );
  }

  Future<void> _toggleUser(BuildContext context, AppUser u) async {
    final dir = context.read<UserDirectoryService>();
    if (u.isActive) {
      final sure = await confirm(context,
          title: 'Disable ${u.name}?',
          text: 'They can no longer open the company. Their bills stay, and '
              'you can enable them again.',
          yes: 'Disable');
      if (!sure) return;
    }
    await dir.setActive(u.id, !u.isActive);
  }

  Future<void> _editRole(
      BuildContext context, CurrentAccess access, AppRole? role) async {
    final dir = context.read<UserDirectoryService>();
    final name = TextEditingController(text: role?.name);
    final picked = {...?role?.permissions};
    final used = role == null
        ? 0
        : dir.users.where((u) => u.roleId == role.id && u.isActive).length;
    await showFormDialog(
      context,
      title: role == null ? 'Add Role' : 'Edit Role',
      save: 'Save Role',
      fields: (setState) => [
        TextField(
          controller: name,
          decoration: const InputDecoration(labelText: 'Role Name'),
        ),
        if (used > 0)
          Text('Changes apply at once to ${counted(used, 'person', 'people')}.',
              style: const TextStyle(color: AppTheme.textMuted)),
        Column(
          children: [
            for (final p in AppPermission.values.where(access.can))
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(p.label, style: const TextStyle(fontSize: 14)),
                value: picked.contains(p),
                onChanged: (v) => setState(
                    () => v == true ? picked.add(p) : picked.remove(p)),
              ),
          ],
        ),
      ],
      onSave: () async {
        await dir.saveRole(id: role?.id, name: name.text, permissions: picked);
        return null;
      },
    );
  }

  Future<void> _editCompany(BuildContext context) async {
    final dir = context.read<UserDirectoryService>();
    final name = TextEditingController(text: dir.companyName);
    await showFormDialog(
      context,
      title: 'Company Name',
      fields: (_) => [
        TextField(
          controller: name,
          decoration: const InputDecoration(
              labelText: 'Company / Market Name',
              helperText: 'Shown on bills and WhatsApp messages'),
        ),
      ],
      onSave: () async {
        await dir.updateCompanyName(name.text);
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final dir = context.watch<UserDirectoryService>();
    final access = context.watchAccess();
    final isOwner = access.user?.roleId == AppRole.ownerId;
    // Nobody can hand out more access than they have. The owner role goes
    // last so it is not picked by mistake.
    final assignable = [
      ...dir.roles.where(
          (r) => r.id != AppRole.ownerId && r.permissions.every(access.can)),
      if (isOwner) AppRole.owner,
    ];
    bool canEdit(String roleId) => assignable.any((r) => r.id == roleId);
    final missing = dir.missingStandardRoles;

    return FormAndList(
      form: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            'Users (${dir.users.length})',
            trailing: ElevatedButton.icon(
              onPressed: () => _addUser(context, assignable),
              icon: const Icon(Icons.person_add, size: 18),
              label: const Text('Add User'),
            ),
          ),
          SearchList<AppUser>(
            items: dir.users,
            hint: 'Search name, email or role',
            searchText: (u) =>
                '${u.name} ${u.email} ${dir.roleById(u.roleId)?.name}',
            empty: 'No users yet.',
            itemBuilder: (u) => Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        [
                          u.name,
                          if (u.id == access.user?.id) '(you)',
                          if (!u.isActive) '(disabled)',
                        ].join(' '),
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: u.isActive ? null : AppTheme.textMuted)),
                    Text(u.email,
                        style: const TextStyle(color: AppTheme.textMuted)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                              '${dir.roleById(u.roleId)?.name ?? 'No role'} • Bills MF-${u.billCode}-',
                              style: const TextStyle(fontSize: 13)),
                        ),
                        if (u.id != access.user?.id && canEdit(u.roleId)) ...[
                          TextButton(
                            onPressed: () => _editUser(context, u, assignable),
                            child: const Text('Edit'),
                          ),
                          TextButton(
                            onPressed: () => _toggleUser(context, u),
                            child: Text(u.isActive ? 'Disable' : 'Enable'),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      list: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.storefront, color: AppTheme.deepTeal),
              title: Text(dir.companyName),
              subtitle: const Text('Company name'),
              trailing: IconButton(
                tooltip: 'Edit Company Name',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _editCompany(context),
              ),
            ),
          ),
          const SizedBox(height: 20),
          SectionTitle(
            'Roles (${dir.roles.length})',
            trailing: OutlinedButton.icon(
              onPressed: () => _editRole(context, access, null),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Role'),
            ),
          ),
          if (isOwner && missing.isNotEmpty) ...[
            Card(
              child: ListTile(
                title: const Text('Ready-made roles'),
                subtitle: Text(missing.map((r) => r.name).join(', ')),
                trailing: OutlinedButton(
                  onPressed: dir.addStandardRoles,
                  child: const Text('Add all'),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          for (final r in dir.roles)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  title: Text(r.name,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(r.id == AppRole.ownerId
                      ? 'Everything'
                      : r.permissions.map((p) => p.label).join(', ')),
                  // Changing your own role could lock you out.
                  trailing: r.id == AppRole.ownerId ||
                          r.id == access.role?.id ||
                          !canEdit(r.id)
                      ? null
                      : IconButton(
                          tooltip: 'Edit ${r.name}',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _editRole(context, access, r),
                        ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RoleField extends StatelessWidget {
  final List<AppRole> roles;
  final String? value;
  final ValueChanged<String?> onChanged;
  const _RoleField(
      {required this.roles, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
        isExpanded: true,
        value: value,
        decoration: const InputDecoration(labelText: 'Role'),
        items: [
          for (final r in roles)
            DropdownMenuItem(value: r.id, child: Text(r.name)),
        ],
        onChanged: onChanged,
      );
}
