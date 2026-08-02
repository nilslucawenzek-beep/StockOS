class TableOverviewItem {
  const TableOverviewItem({
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.options,
    this.note,
  });

  final String name;
  final double quantity;
  final double unitPrice;
  final List<String> options;
  final String? note;

  factory TableOverviewItem.fromMap(Map<String, dynamic> map) {
    final rawOptions = map['options'];

    return TableOverviewItem(
      name: map['product_name'] as String? ?? 'Artikel',
      quantity: (map['quantity'] as num?)?.toDouble() ?? 1,
      unitPrice: (map['unit_price'] as num?)?.toDouble() ?? 0,
      note: map['note'] as String?,
      options: rawOptions is List
          ? rawOptions.map((item) => item.toString()).toList()
          : const [],
    );
  }
}

class TableOverview {
  const TableOverview({
    required this.tableId,
    required this.tableName,
    required this.sessionId,
    required this.total,
    required this.items,
  });

  final String tableId;
  final String tableName;
  final String sessionId;
  final double total;
  final List<TableOverviewItem> items;

  factory TableOverview.fromMap(Map<String, dynamic> map) {
    final rawItems = map['items'];

    return TableOverview(
      tableId: map['table_id'] as String,
      tableName: map['table_name'] as String? ?? 'Tisch',
      sessionId: map['session_id'] as String,
      total: (map['total'] as num?)?.toDouble() ?? 0,
      items: rawItems is List
          ? rawItems
                .map(
                  (item) => TableOverviewItem.fromMap(
                    Map<String, dynamic>.from(item as Map),
                  ),
                )
                .toList(growable: false)
          : const [],
    );
  }
}
