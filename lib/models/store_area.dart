class StoreArea {
  const StoreArea({
    required this.id,
    required this.storeId,
    required this.name,
    required this.sortOrder,
    required this.isActive,
  });

  final String id;
  final String storeId;
  final String name;
  final int sortOrder;
  final bool isActive;

  factory StoreArea.fromMap(Map<String, dynamic> map) {
    return StoreArea(
      id: map['id'] as String? ?? '',
      storeId: map['store_id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      isActive: map['is_active'] as bool? ?? true,
    );
  }
}
