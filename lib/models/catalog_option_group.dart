import 'catalog_option.dart';

class CatalogOptionGroup {
  const CatalogOptionGroup({
    required this.id,
    required this.storeId,
    required this.name,
    required this.selectionType,
    required this.minimumSelections,
    required this.maximumSelections,
    required this.sortOrder,
    required this.isActive,
    required this.scope,
    required this.categoryId,
    required this.productId,
    required this.options,
  });

  final String id;
  final String storeId;
  final String name;
  final String selectionType;
  final int minimumSelections;
  final int? maximumSelections;
  final int sortOrder;
  final bool isActive;
  final String scope;
  final String? categoryId;
  final String? productId;
  final List<CatalogOption> options;

  factory CatalogOptionGroup.fromMap(Map<String, dynamic> map) {
    final assignmentsRaw = map['option_assignments'];
    final optionsRaw = map['catalog_options'];

    Map<String, dynamic> assignment = <String, dynamic>{};

    if (assignmentsRaw is List && assignmentsRaw.isNotEmpty) {
      assignment = Map<String, dynamic>.from(assignmentsRaw.first as Map);
    }

    return CatalogOptionGroup(
      id: map['id'] as String,
      storeId: map['store_id'] as String,
      name: map['name'] as String? ?? 'Optionsgruppe',
      selectionType: map['selection_type'] as String? ?? 'multiple',
      minimumSelections: (map['minimum_selections'] as num?)?.toInt() ?? 0,
      maximumSelections: (map['maximum_selections'] as num?)?.toInt(),
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      isActive: map['is_active'] as bool? ?? true,
      scope: assignment['scope'] as String? ?? 'global',
      categoryId: assignment['category_id'] as String?,
      productId: assignment['product_id'] as String?,
      options: optionsRaw is List
          ? optionsRaw
                .map(
                  (item) => CatalogOption.fromMap(
                    Map<String, dynamic>.from(item as Map),
                  ),
                )
                .toList(growable: false)
          : const [],
    );
  }
}
