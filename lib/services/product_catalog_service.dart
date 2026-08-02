import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/catalog_option_group.dart';
import '../models/catalog_product.dart';
import '../models/catalog_store.dart';
import '../models/preparation_station.dart';
import '../models/product_extra.dart';
import '../models/product_category.dart';

class ProductCatalogService {
  ProductCatalogService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<CatalogStore>> loadAvailableStores() async {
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

      return rows.map(CatalogStore.fromMap).toList(growable: false);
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

    return rows.map(CatalogStore.fromMap).toList(growable: false);
  }

  Future<List<ProductCategory>> loadCategories(String storeId) async {
    final rows = await _client
        .from('product_categories')
        .select(
          'id, store_id, name, icon_name, '
          'sort_order, is_active, products(id)',
        )
        .eq('store_id', storeId)
        .order('sort_order')
        .order('name');

    return rows.map(ProductCategory.fromMap).toList(growable: false);
  }

  Future<List<PreparationStation>> loadPreparationStations(
    String storeId,
  ) async {
    final rows = await _client
        .from('preparation_stations')
        .select(
          'id, store_id, name, station_type, '
          'icon_name, color_hex, '
          'sort_order, is_active',
        )
        .eq('store_id', storeId)
        .eq('is_active', true)
        .order('sort_order')
        .order('name');

    return rows.map(PreparationStation.fromMap).toList(growable: false);
  }

  Future<List<PreparationStation>> loadAllPreparationStations(
    String storeId,
  ) async {
    final rows = await _client
        .from('preparation_stations')
        .select(
          'id, store_id, name, station_type, '
          'icon_name, color_hex, '
          'sort_order, is_active',
        )
        .eq('store_id', storeId)
        .order('sort_order')
        .order('name');

    return rows.map(PreparationStation.fromMap).toList(growable: false);
  }

  Future<PreparationStation> createPreparationStation({
    required String storeId,
    required String name,
    required String iconName,
    required String colorHex,
  }) async {
    final existing = await _client
        .from('preparation_stations')
        .select('sort_order')
        .eq('store_id', storeId)
        .order('sort_order', ascending: false)
        .limit(1);

    final nextSortOrder = existing.isEmpty
        ? 0
        : ((existing.first['sort_order'] as num?)?.toInt() ?? 0) + 1;

    final row = await _client
        .from('preparation_stations')
        .insert({
          'store_id': storeId,
          'name': name.trim(),
          'station_type': 'custom',
          'icon_name': iconName,
          'color_hex': colorHex,
          'sort_order': nextSortOrder,
          'is_active': true,
        })
        .select(
          'id, store_id, name, station_type, '
          'icon_name, color_hex, '
          'sort_order, is_active',
        )
        .single();

    return PreparationStation.fromMap(row);
  }

  Future<PreparationStation> updatePreparationStation({
    required String stationId,
    required String name,
    required String iconName,
    required String colorHex,
    required bool isActive,
  }) async {
    final row = await _client
        .from('preparation_stations')
        .update({
          'name': name.trim(),
          'icon_name': iconName,
          'color_hex': colorHex,
          'is_active': isActive,
        })
        .eq('id', stationId)
        .select(
          'id, store_id, name, station_type, '
          'icon_name, color_hex, '
          'sort_order, is_active',
        )
        .single();

    return PreparationStation.fromMap(row);
  }

  Future<void> deletePreparationStation(String stationId) async {
    await _client.rpc(
      'delete_preparation_station',
      params: {'p_station_id': stationId},
    );
  }

  Future<void> reorderPreparationStations(
    List<PreparationStation> stations,
  ) async {
    for (var index = 0; index < stations.length; index++) {
      await _client
          .from('preparation_stations')
          .update({'sort_order': index})
          .eq('id', stations[index].id);
    }
  }

  Future<List<CatalogProduct>> loadProducts(String storeId) async {
    final rows = await _client
        .from('products')
        .select(
          'id, store_id, category_id, '
          'preparation_station_id, name, '
          'description, sku, base_price, tax_rate, '
          'track_inventory, is_configurable, '
          'is_active, sort_order, '
          'product_categories(name), '
          'preparation_stations(name)',
        )
        .eq('store_id', storeId)
        .order('sort_order')
        .order('name');

    return rows.map(CatalogProduct.fromMap).toList(growable: false);
  }

  Future<ProductCategory> createCategory({
    required String storeId,
    required String name,
    required String iconName,
  }) async {
    final existing = await _client
        .from('product_categories')
        .select('sort_order')
        .eq('store_id', storeId)
        .order('sort_order', ascending: false)
        .limit(1);

    final nextSortOrder = existing.isEmpty
        ? 0
        : ((existing.first['sort_order'] as num?)?.toInt() ?? 0) + 1;

    final row = await _client
        .from('product_categories')
        .insert({
          'store_id': storeId,
          'name': name.trim(),
          'icon_name': iconName,
          'sort_order': nextSortOrder,
          'is_active': true,
        })
        .select(
          'id, store_id, name, icon_name, '
          'sort_order, is_active',
        )
        .single();

    return ProductCategory.fromMap({...row, 'product_count': 0});
  }

  Future<void> updateCategory({
    required String categoryId,
    required String name,
    required String iconName,
    required bool isActive,
  }) async {
    await _client
        .from('product_categories')
        .update({
          'name': name.trim(),
          'icon_name': iconName,
          'is_active': isActive,
        })
        .eq('id', categoryId);
  }

  Future<void> setCategoryActive({
    required String categoryId,
    required bool isActive,
  }) async {
    await _client
        .from('product_categories')
        .update({'is_active': isActive})
        .eq('id', categoryId);
  }

  Future<void> deleteCategory(ProductCategory category) async {
    final productRows = await _client
        .from('products')
        .select('id')
        .eq('category_id', category.id)
        .limit(1);

    if (productRows.isNotEmpty) {
      throw StateError(
        'Die Kategorie enthält bereits Produkte '
        'und kann nicht gelöscht werden.',
      );
    }

    await _client.from('product_categories').delete().eq('id', category.id);
  }

  Future<void> reorderCategories(List<ProductCategory> categories) async {
    for (var index = 0; index < categories.length; index++) {
      await _client
          .from('product_categories')
          .update({'sort_order': index})
          .eq('id', categories[index].id);
    }
  }

  Future<List<CatalogOptionGroup>> loadOptionGroups(String storeId) async {
    final rows = await _client
        .from('option_groups')
        .select(
          'id, store_id, name, selection_type, '
          'minimum_selections, maximum_selections, '
          'sort_order, is_active, '
          'option_assignments('
          'scope, category_id, product_id), '
          'catalog_options('
          'id, group_id, name, price_delta, '
          'is_default, is_active, sort_order)',
        )
        .eq('store_id', storeId)
        .order('sort_order')
        .order('name');

    return rows.map(CatalogOptionGroup.fromMap).toList(growable: false);
  }

  Future<void> createOptionGroup({
    required String storeId,
    required String name,
    required String selectionType,
    required String scope,
    required String? categoryId,
    required String? productId,
  }) async {
    final group = await _client
        .from('option_groups')
        .insert({
          'store_id': storeId,
          'name': name.trim(),
          'selection_type': selectionType,
          'minimum_selections': 0,
          'is_active': true,
        })
        .select('id')
        .single();

    await _client.from('option_assignments').insert({
      'group_id': group['id'],
      'scope': scope,
      'category_id': categoryId,
      'product_id': productId,
    });
  }

  Future<void> deleteOptionGroup(String groupId) async {
    await _client.from('option_groups').delete().eq('id', groupId);
  }

  Future<void> createCatalogOption({
    required String groupId,
    required String name,
    required double priceDelta,
  }) async {
    final existing = await _client
        .from('catalog_options')
        .select('sort_order')
        .eq('group_id', groupId)
        .order('sort_order', ascending: false)
        .limit(1);

    final nextOrder = existing.isEmpty
        ? 0
        : ((existing.first['sort_order'] as num?)?.toInt() ?? 0) + 1;

    await _client.from('catalog_options').insert({
      'group_id': groupId,
      'name': name.trim(),
      'price_delta': priceDelta,
      'is_active': true,
      'sort_order': nextOrder,
    });
  }

  Future<void> deleteCatalogOption(String optionId) async {
    await _client.from('catalog_options').delete().eq('id', optionId);
  }

  Future<List<ProductExtra>> loadProductExtras(String productId) async {
    final rows = await _client
        .from('product_extras')
        .select(
          'id, product_id, name, price_delta, '
          'is_active, sort_order',
        )
        .eq('product_id', productId)
        .order('sort_order')
        .order('name');

    return rows.map(ProductExtra.fromMap).toList(growable: false);
  }

  Future<ProductExtra> createProductExtra({
    required String productId,
    required String name,
    required double priceDelta,
  }) async {
    final existing = await _client
        .from('product_extras')
        .select('sort_order')
        .eq('product_id', productId)
        .order('sort_order', ascending: false)
        .limit(1);

    final nextSortOrder = existing.isEmpty
        ? 0
        : ((existing.first['sort_order'] as num?)?.toInt() ?? 0) + 1;

    final row = await _client
        .from('product_extras')
        .insert({
          'product_id': productId,
          'name': name.trim(),
          'price_delta': priceDelta,
          'is_active': true,
          'sort_order': nextSortOrder,
        })
        .select(
          'id, product_id, name, price_delta, '
          'is_active, sort_order',
        )
        .single();

    return ProductExtra.fromMap(row);
  }

  Future<void> updateProductExtra({
    required String extraId,
    required String name,
    required double priceDelta,
    required bool isActive,
  }) async {
    await _client
        .from('product_extras')
        .update({
          'name': name.trim(),
          'price_delta': priceDelta,
          'is_active': isActive,
        })
        .eq('id', extraId);
  }

  Future<void> deleteProductExtra(String extraId) async {
    await _client.from('product_extras').delete().eq('id', extraId);
  }

  Future<void> reorderProductExtras(List<ProductExtra> extras) async {
    for (var index = 0; index < extras.length; index++) {
      await _client
          .from('product_extras')
          .update({'sort_order': index})
          .eq('id', extras[index].id);
    }
  }

  Future<CatalogProduct> createProduct({
    required String storeId,
    required String categoryId,
    required String? preparationStationId,
    required String name,
    required String? description,
    required String? sku,
    required double basePrice,
    required double taxRate,
    required bool trackInventory,
    required bool isConfigurable,
  }) async {
    final existing = await _client
        .from('products')
        .select('sort_order')
        .eq('store_id', storeId)
        .order('sort_order', ascending: false)
        .limit(1);

    final nextSortOrder = existing.isEmpty
        ? 0
        : ((existing.first['sort_order'] as num?)?.toInt() ?? 0) + 1;

    final row = await _client
        .from('products')
        .insert({
          'store_id': storeId,
          'category_id': categoryId,
          'preparation_station_id': preparationStationId,
          'name': name.trim(),
          'description': description?.trim().isEmpty == true
              ? null
              : description?.trim(),
          'sku': sku?.trim().isEmpty == true ? null : sku?.trim(),
          'base_price': basePrice,
          'tax_rate': taxRate,
          'track_inventory': trackInventory,
          'is_configurable': isConfigurable,
          'is_active': true,
          'sort_order': nextSortOrder,
        })
        .select(
          'id, store_id, category_id, '
          'preparation_station_id, name, '
          'description, sku, base_price, tax_rate, '
          'track_inventory, is_configurable, '
          'is_active, sort_order, '
          'product_categories(name), '
          'preparation_stations(name)',
        )
        .single();

    return CatalogProduct.fromMap(row);
  }

  Future<CatalogProduct> updateProduct({
    required String productId,
    required String categoryId,
    required String? preparationStationId,
    required String name,
    required String? description,
    required String? sku,
    required double basePrice,
    required double taxRate,
    required bool trackInventory,
    required bool isConfigurable,
    required bool isActive,
  }) async {
    final row = await _client
        .from('products')
        .update({
          'category_id': categoryId,
          'preparation_station_id': preparationStationId,
          'name': name.trim(),
          'description': description?.trim().isEmpty == true
              ? null
              : description?.trim(),
          'sku': sku?.trim().isEmpty == true ? null : sku?.trim(),
          'base_price': basePrice,
          'tax_rate': taxRate,
          'track_inventory': trackInventory,
          'is_configurable': isConfigurable,
          'is_active': isActive,
        })
        .eq('id', productId)
        .select(
          'id, store_id, category_id, '
          'preparation_station_id, name, '
          'description, sku, base_price, tax_rate, '
          'track_inventory, is_configurable, '
          'is_active, sort_order, '
          'product_categories(name), '
          'preparation_stations(name)',
        )
        .single();

    return CatalogProduct.fromMap(row);
  }

  Future<void> setProductActive({
    required String productId,
    required bool isActive,
  }) async {
    await _client
        .from('products')
        .update({'is_active': isActive})
        .eq('id', productId);
  }

  Future<void> deleteProduct(String productId) async {
    await _client.from('products').delete().eq('id', productId);
  }
}
