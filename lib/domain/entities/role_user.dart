enum AppPermission {
  createLR('Enter LR'),
  acceptVehicles('Accept Vehicle Intake'),
  allocateBoxes('Allocate Boxes to Salespeople'),
  setBottomPrice('Set Bottom Prices'),
  manageCrates('Give & Collect Boxes'),
  createSales('Create Cash & Credit Sales'),
  manageCustomers('Office: Customers & Masters'),
  collectPayments('Collect Payments (own locations)'),
  viewAccounts('View Profit, Commission & Accounts'),
  manageUsers('Manage Roles & Users');

  final String label;
  const AppPermission(this.label);
}

class AppRole {
  static const ownerId = 'role-owner';

  /// Always present and cannot be edited.
  static final owner = AppRole(
    id: ownerId,
    name: 'Owner / Admin',
    permissions: AppPermission.values.toSet(),
  );

  final String id;
  final String name;
  final Set<AppPermission> permissions;

  const AppRole({
    required this.id,
    required this.name,
    required this.permissions,
  });

  bool has(AppPermission p) => permissions.contains(p);

  Map<String, dynamic> toJson() => {
        'name': name,
        'permissions': permissions.map((e) => e.name).toList(),
      };

  factory AppRole.fromJson(Map<String, dynamic> json) {
    final names = (json['permissions'] as List).toSet();
    return AppRole(
      id: json['id'] as String,
      name: json['name'] as String,
      permissions:
          AppPermission.values.where((p) => names.contains(p.name)).toSet(),
    );
  }
}

class AppUser {
  final String id;
  final String name;
  final String email;
  final String roleId;

  /// Marks this person's own bill series: 'R' gives MF-R-1001.
  final String billCode;
  final bool isActive;

  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.roleId,
    required this.billCode,
    this.isActive = true,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'email': email,
        'roleId': roleId,
        'billCode': billCode,
        'active': isActive,
      };

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id'] as String,
        name: json['name'] as String,
        email: json['email'] as String,
        roleId: json['roleId'] as String,
        billCode: json['billCode'] as String,
        isActive: json['active'] as bool? ?? false,
      );
}
