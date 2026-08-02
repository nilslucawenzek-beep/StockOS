import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/cart.dart';
import '../models/order.dart';
import '../models/service_option_group.dart';
import '../models/service_product.dart';

class OrderService {
  OrderService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<ServiceProduct>> loadActiveProducts(String storeId) async {
    final rows = await _client
        .from('products')
        .select(
          'id, store_id, category_id, '
          'preparation_station_id, name, sku, '
          'description, base_price, tax_rate, '
          'is_configurable, '
          'product_categories!inner('
          'name, icon_name, is_active), '
          'preparation_stations('
          'name, station_type, is_active)',
        )
        .eq('store_id', storeId)
        .eq('is_active', true)
        .eq('product_categories.is_active', true)
        .order('sort_order')
        .order('name');

    return rows.map(ServiceProduct.fromMap).toList(growable: false);
  }

  Future<List<ServiceOptionGroup>> loadProductOptionGroups(
    String productId,
  ) async {
    final result = await _client.rpc(
      'get_product_options',
      params: {'p_product_id': productId},
    );

    if (result is! List || result.isEmpty) {
      return const [];
    }

    final rows = result
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);

    final groupedRows = <String, List<Map<String, dynamic>>>{};

    for (final row in rows) {
      final groupId = row['group_id'] as String;

      groupedRows.putIfAbsent(groupId, () => <Map<String, dynamic>>[]).add(row);
    }

    final groups =
        groupedRows.values
            .map(ServiceOptionGroup.fromRows)
            .toList(growable: false)
          ..sort((left, right) => left.sortOrder.compareTo(right.sortOrder));

    return groups;
  }

  Future<ServiceOrder> createOrder({
    required String storeId,
    required String areaId,
    required String tableId,
    required ServiceCart cart,
  }) async {
    if (cart.isEmpty) {
      throw StateError('Die Bestellung enthält keine Artikel.');
    }

    final result = await _client.rpc(
      'create_service_order',
      params: {
        'p_store_id': storeId,
        'p_area_id': areaId,
        'p_table_id': tableId,
        'p_general_note': cart.generalNote,
        'p_items': cart.toMapList(),
      },
    );

    if (result is! Map) {
      throw StateError('Bestellung konnte nicht gelesen werden.');
    }

    return ServiceOrder.fromMap(Map<String, dynamic>.from(result));
  }
}
