class CatalogOption {
  const CatalogOption({
    required this.id,
    required this.groupId,
    required this.name,
    required this.priceDelta,
    required this.isDefault,
    required this.isActive,
    required this.sortOrder,
  });

  final String id;
  final String groupId;
  final String name;
  final double priceDelta;
  final bool isDefault;
  final bool isActive;
  final int sortOrder;

  factory CatalogOption.fromMap(Map<String, dynamic> map) {
    return CatalogOption(
      id: map['id'] as String,
      groupId: map['group_id'] as String,
      name: map['name'] as String? ?? 'Option',
      priceDelta: (map['price_delta'] as num?)?.toDouble() ?? 0,
      isDefault: map['is_default'] as bool? ?? false,
      isActive: map['is_active'] as bool? ?? true,
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
    );
  }
}
