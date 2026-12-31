import 'package:uuid/uuid.dart';

import '../../domain/entities/role_user.dart';
import '../cloud/cloud_backend.dart';
import '../cloud/cloud_service.dart';

/// Company name, roles and staff of the signed-in person's company.
class UserDirectoryService extends CloudService {
  static const _rolesCol = 'roles';
  final Uuid _uuid = const Uuid();
  final CloudBackend _backend;

  String _companyId = '';
  String _companyName = '';
  List<AppRole> _roles = [];
  List<AppUser> _users = [];

  UserDirectoryService(this._backend, super.queue);

  String get companyName => _companyName;

  /// The built-in owner role first, then the company's own roles by name.
  List<AppRole> get roles => [AppRole.owner, ..._roles];
  List<AppUser> get users => List.unmodifiable(_users);
  bool get hasOnlyOwnerRole => _roles.isEmpty;

  void setCompany(String companyId) => _companyId = companyId;

  @override
  void startWatching() {
    watchList(RecordStore.company,
        (r) => _companyName = r.firstOrNull?['name'] as String? ?? '');
    watchList(
        _rolesCol,
        (r) => _roles = r
            .where((e) => e['id'] != AppRole.ownerId)
            .map(AppRole.fromJson)
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name)));
    watchList(
        RecordStore.members,
        (r) => _users = r.map(AppUser.fromJson).toList()
          ..sort((a, b) => a.name.compareTo(b.name)));
  }

  @override
  void clear() {
    _companyName = '';
    _roles = [];
    _users = [];
  }

  AppUser? userById(String id) => _users.where((u) => u.id == id).firstOrNull;

  AppRole? roleById(String roleId) =>
      roles.where((r) => r.id == roleId).firstOrNull;

  List<AppUser> get salespeople => _users
      .where((u) =>
          u.isActive &&
          (roleById(u.roleId)?.has(AppPermission.createSales) ?? false))
      .toList();

  Future<void> updateCompanyName(String name) async {
    if (name.trim().isEmpty) return;
    queue.submitSimple([
      RecordWrite.set(RecordStore.company, _companyId, {'name': name.trim()})
    ]);
  }

  Future<void> addRole(String name, Set<AppPermission> permissions) async =>
      queue.submitSimple([
        _roleWrite(AppRole(
            id: _uuid.v4(), name: name.trim(), permissions: permissions))
      ]);

  RecordWrite _roleWrite(AppRole r) =>
      RecordWrite.set(_rolesCol, r.id, r.toJson());

  Future<void> addStandardRoles() async => queue.submitSimple(const [
        AppRole(id: 'role-manager', name: 'Market Manager', permissions: {
          AppPermission.acceptVehicles,
          AppPermission.allocateBoxes,
          AppPermission.setBottomPrice,
          AppPermission.manageCustomers,
          AppPermission.viewAccounts,
        }),
        AppRole(id: 'role-receiver', name: 'Dock Receiver', permissions: {
          AppPermission.acceptVehicles,
          AppPermission.allocateBoxes,
        }),
        AppRole(id: 'role-sales', name: 'Salesperson', permissions: {
          AppPermission.createSales,
          AppPermission.manageCustomers,
        }),
      ].map(_roleWrite).toList());

  /// Shortest free code from the name: Rashid is R, a later Rahul is RA.
  String billCodeFor(String name) {
    final used = _users.map((u) => u.billCode).toSet();
    final letters = name.toUpperCase().replaceAll(RegExp('[^A-Z]'), '');
    final base = letters.isEmpty ? 'S' : letters;
    for (var n = 1; n <= 3 && n <= base.length; n++) {
      final code = base.substring(0, n);
      if (!used.contains(code)) return code;
    }
    for (var n = 2; n < 100; n++) {
      final code = '${base[0]}$n';
      if (!used.contains(code)) return code;
    }
    throw StateError('No free bill series for this name.');
  }

  /// Creates a login and gives it access. Needs internet.
  Future<void> addUser({
    required String name,
    required String email,
    required String password,
    required String roleId,
  }) async {
    final key = email.trim().toLowerCase();
    if (_users.any((u) => u.email.toLowerCase() == key)) {
      throw StateError('A user with this email already exists.');
    }
    final target = store;
    final companyId = _companyId;
    await _backend.createLogin(key, password, (uid) {
      final user = AppUser(
        id: uid,
        name: name.trim(),
        email: key,
        roleId: roleId,
        billCode: billCodeFor(name),
      );
      return target.commit([
        RecordWrite.set(RecordStore.members, uid,
            {...user.toJson(), 'companyId': companyId})
      ]);
    });
  }

  Future<void> setActive(String userId, bool active) async =>
      queue.submitSimple([
        RecordWrite.update(RecordStore.members, userId, {'active': active})
      ]);
}
