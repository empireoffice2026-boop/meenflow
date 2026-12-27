import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/auth/auth_service.dart';
import '../../core/auth/user_directory_service.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/role_user.dart';

class UsersRolesScreen extends StatefulWidget {
  const UsersRolesScreen({super.key});

  @override
  State<UsersRolesScreen> createState() => _UsersRolesScreenState();
}

class _UsersRolesScreenState extends State<UsersRolesScreen> {
  final _companyCtrl = TextEditingController();
  final _roleNameCtrl = TextEditingController();
  final Set<AppPermission> _selectedPermissions = {AppPermission.createSales};

  final _userNameCtrl = TextEditingController();
  final _userEmailCtrl = TextEditingController();
  final _userPassCtrl = TextEditingController();
  String? _selectedRoleId;

  @override
  void dispose() {
    _companyCtrl.dispose();
    _roleNameCtrl.dispose();
    _userNameCtrl.dispose();
    _userEmailCtrl.dispose();
    _userPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _createRole() async {
    if (_roleNameCtrl.text.trim().isEmpty || _selectedPermissions.isEmpty) {
      return;
    }
    await context
        .read<UserDirectoryService>()
        .addRole(_roleNameCtrl.text, Set.of(_selectedPermissions));
    if (!mounted) return;
    _roleNameCtrl.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Custom role created')),
    );
  }

  Future<void> _createUser() async {
    final dir = context.read<UserDirectoryService>();
    final roleId = _selectedRoleId ?? dir.roles.first.id;
    if (_userNameCtrl.text.trim().isEmpty ||
        !_userEmailCtrl.text.contains('@') ||
        _userPassCtrl.text.trim().length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('Enter name, valid email & password (min 4 characters)')),
      );
      return;
    }
    try {
      await dir.addUser(
        name: _userNameCtrl.text,
        email: _userEmailCtrl.text,
        password: _userPassCtrl.text,
        roleId: roleId,
      );
    } on StateError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: Colors.red),
      );
      return;
    }
    if (!mounted) return;
    _userNameCtrl.clear();
    _userEmailCtrl.clear();
    _userPassCtrl.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('User account created')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dir = context.watch<UserDirectoryService>();
    final auth = context.watch<AuthService>();
    if (_companyCtrl.text.isEmpty && auth.session != null) {
      _companyCtrl.text = auth.session!.businessName;
    }
    if (_selectedRoleId == null && dir.roles.isNotEmpty) {
      _selectedRoleId = dir.roles.first.id;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Company Settings, Roles & Users',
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Company Settings',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _companyCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Company / Market Name'),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: () async {
                      await context
                          .read<AuthService>()
                          .updateBusinessName(_companyCtrl.text);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Company name updated')),
                      );
                    },
                    icon: const Icon(Icons.save),
                    label: const Text('Save Company Name'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Create Micro-Level Role',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _roleNameCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Role Name (e.g. Harbor Supervisor)'),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: AppPermission.values.map((perm) {
                      final selected = _selectedPermissions.contains(perm);
                      return FilterChip(
                        label: Text(perm.label,
                            style: const TextStyle(fontSize: 12)),
                        selected: selected,
                        onSelected: (v) {
                          setState(() {
                            if (v) {
                              _selectedPermissions.add(perm);
                            } else {
                              _selectedPermissions.remove(perm);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _createRole,
                    icon: const Icon(Icons.security),
                    label: const Text('Save Role'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Create User Account',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _userNameCtrl,
                          decoration:
                              const InputDecoration(labelText: 'Full Name'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: _selectedRoleId,
                          decoration: const InputDecoration(labelText: 'Role'),
                          items: dir.roles
                              .map((r) => DropdownMenuItem(
                                    value: r.id,
                                    child: Text(r.name),
                                  ))
                              .toList(),
                          onChanged: (v) => setState(() => _selectedRoleId = v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _userEmailCtrl,
                          decoration:
                              const InputDecoration(labelText: 'Login Email'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _userPassCtrl,
                          obscureText: true,
                          decoration:
                              const InputDecoration(labelText: 'Password'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _createUser,
                    icon: const Icon(Icons.person_add),
                    label: const Text('Create User'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Active Users (${dir.users.length})',
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ...dir.users.map((u) {
            final role = dir.roleById(u.roleId);
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text(u.name),
                subtitle: Text('${u.email} • ${role?.name ?? 'Role'}'),
                trailing: Text(
                  '${role?.permissions.length ?? 0} perms',
                  style:
                      const TextStyle(fontSize: 12, color: AppTheme.deepTeal),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
