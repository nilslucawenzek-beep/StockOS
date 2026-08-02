class ServiceProduct {
  const ServiceProduct({
    required this.id,
    required this.storeId,
    required this.categoryId,
    required this.categoryName,
    required this.categoryIconName,
    required this.name,
    required this.basePrice,
    required this.taxRate,
    required this.isConfigurable,
    this.preparationStationId,
    this.preparationStationName,
    this.preparationStationType,
    this.sku,
    this.description,
  });

  final String id;
  final String storeId;
  final String categoryId;
  final String categoryName;
  final String? categoryIconName;
  final String? preparationStationId;
  final String? preparationStationName;
  final String? preparationStationType;
  final String name;
  final String? sku;
  final String? description;
  final double basePrice;
  final double taxRate;
  final bool isConfigurable;

  factory ServiceProduct.fromMap(Map<String, dynamic> map) {
    final categoryRaw = map['product_categories'];
    final stationRaw = map['preparation_stations'];

    final category = categoryRaw is Map
        ? Map<String, dynamic>.from(categoryRaw)
        : <String, dynamic>{};

    final station = stationRaw is Map
        ? Map<String, dynamic>.from(stationRaw)
        : <String, dynamic>{};

    return ServiceProduct(
      id: map['id'] as String,
      storeId: map['store_id'] as String,
      categoryId: map['category_id'] as String,
      categoryName: category['name'] as String? ?? 'Kategorie',
      categoryIconName: category['icon_name'] as String?,
      preparationStationId: map['preparation_station_id'] as String?,
      preparationStationName: station['name'] as String?,
      preparationStationType: station['station_type'] as String?,
      name: map['name'] as String? ?? 'Artikel',
      sku: map['sku'] as String?,
      description: map['description'] as String?,
      basePrice: (map['base_price'] as num?)?.toDouble() ?? 0,
      taxRate: (map['tax_rate'] as num?)?.toDouble() ?? 19,
      isConfigurable: map['is_configurable'] as bool? ?? false,
    );
  }
}
