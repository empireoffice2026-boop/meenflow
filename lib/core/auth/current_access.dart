import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../domain/entities/role_user.dart';
import '../../domain/entities/vehicle_consignment.dart';
import 'auth_service.dart';
import 'user_directory_service.dart';

/// What the signed-in user may see and do. Unknown users get no permissions.
class CurrentAccess {
  final AppUser? user;
  final AppRole? role;

  const CurrentAccess({this.user, this.role});

  factory CurrentAccess.resolve(AuthService auth, UserDirectoryService dir) {
    final session = auth.session;
    final user = session == null ? null : dir.userByEmail(session.email);
    return CurrentAccess(
      user: user,
      role: user == null ? null : dir.roleById(user.roleId),
    );
  }

  bool can(AppPermission p) => role?.has(p) ?? false;

  /// Salespeople work with their own boxes; whoever allocates sees them all.
  bool canUseAllocation(BoxAllocation a) =>
      can(AppPermission.allocateBoxes) || a.salespersonId == user?.id;
}

extension CurrentAccessContext on BuildContext {
  CurrentAccess watchAccess() => CurrentAccess.resolve(
      watch<AuthService>(), watch<UserDirectoryService>());

  CurrentAccess readAccess() =>
      CurrentAccess.resolve(read<AuthService>(), read<UserDirectoryService>());
}
