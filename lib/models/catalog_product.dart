class CatalogProduct {
  const CatalogProduct({
    required this.id,
    required this.storeId,
    required this.categoryId,
    required this.categoryName,
    required this.preparationStationId,
    required this.preparationStationName,
    required this.name,
    required this.description,
    required this.sku,
    required this.basePrice,
    required this.taxRate,
    required this.trackInventory,
    required this.isConfigurable,
    required this.isActive,
    required this.sortOrder,
  });

  final String id;
  final String storeId;
  final String categoryId;
  final String categoryName;
  final String? preparationStationId;
  final String? preparationStationName;
  final String name;
  final String? description;
  final String? sku;
  final double basePrice;
  final double taxRate;
  final bool trackInventory;
  final bool isConfigurable;
  final bool isActive;
  final int sortOrder;

  factory CatalogProduct.fromMap(Map<String, dynamic> map) {
    final categoryRaw = map['product_categories'];
    final stationRaw = map['preparation_stations'];

    final category = categoryRaw is Map
        ? Map<String, dynamic>.from(categoryRaw)
        : <String, dynamic>{};

    final station = stationRaw is Map
        ? Map<String, dynamic>.from(stationRaw)
        : <String, dynamic>{};

    return CatalogProduct(
      id: map['id'] as String,
      storeId: map['store_id'] as String,
      categoryId: map['category_id'] as String,
      categoryName: category['name'] as String? ?? 'Kategorie',
      preparationStationId: map['preparation_station_id'] as String?,
      preparationStationName: station['name'] as String?,
      name: map['name'] as String? ?? 'Artikel',
      description: map['description'] as String?,
      sku: map['sku'] as String?,
      basePrice: (map['base_price'] as num?)?.toDouble() ?? 0,
      taxRate: (map['tax_rate'] as num?)?.toDouble() ?? 19,
      trackInventory: map['track_inventory'] as bool? ?? false,
      isConfigurable: map['is_configurable'] as bool? ?? false,
      isActive: map['is_active'] as bool? ?? true,
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
    );
  }

  CatalogProduct copyWith({
    String? categoryId,
    String? categoryName,
    String? preparationStationId,
    String? preparationStationName,
    String? name,
    String? description,
    String? sku,
    double? basePrice,
    double? taxRate,
    bool? trackInventory,
    bool? isConfigurable,
    bool? isActive,
    int? sortOrder,
  }) {
    return CatalogProduct(
      id: id,
      storeId: storeId,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      preparationStationId: preparationStationId ?? this.preparationStationId,
      preparationStationName:
          preparationStationName ?? this.preparationStationName,
      name: name ?? this.name,
      description: description ?? this.description,
      sku: sku ?? this.sku,
      basePrice: basePrice ?? this.basePrice,
      taxRate: taxRate ?? this.taxRate,
      trackInventory: trackInventory ?? this.trackInventory,
      isConfigurable: isConfigurable ?? this.isConfigurable,
      isActive: isActive ?? this.isActive,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }
}
