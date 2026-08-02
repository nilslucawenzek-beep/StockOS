class StoreRoleAssignment {
  const StoreRoleAssignment({
    required this.storeId,
    required this.storeName,
    required this.role,
  });

  final String storeId;
  final String storeName;
  final String role;

  factory StoreRoleAssignment.fromMap(Map<String, dynamic> map) {
    return StoreRoleAssignment(
      storeId: map['store_id'] ?? '',
      storeName: map['store_name'] ?? '',
      role: map['role'] ?? '',
    );
  }
}

class AccessContext {
  const AccessContext({
    required this.userId,
    required this.globalRoles,
    required this.storeRoles,
    required this.permissions,
  });

  final String userId;
  final Set<String> globalRoles;
  final List<StoreRoleAssignment> storeRoles;
  final Set<String> permissions;

  bool get isAdmin => globalRoles.contains('admin');

  bool can(String permission) {
    return permissions.contains(permission);
  }

  bool canAccessStore(String storeId) {
    if (isAdmin) return true;

    return storeRoles.any((assignment) => assignment.storeId == storeId);
  }

  factory AccessContext.fromMap(Map<String, dynamic> json) {
    return AccessContext(
      userId: json['user_id'] ?? '',
      globalRoles: Set<String>.from(json['global_roles'] ?? []),
      permissions: Set<String>.from(json['permissions'] ?? []),
      storeRoles: (json['store_roles'] as List? ?? [])
          .map((e) => StoreRoleAssignment.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}
