enum AppPermission {
  acceptVehicles('Accept Vehicle Intake'),
  allocateBoxes('Allocate Boxes to Salespeople'),
  setBottomPrice('Set Bottom Prices'),
  createSales('Create Cash & Credit Sales'),
  manageCustomers('Manage Main & Sub Customers'),
  viewAccounts('View Profit, Commission & Accounts'),
  manageUsers('Manage Roles & Users');

  final String label;
  const AppPermission(this.label);
}

class AppRole {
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
        'id': id,
        'name': name,
        'permissions': permissions.map((e) => e.name).toList(),
      };

  factory AppRole.fromJson(Map<String, dynamic> json) => AppRole(
        id: json['id'] as String,
        name: json['name'] as String,
        permissions: (json['permissions'] as List)
            .map((e) => AppPermission.values.byName(e as String))
            .toSet(),
      );
}

class AppUser {
  final String id;
  final String name;
  final String email;
  final String password;
  final String roleId;
  final bool isActive;

  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.password,
    required this.roleId,
    this.isActive = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'password': password,
        'roleId': roleId,
        'isActive': isActive,
      };

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id'] as String,
        name: json['name'] as String,
        email: json['email'] as String,
        password: json['password'] as String,
        roleId: json['roleId'] as String,
        isActive: json['isActive'] as bool? ?? true,
      );
}
