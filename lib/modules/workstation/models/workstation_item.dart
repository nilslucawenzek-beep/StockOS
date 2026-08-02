class WorkstationItemOption {
  const WorkstationItemOption({required this.name, required this.priceDelta});

  final String name;
  final double priceDelta;

  factory WorkstationItemOption.fromMap(Map<String, dynamic> map) {
    return WorkstationItemOption(
      name: map['option_name'] as String? ?? 'Option',
      priceDelta: (map['price_delta'] as num?)?.toDouble() ?? 0,
    );
  }
}

class WorkstationItem {
  const WorkstationItem({
    required this.id,
    required this.orderId,
    required this.stationId,
    required this.tableId,
    required this.tableName,
    required this.productName,
    required this.quantity,
    required this.status,
    required this.createdAt,
    required this.options,
    this.note,
  });

  final String id;
  final String orderId;
  final String stationId;
  final String tableId;
  final String tableName;
  final String productName;
  final double quantity;
  final String status;
  final String? note;
  final DateTime createdAt;
  final List<WorkstationItemOption> options;

  Duration get waitingTime {
    return DateTime.now().difference(createdAt);
  }

  factory WorkstationItem.fromMap(Map<String, dynamic> map) {
    final rawOptions = map['options'];

    return WorkstationItem(
      id: map['id'] as String,
      orderId: map['order_id'] as String,
      stationId: map['preparation_station_id'] as String,
      tableId: map['table_id'] as String,
      tableName: map['table_name'] as String? ?? 'Tisch',
      productName: map['product_name'] as String? ?? 'Artikel',
      quantity: (map['quantity'] as num?)?.toDouble() ?? 1,
      status: map['status'] as String? ?? 'pending',
      note: map['note'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      options: rawOptions is List
          ? rawOptions
                .map(
                  (item) => WorkstationItemOption.fromMap(
                    Map<String, dynamic>.from(item as Map),
                  ),
                )
                .toList(growable: false)
          : const [],
    );
  }
}
