import 'cart_item.dart';
import 'service_product.dart';

class ServiceCart {
  const ServiceCart({this.items = const [], this.generalNote});

  final List<CartItem> items;
  final String? generalNote;

  bool get isEmpty => items.isEmpty;
  int get totalQuantity =>
      items.fold<int>(0, (sum, item) => sum + item.quantity);
  double get total =>
      items.fold<double>(0, (sum, item) => sum + item.lineTotal);

  ServiceCart addProduct({
    required ServiceProduct product,
    required List<CartOption> options,
    String? note,
  }) {
    final normalizedNote = note?.trim();
    final signature = options
        .map(
          (option) =>
              '${option.optionType}:${option.optionName}:'
              '${option.priceDelta}',
        )
        .join('|');

    final key = [product.id, signature, normalizedNote ?? ''].join('::');

    final existingIndex = items.indexWhere((item) => item.key == key);

    if (existingIndex < 0) {
      return ServiceCart(
        generalNote: generalNote,
        items: [
          ...items,
          CartItem(
            key: key,
            product: product,
            quantity: 1,
            options: List.unmodifiable(options),
            note: normalizedNote?.isEmpty == true ? null : normalizedNote,
          ),
        ],
      );
    }

    final updated = List<CartItem>.from(items);
    final current = updated[existingIndex];
    updated[existingIndex] = current.copyWith(quantity: current.quantity + 1);

    return ServiceCart(
      items: List.unmodifiable(updated),
      generalNote: generalNote,
    );
  }

  ServiceCart changeQuantity(String key, int quantity) {
    if (quantity <= 0) {
      return removeItem(key);
    }

    return ServiceCart(
      generalNote: generalNote,
      items: items
          .map(
            (item) =>
                item.key == key ? item.copyWith(quantity: quantity) : item,
          )
          .toList(growable: false),
    );
  }

  ServiceCart removeItem(String key) {
    return ServiceCart(
      generalNote: generalNote,
      items: items.where((item) => item.key != key).toList(growable: false),
    );
  }

  ServiceCart withGeneralNote(String? note) {
    final trimmed = note?.trim();

    return ServiceCart(
      items: items,
      generalNote: trimmed?.isEmpty == true ? null : trimmed,
    );
  }

  List<Map<String, dynamic>> toMapList() {
    return [
      for (var index = 0; index < items.length; index++)
        items[index].toMap(index),
    ];
  }
}
