import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/dining_table.dart';
import '../models/store_area.dart';

class StoreOption {
  const StoreOption({required this.id, required this.name});

  final String id;
  final String name;

  factory StoreOption.fromMap(Map<String, dynamic> map) {
    return StoreOption(
      id: map['id'] as String,
      name: map['name'] as String? ?? 'Store',
    );
  }
}

class TablePlanData {
  const TablePlanData({
    required this.storeId,
    required this.storeName,
    required this.areas,
  });

  final String storeId;
  final String storeName;
  final List<StoreArea> areas;
}

class TableService {
  TableService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<StoreOption>> loadAvailableStores() async {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw const AuthException('Kein Benutzer angemeldet.');
    }

    final profile = await _client
        .from('profiles')
        .select('role, default_store_id')
        .eq('id', user.id)
        .single();

    final role = profile['role'] as String? ?? 'employee';

    if (role == 'admin') {
      final rows = await _client
          .from('stores')
          .select('id, name')
          .eq('is_active', true)
          .order('name');

      return rows.map(StoreOption.fromMap).toList(growable: false);
    }

    final storeIds = <String>{};

    final defaultStoreId = profile['default_store_id'] as String?;

    if (defaultStoreId != null && defaultStoreId.isNotEmpty) {
      storeIds.add(defaultStoreId);
    }

    final roleRows = await _client
        .from('user_store_roles')
        .select('store_id')
        .eq('user_id', user.id);

    for (final row in roleRows) {
      final storeId = row['store_id'] as String?;

      if (storeId != null && storeId.isNotEmpty) {
        storeIds.add(storeId);
      }
    }

    if (storeIds.isEmpty) {
      throw StateError('Dem Benutzer ist kein Store zugewiesen.');
    }

    final rows = await _client
        .from('stores')
        .select('id, name')
        .eq('is_active', true)
        .inFilter('id', storeIds.toList())
        .order('name');

    return rows.map(StoreOption.fromMap).toList(growable: false);
  }

  Future<TablePlanData> loadPlanData({required String storeId}) async {
    final availableStores = await loadAvailableStores();

    final allowed = availableStores.any((store) => store.id == storeId);

    if (!allowed) {
      throw StateError('Du hast keinen Zugriff auf diesen Store.');
    }

    final selectedStore = availableStores.firstWhere(
      (store) => store.id == storeId,
    );

    final areaRows = await _client
        .from('store_areas')
        .select('id, store_id, name, sort_order, is_active')
        .eq('store_id', storeId)
        .eq('is_active', true)
        .order('sort_order');

    return TablePlanData(
      storeId: selectedStore.id,
      storeName: selectedStore.name,
      areas: areaRows.map(StoreArea.fromMap).toList(growable: false),
    );
  }

  Future<StoreArea> createArea({
    required String storeId,
    required String name,
  }) async {
    final existingRows = await _client
        .from('store_areas')
        .select('sort_order')
        .eq('store_id', storeId)
        .order('sort_order', ascending: false)
        .limit(1);

    final nextSortOrder = existingRows.isEmpty
        ? 0
        : ((existingRows.first['sort_order'] as num?)?.toInt() ?? 0) + 1;

    final row = await _client
        .from('store_areas')
        .insert({
          'store_id': storeId,
          'name': name,
          'sort_order': nextSortOrder,
          'is_active': true,
        })
        .select('id, store_id, name, sort_order, is_active')
        .single();

    return StoreArea.fromMap(row);
  }

  Future<void> renameArea({
    required String areaId,
    required String name,
  }) async {
    final trimmedName = name.trim();

    if (trimmedName.length < 2) {
      throw ArgumentError(
        'Der Bereichsname muss mindestens '
        '2 Zeichen lang sein.',
      );
    }

    await _client
        .from('store_areas')
        .update({'name': trimmedName})
        .eq('id', areaId);
  }

  Future<List<DiningTable>> loadTables(String areaId) async {
    final rows = await _client
        .from('dining_tables')
        .select(
          'id, store_id, area_id, name, seats, '
          'position_x, position_y, width, height, '
          'shape, rotation, status, is_active',
        )
        .eq('area_id', areaId)
        .eq('is_active', true)
        .order('name');

    return rows.map(DiningTable.fromMap).toList(growable: false);
  }

  Future<void> updatePosition({
    required String tableId,
    required double positionX,
    required double positionY,
  }) async {
    await _client
        .from('dining_tables')
        .update({'position_x': positionX, 'position_y': positionY})
        .eq('id', tableId);
  }

  Future<DiningTable> createTable({
    required String storeId,
    required String areaId,
    required String name,
    required int seats,
    required DiningTableShape shape,
    required double width,
    required double height,
    required double positionX,
    required double positionY,
  }) async {
    final row = await _client
        .from('dining_tables')
        .insert({
          'store_id': storeId,
          'area_id': areaId,
          'name': name,
          'seats': seats,
          'shape': shape.databaseValue,
          'width': width,
          'height': height,
          'position_x': positionX,
          'position_y': positionY,
          'rotation': 0,
          'status': DiningTableStatus.free.databaseValue,
          'is_active': true,
        })
        .select(
          'id, store_id, area_id, name, seats, '
          'position_x, position_y, width, height, '
          'shape, rotation, status, is_active',
        )
        .single();

    return DiningTable.fromMap(row);
  }

  Future<DiningTable> updateTable({required DiningTable table}) async {
    final row = await _client
        .from('dining_tables')
        .update({
          'name': table.name,
          'seats': table.seats,
          'shape': table.shape.databaseValue,
          'width': table.width,
          'height': table.height,
          'rotation': table.rotation,
          'status': table.status.databaseValue,
        })
        .eq('id', table.id)
        .select(
          'id, store_id, area_id, name, seats, '
          'position_x, position_y, width, height, '
          'shape, rotation, status, is_active',
        )
        .single();

    return DiningTable.fromMap(row);
  }

  Future<void> deleteTable(String tableId) async {
    await _client.from('dining_tables').delete().eq('id', tableId);
  }

  RealtimeChannel subscribeToTables({
    required String areaId,
    required void Function() onChanged,
  }) {
    return _client
        .channel('dining-tables-$areaId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'dining_tables',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'area_id',
            value: areaId,
          ),
          callback: (_) => onChanged(),
        )
        .subscribe();
  }

  Future<void> removeChannel(RealtimeChannel? channel) async {
    if (channel != null) {
      await _client.removeChannel(channel);
    }
  }
}
