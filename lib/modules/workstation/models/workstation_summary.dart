class WorkstationSummary {
  const WorkstationSummary({
    required this.stationId,
    required this.stationName,
    required this.iconName,
    required this.colorHex,
    required this.pendingCount,
    required this.preparingCount,
    required this.readyCount,
  });

  final String stationId;
  final String stationName;
  final String iconName;
  final String colorHex;
  final int pendingCount;
  final int preparingCount;
  final int readyCount;

  factory WorkstationSummary.fromMap(Map<String, dynamic> map) {
    return WorkstationSummary(
      stationId: map['station_id'] as String,
      stationName: map['station_name'] as String? ?? 'Station',
      iconName: map['icon_name'] as String? ?? 'counter',
      colorHex: map['color_hex'] as String? ?? '#D4AF37',
      pendingCount: (map['pending_count'] as num?)?.toInt() ?? 0,
      preparingCount: (map['preparing_count'] as num?)?.toInt() ?? 0,
      readyCount: (map['ready_count'] as num?)?.toInt() ?? 0,
    );
  }
}
