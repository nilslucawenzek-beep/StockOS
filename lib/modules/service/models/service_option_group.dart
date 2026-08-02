class ServiceCatalogOption {
  const ServiceCatalogOption({
    required this.id,
    required this.name,
    required this.priceDelta,
    required this.isDefault,
    required this.sortOrder,
  });

  final String id;
  final String name;
  final double priceDelta;
  final bool isDefault;
  final int sortOrder;

  factory ServiceCatalogOption.fromMap(Map<String, dynamic> map) {
    return ServiceCatalogOption(
      id: map['option_id'] as String,
      name: map['option_name'] as String? ?? 'Option',
      priceDelta: (map['price_delta'] as num?)?.toDouble() ?? 0,
      isDefault: map['is_default'] as bool? ?? false,
      sortOrder: (map['option_sort_order'] as num?)?.toInt() ?? 0,
    );
  }
}

class ServiceOptionGroup {
  const ServiceOptionGroup({
    required this.id,
    required this.name,
    required this.selectionType,
    required this.minimumSelections,
    required this.maximumSelections,
    required this.sortOrder,
    required this.options,
  });

  final String id;
  final String name;
  final String selectionType;
  final int minimumSelections;
  final int? maximumSelections;
  final int sortOrder;
  final List<ServiceCatalogOption> options;

  bool get isSingleSelection => selectionType == 'single';

  factory ServiceOptionGroup.fromRows(List<Map<String, dynamic>> rows) {
    final first = rows.first;

    final options =
        rows.map(ServiceCatalogOption.fromMap).toList(growable: false)
          ..sort((left, right) => left.sortOrder.compareTo(right.sortOrder));

    return ServiceOptionGroup(
      id: first['group_id'] as String,
      name: first['group_name'] as String? ?? 'Optionen',
      selectionType: first['selection_type'] as String? ?? 'multiple',
      minimumSelections: (first['minimum_selections'] as num?)?.toInt() ?? 0,
      maximumSelections: (first['maximum_selections'] as num?)?.toInt(),
      sortOrder: (first['group_sort_order'] as num?)?.toInt() ?? 0,
      options: List.unmodifiable(options),
    );
  }
}
