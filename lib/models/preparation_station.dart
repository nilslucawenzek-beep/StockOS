class PreparationStation {
  const PreparationStation({
    required this.id,
    required this.storeId,
    required this.name,
    required this.stationType,
    required this.iconName,
    required this.colorHex,
    required this.sortOrder,
    required this.isActive,
  });

  final String id;
  final String storeId;
  final String name;

  /// Bleibt aus Kompatibilitätsgründen erhalten.
  /// Frei angelegte Stationen verwenden standardmäßig `custom`.
  final String stationType;

  final String iconName;
  final String colorHex;
  final int sortOrder;
  final bool isActive;

  factory PreparationStation.fromMap(Map<String, dynamic> map) {
    return PreparationStation(
      id: map['id'] as String,
      storeId: map['store_id'] as String,
      name: map['name'] as String? ?? 'Station',
      stationType: map['station_type'] as String? ?? 'custom',
      iconName: map['icon_name'] as String? ?? 'counter',
      colorHex: map['color_hex'] as String? ?? '#D4AF37',
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      isActive: map['is_active'] as bool? ?? true,
    );
  }

  PreparationStation copyWith({
    String? name,
    String? stationType,
    String? iconName,
    String? colorHex,
    int? sortOrder,
    bool? isActive,
  }) {
    return PreparationStation(
      id: id,
      storeId: storeId,
      name: name ?? this.name,
      stationType: stationType ?? this.stationType,
      iconName: iconName ?? this.iconName,
      colorHex: colorHex ?? this.colorHex,
      sortOrder: sortOrder ?? this.sortOrder,
      isActive: isActive ?? this.isActive,
    );
  }
}
