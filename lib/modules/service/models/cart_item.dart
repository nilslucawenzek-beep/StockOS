import 'service_product.dart';

class CartOption {
  const CartOption({
    required this.optionId,
    required this.groupId,
    required this.groupName,
    required this.optionType,
    required this.optionName,
    required this.priceDelta,
  });

  final String optionId;
  final String groupId;
  final String groupName;
  final String optionType;
  final String optionName;
  final double priceDelta;

  Map<String, dynamic> toMap() {
    return {
      'product_variant_id': null,
      'product_extra_id': null,
      'option_type': optionType,
      'option_name': optionName,
      'price_delta': priceDelta,
    };
  }
}

class CartItem {
  const CartItem({
    required this.key,
    required this.product,
    required this.quantity,
    required this.options,
    this.note,
  });

  final String key;
  final ServiceProduct product;
  final int quantity;
  final String? note;
  final List<CartOption> options;

  double get optionsTotal =>
      options.fold<double>(0, (sum, option) => sum + option.priceDelta);

  double get unitPrice => product.basePrice + optionsTotal;

  double get lineTotal => unitPrice * quantity;

  CartItem copyWith({int? quantity}) {
    return CartItem(
      key: key,
      product: product,
      quantity: quantity ?? this.quantity,
      options: options,
      note: note,
    );
  }

  Map<String, dynamic> toMap(int sortOrder) {
    return {
      'product_id': product.id,
      'preparation_station_id': product.preparationStationId,
      'product_name': product.name,
      'category_name': product.categoryName,
      'preparation_station_name': product.preparationStationName,
      'preparation_station_type': product.preparationStationType,
      'sku': product.sku,
      'quantity': quantity,
      'base_unit_price': product.basePrice,
      'unit_price': unitPrice,
      'tax_rate': product.taxRate,
      'note': note,
      'sort_order': sortOrder,
      'options': options
          .map((option) => option.toMap())
          .toList(growable: false),
    };
  }
}
