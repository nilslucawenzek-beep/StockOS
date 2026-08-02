class ProductCategory {
  const ProductCategory({
    required this.id,
    required this.storeId,
    required this.name,
    required this.iconName,
    required this.sortOrder,
    required this.isActive,
    required this.productCount,
  });

  final String id;
  final String storeId;
  final String name;
  final String? iconName;
  final int sortOrder;
  final bool isActive;
  final int productCount;

  factory ProductCategory.fromMap(Map<String, dynamic> map) {
    final products = map['products'];

    return ProductCategory(
      id: map['id'] as String,
      storeId: map['store_id'] as String,
      name: map['name'] as String? ?? 'Kategorie',
      iconName: map['icon_name'] as String?,
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      isActive: map['is_active'] as bool? ?? true,
      productCount: products is List
          ? products.length
          : (map['product_count'] as num?)?.toInt() ?? 0,
    );
  }

  ProductCategory copyWith({
    String? name,
    String? iconName,
    int? sortOrder,
    bool? isActive,
    int? productCount,
  }) {
    return ProductCategory(
      id: id,
      storeId: storeId,
      name: name ?? this.name,
      iconName: iconName ?? this.iconName,
      sortOrder: sortOrder ?? this.sortOrder,
      isActive: isActive ?? this.isActive,
      productCount: productCount ?? this.productCount,
    );
  }
}
