class ProductExtra {
  const ProductExtra({
    required this.id,
    required this.productId,
    required this.name,
    required this.priceDelta,
    required this.isActive,
    required this.sortOrder,
  });

  final String id;
  final String productId;
  final String name;
  final double priceDelta;
  final bool isActive;
  final int sortOrder;

  factory ProductExtra.fromMap(Map<String, dynamic> map) {
    return ProductExtra(
      id: map['id'] as String,
      productId: map['product_id'] as String,
      name: map['name'] as String? ?? 'Extra',
      priceDelta: (map['price_delta'] as num?)?.toDouble() ?? 0,
      isActive: map['is_active'] as bool? ?? true,
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
    );
  }

  ProductExtra copyWith({
    String? name,
    double? priceDelta,
    bool? isActive,
    int? sortOrder,
  }) {
    return ProductExtra(
      id: id,
      productId: productId,
      name: name ?? this.name,
      priceDelta: priceDelta ?? this.priceDelta,
      isActive: isActive ?? this.isActive,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }
}
