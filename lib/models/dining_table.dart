enum DiningTableStatus {
  free,
  reserved,
  occupied;

  static DiningTableStatus fromDatabase(String? value) {
    return switch (value) {
      'reserved' => DiningTableStatus.reserved,
      'occupied' => DiningTableStatus.occupied,
      _ => DiningTableStatus.free,
    };
  }

  String get databaseValue => switch (this) {
    DiningTableStatus.free => 'free',
    DiningTableStatus.reserved => 'reserved',
    DiningTableStatus.occupied => 'occupied',
  };

  String get label => switch (this) {
    DiningTableStatus.free => 'Frei',
    DiningTableStatus.reserved => 'Reserviert',
    DiningTableStatus.occupied => 'Belegt',
  };
}

enum DiningTableShape {
  rectangle,
  square,
  round;

  static DiningTableShape fromDatabase(String? value) {
    return switch (value) {
      'square' => DiningTableShape.square,
      'round' => DiningTableShape.round,
      _ => DiningTableShape.rectangle,
    };
  }

  String get databaseValue => switch (this) {
    DiningTableShape.rectangle => 'rectangle',
    DiningTableShape.square => 'square',
    DiningTableShape.round => 'round',
  };

  String get label => switch (this) {
    DiningTableShape.rectangle => 'Rechteckig',
    DiningTableShape.square => 'Quadratisch',
    DiningTableShape.round => 'Rund',
  };
}

class DiningTable {
  const DiningTable({
    required this.id,
    required this.storeId,
    required this.areaId,
    required this.name,
    required this.seats,
    required this.positionX,
    required this.positionY,
    required this.width,
    required this.height,
    required this.shape,
    required this.rotation,
    required this.status,
    required this.isActive,
  });

  final String id;
  final String storeId;
  final String areaId;
  final String name;
  final int seats;
  final double positionX;
  final double positionY;
  final double width;
  final double height;
  final DiningTableShape shape;
  final double rotation;
  final DiningTableStatus status;
  final bool isActive;

  factory DiningTable.fromMap(Map<String, dynamic> map) {
    return DiningTable(
      id: map['id'] as String? ?? '',
      storeId: map['store_id'] as String? ?? '',
      areaId: map['area_id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      seats: (map['seats'] as num?)?.toInt() ?? 4,
      positionX: (map['position_x'] as num?)?.toDouble() ?? 0,
      positionY: (map['position_y'] as num?)?.toDouble() ?? 0,
      width: (map['width'] as num?)?.toDouble() ?? 120,
      height: (map['height'] as num?)?.toDouble() ?? 80,
      shape: DiningTableShape.fromDatabase(map['shape'] as String?),
      rotation: (map['rotation'] as num?)?.toDouble() ?? 0,
      status: DiningTableStatus.fromDatabase(map['status'] as String?),
      isActive: map['is_active'] as bool? ?? true,
    );
  }

  DiningTable copyWith({
    String? id,
    String? storeId,
    String? areaId,
    String? name,
    int? seats,
    double? positionX,
    double? positionY,
    double? width,
    double? height,
    DiningTableShape? shape,
    double? rotation,
    DiningTableStatus? status,
    bool? isActive,
  }) {
    return DiningTable(
      id: id ?? this.id,
      storeId: storeId ?? this.storeId,
      areaId: areaId ?? this.areaId,
      name: name ?? this.name,
      seats: seats ?? this.seats,
      positionX: positionX ?? this.positionX,
      positionY: positionY ?? this.positionY,
      width: width ?? this.width,
      height: height ?? this.height,
      shape: shape ?? this.shape,
      rotation: rotation ?? this.rotation,
      status: status ?? this.status,
      isActive: isActive ?? this.isActive,
    );
  }
}
