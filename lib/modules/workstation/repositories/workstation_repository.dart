import 'package:supabase_flutter/supabase_flutter.dart';

class WorkstationRepository {
  WorkstationRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<Map<String, dynamic>>> loadQueueRows(String stationId) async {
    final result = await _client.rpc(
      'get_workstation_queue',
      params: {'p_station_id': stationId},
    );

    if (result is! List) return const [];

    return result
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  Future<List<Map<String, dynamic>>> loadSummaryRows(String storeId) async {
    final result = await _client.rpc(
      'get_workstation_summary',
      params: {'p_store_id': storeId},
    );

    if (result is! List) return const [];

    return result
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  Future<List<Map<String, dynamic>>> loadTableRows(String storeId) async {
    final result = await _client.rpc(
      'get_open_table_overview',
      params: {'p_store_id': storeId},
    );

    if (result is! List) return const [];

    return result
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  Future<void> updateStatus(String itemId, String status) {
    return _client.rpc(
      'update_workstation_item_status',
      params: {'p_item_id': itemId, 'p_status': status},
    );
  }

  List<RealtimeChannel> watchStation({
    required String stationId,
    required void Function() onChanged,
  }) {
    final queueChannel = _client
        .channel('workstation-queue-$stationId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'order_items',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'preparation_station_id',
            value: stationId,
          ),
          callback: (_) => onChanged(),
        )
        .subscribe();

    // Optionen werden unmittelbar nach der Position gespeichert.
    // Ein eigener Listener verhindert, dass die Karte kurz ohne
    // Ice Bazooka, Notizoptionen usw. angezeigt bleibt.
    final optionsChannel = _client
        .channel('workstation-options-$stationId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'order_item_options',
          callback: (_) => onChanged(),
        )
        .subscribe();

    final ordersChannel = _client
        .channel('workstation-orders-$stationId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'orders',
          callback: (_) => onChanged(),
        )
        .subscribe();

    final sessionsChannel = _client
        .channel('workstation-sessions-$stationId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'service_sessions',
          callback: (_) => onChanged(),
        )
        .subscribe();

    return [queueChannel, optionsChannel, ordersChannel, sessionsChannel];
  }

  List<RealtimeChannel> watchSummary({
    required String storeId,
    required void Function() onChanged,
  }) {
    final itemsChannel = _client
        .channel('workstation-summary-items-$storeId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'order_items',
          callback: (_) => onChanged(),
        )
        .subscribe();

    final stationsChannel = _client
        .channel('workstation-summary-stations-$storeId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'preparation_stations',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'store_id',
            value: storeId,
          ),
          callback: (_) => onChanged(),
        )
        .subscribe();

    return [itemsChannel, stationsChannel];
  }

  Future<void> removeChannels(Iterable<RealtimeChannel> channels) async {
    for (final channel in channels) {
      await _client.removeChannel(channel);
    }
  }
}
