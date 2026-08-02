class ServiceOrder {
  const ServiceOrder({
    required this.id,
    required this.sessionId,
    required this.storeId,
    required this.employeeId,
    required this.orderNumber,
    required this.status,
    required this.total,
    required this.openedAt,
    this.areaId,
    this.tableId,
    this.generalNote,
  });

  final String id;
  final String sessionId;
  final String storeId;
  final String? areaId;
  final String? tableId;
  final String employeeId;
  final int orderNumber;
  final String status;
  final String? generalNote;
  final double total;
  final DateTime openedAt;

  factory ServiceOrder.fromMap(Map<String, dynamic> map) {
    return ServiceOrder(
      id: map['id'] as String,
      sessionId: map['session_id'] as String,
      storeId: map['store_id'] as String,
      areaId: map['area_id'] as String?,
      tableId: map['table_id'] as String?,
      employeeId: map['employee_id'] as String,
      orderNumber: (map['order_number'] as num?)?.toInt() ?? 0,
      status: map['status'] as String? ?? 'open',
      generalNote: map['general_note'] as String?,
      total: (map['total'] as num?)?.toDouble() ?? 0,
      openedAt: DateTime.parse(map['opened_at'] as String),
    );
  }
}
