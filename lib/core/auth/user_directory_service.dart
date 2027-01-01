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
  bool _rolesRead = false;
  bool _usersRead = false;

  UserDirectoryService(this._backend, super.queue);

  String get companyName => _companyName;

  /// Staff and roles have arrived, so it is known what a person may do.
  bool get isReady => _rolesRead && _usersRead;

  /// The built-in owner role first, then the company's own roles by name.
  List<AppRole> get roles => [AppRole.owner, ..._roles];
  List<AppUser> get users => List.unmodifiable(_users);

  void setCompany(String companyId) => _companyId = companyId;

  @override
  void startWatching() {
    watchList(RecordStore.company,
        (r) => _companyName = r.firstOrNull?['name'] as String? ?? '');
    watchList(_rolesCol, (r) {
      _rolesRead = true;
      _roles = parseAll(
          r.where((e) => e['id'] != AppRole.ownerId).toList(), AppRole.fromJson)
        ..sort((a, b) => a.name.compareTo(b.name));
    });
    watchList(RecordStore.members, (r) {
      _usersRead = true;
      _users = parseAll(r, AppUser.fromJson)
        ..sort((a, b) => a.name.compareTo(b.name));
    });
  }

  @override
  void clear() {
    _companyName = '';
    _roles = [];
    _users = [];
    _rolesRead = false;
    _usersRead = false;
  }

  AppUser? userById(String id) => _users.where((u) => u.id == id).firstOrNull;

  AppRole? roleById(String roleId) =>
      roles.where((r) => r.id == roleId).firstOrNull;

  List<AppUser> get salespeople => _activeWith(AppPermission.createSales);
  List<AppUser> get collectors => _activeWith(AppPermission.collectPayments);

  List<AppUser> _activeWith(AppPermission p) => _users
      .where((u) => u.isActive && (roleById(u.roleId)?.has(p) ?? false))
      .toList();

  Future<void> updateCompanyName(String name) async {
    if (name.trim().isEmpty) throw StateError('Enter the company name.');
    queue.submitSimple([
      RecordWrite.set(RecordStore.company, _companyId, {'name': name.trim()})
    ]);
  }

  RecordWrite _roleWrite(AppRole r) =>
      RecordWrite.set(_rolesCol, r.id, r.toJson());

  /// One role for each job in the market.
  static const standardRoles = [
    AppRole(id: 'role-lr', name: 'LR Entry', permissions: {
      AppPermission.createLR,
    }),
    AppRole(id: 'role-receiver', name: 'Intake', permissions: {
      AppPermission.acceptVehicles,
    }),
    AppRole(id: 'role-allocator', name: 'Allocation & Price', permissions: {
      AppPermission.allocateBoxes,
      AppPermission.setBottomPrice,
    }),
    AppRole(id: 'role-boxes', name: 'Box Keeper', permissions: {
      AppPermission.manageCrates,
    }),
    AppRole(id: 'role-sales', name: 'Salesperson', permissions: {
      AppPermission.createSales,
    }),
    AppRole(id: 'role-office', name: 'Office', permissions: {
      AppPermission.manageCustomers,
    }),
    AppRole(id: 'role-collector', name: 'Payment Collector', permissions: {
      AppPermission.collectPayments,
    }),
    AppRole(id: 'role-manager', name: 'Market Manager', permissions: {
      AppPermission.createLR,
      AppPermission.acceptVehicles,
      AppPermission.allocateBoxes,
      AppPermission.setBottomPrice,
      AppPermission.manageCrates,
      AppPermission.manageCustomers,
      AppPermission.viewAccounts,
    }),
  ];

  /// Standard roles not created yet.
  List<AppRole> get missingStandardRoles =>
      standardRoles.where((s) => roleById(s.id) == null).toList();

  /// Roles that already exist stay as the owner changed them.
  Future<void> addStandardRoles() async {
    final missing = missingStandardRoles;
    if (missing.isNotEmpty) {
      queue.submitSimple(missing.map(_roleWrite).toList());
    }
  }

  /// Saves a new role (no [id]) or changes one.
  Future<void> saveRole(
      {String? id,
      required String name,
      required Set<AppPermission> permissions}) async {
    if (name.trim().isEmpty) throw StateError('Enter the role name.');
    if (permissions.isEmpty) throw StateError('Pick at least one permission.');
    if (roles.any((r) =>
        r.id != id && r.name.toLowerCase() == name.trim().toLowerCase())) {
      throw StateError('A role named "${name.trim()}" already exists.');
    }
    queue.submitSimple([
      _roleWrite(AppRole(
          id: id ?? _uuid.v4(), name: name.trim(), permissions: permissions))
    ]);
  }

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

  Future<void> updateUser(String userId,
      {required String name, required String roleId}) async {
    if (name.trim().isEmpty) throw StateError('Enter the name.');
    queue.submitSimple([
      RecordWrite.update(
          RecordStore.members, userId, {'name': name.trim(), 'roleId': roleId})
    ]);
  }

  Future<void> setActive(String userId, bool active) async =>
      queue.submitSimple([
        RecordWrite.update(RecordStore.members, userId, {'active': active})
      ]);
}
