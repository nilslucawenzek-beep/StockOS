import 'package:flutter/material.dart';

import '../../../models/dining_table.dart';
import '../models/cart.dart';
import '../models/cart_item.dart';
import '../models/service_option_group.dart';
import '../models/service_product.dart';
import '../services/order_service.dart';

class ServiceOrderPage extends StatefulWidget {
  const ServiceOrderPage({
    required this.table,
    required this.storeName,
    super.key,
  });

  final DiningTable table;
  final String storeName;

  @override
  State<ServiceOrderPage> createState() => _ServiceOrderPageState();
}

class _ServiceOrderPageState extends State<ServiceOrderPage> {
  final OrderService _orderService = OrderService();

  List<ServiceProduct> _products = [];
  ServiceCart _cart = const ServiceCart();
  String? _selectedCategoryId;

  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    try {
      final products = await _orderService.loadActiveProducts(
        widget.table.storeId,
      );

      if (!mounted) return;

      setState(() {
        _products = products;
        _selectedCategoryId = products.isEmpty
            ? null
            : products.first.categoryId;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  List<ServiceProduct> get _visibleProducts {
    final categoryId = _selectedCategoryId;

    if (categoryId == null) return const [];

    return _products
        .where((product) => product.categoryId == categoryId)
        .toList(growable: false);
  }

  List<ServiceProduct> get _categoryRepresentatives {
    final seen = <String>{};
    final result = <ServiceProduct>[];

    for (final product in _products) {
      if (seen.add(product.categoryId)) {
        result.add(product);
      }
    }

    return result;
  }

  Future<void> _openProduct(ServiceProduct product) async {
    List<ServiceOptionGroup> optionGroups;

    try {
      optionGroups = await _orderService.loadProductOptionGroups(product.id);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Optionen konnten nicht geladen '
            'werden: $error',
          ),
          backgroundColor: Colors.red.shade800,
        ),
      );
      return;
    }

    if (!mounted) return;

    final result = await showModalBottomSheet<_ConfiguredProduct>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) {
        return _ProductConfigurationSheet(
          product: product,
          optionGroups: optionGroups,
        );
      },
    );

    if (result == null || !mounted) return;

    setState(() {
      _cart = _cart.addProduct(
        product: product,
        options: result.options,
        note: result.note,
      );
    });
  }

  Future<void> _openCart() async {
    final result = await showModalBottomSheet<ServiceCart>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) {
        return _CartSheet(cart: _cart);
      },
    );

    if (result != null && mounted) {
      setState(() {
        _cart = result;
      });
    }
  }

  Future<void> _sendOrder() async {
    if (_cart.isEmpty || _sending) return;

    setState(() {
      _sending = true;
    });

    try {
      final order = await _orderService.createOrder(
        storeId: widget.table.storeId,
        areaId: widget.table.areaId,
        tableId: widget.table.id,
        cart: _cart,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Bestellung #${order.orderNumber} '
            'wurde gesendet.',
          ),
        ),
      );

      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Bestellung konnte nicht gesendet '
            'werden: $error',
          ),
          backgroundColor: Colors.red.shade800,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.table.name)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.table.name)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Produkte konnten nicht geladen '
                  'werden:\n$_error',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: () {
                    setState(() {
                      _loading = true;
                      _error = null;
                    });
                    _loadProducts();
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Erneut versuchen'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.table.name),
            Text(
              widget.storeName,
              style: const TextStyle(fontSize: 12, color: Colors.white60),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _cart.isEmpty || _sending ? null : _openCart,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(64),
                  ),
                  child: Text(
                    '${_cart.totalQuantity} Artikel · '
                    '${_cart.total.toStringAsFixed(2)} €',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _cart.isEmpty || _sending ? null : _sendOrder,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(64),
                  ),
                  icon: _sending
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send),
                  label: const Text('Senden'),
                ),
              ),
            ],
          ),
        ),
      ),
      body: _products.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Für diesen Store sind noch keine '
                  'aktiven Produkte angelegt.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : Column(
              children: [
                SizedBox(
                  height: 86,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(12),
                    scrollDirection: Axis.horizontal,
                    itemCount: _categoryRepresentatives.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final representative = _categoryRepresentatives[index];
                      final selected =
                          representative.categoryId == _selectedCategoryId;

                      return ChoiceChip(
                        selected: selected,
                        avatar: Icon(
                          _categoryIcon(representative.categoryIconName),
                        ),
                        label: Text(representative.categoryName),
                        onSelected: (_) {
                          setState(() {
                            _selectedCategoryId = representative.categoryId;
                          });
                        },
                      );
                    },
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 14, 12, 100),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 190,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 1.12,
                        ),
                    itemCount: _visibleProducts.length,
                    itemBuilder: (context, index) {
                      final product = _visibleProducts[index];

                      return _ProductTile(
                        product: product,
                        onTap: () => _openProduct(product),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

class _ProductTile extends StatelessWidget {
  const _ProductTile({required this.product, required this.onTap});

  final ServiceProduct product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                _stationIcon(product.preparationStationType),
                size: 30,
                color: const Color(0xFFD4AF37),
              ),
              const Spacer(),
              Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${product.basePrice.toStringAsFixed(2)} €',
                style: const TextStyle(
                  color: Color(0xFFD4AF37),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductConfigurationSheet extends StatefulWidget {
  const _ProductConfigurationSheet({
    required this.product,
    required this.optionGroups,
  });

  final ServiceProduct product;
  final List<ServiceOptionGroup> optionGroups;

  @override
  State<_ProductConfigurationSheet> createState() =>
      _ProductConfigurationSheetState();
}

class _ProductConfigurationSheetState
    extends State<_ProductConfigurationSheet> {
  final TextEditingController _noteController = TextEditingController();

  final Map<String, Set<String>> _selectedOptionIds = {};

  @override
  void initState() {
    super.initState();

    for (final group in widget.optionGroups) {
      final defaults = group.options
          .where((option) => option.isDefault)
          .map((option) => option.id)
          .toSet();

      if (defaults.isNotEmpty) {
        _selectedOptionIds[group.id] = defaults;
      }
    }
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  List<CartOption> get _selectedOptions {
    final result = <CartOption>[];

    for (final group in widget.optionGroups) {
      final selectedIds = _selectedOptionIds[group.id] ?? const {};

      for (final option in group.options) {
        if (!selectedIds.contains(option.id)) continue;

        result.add(
          CartOption(
            optionId: option.id,
            groupId: group.id,
            groupName: group.name,
            optionType: group.isSingleSelection ? 'variant' : 'extra',
            optionName: option.name,
            priceDelta: option.priceDelta,
          ),
        );
      }
    }

    return result;
  }

  double get _currentPrice {
    return widget.product.basePrice +
        _selectedOptions.fold<double>(
          0,
          (sum, option) => sum + option.priceDelta,
        );
  }

  bool _isValid() {
    for (final group in widget.optionGroups) {
      final selectedCount = _selectedOptionIds[group.id]?.length ?? 0;

      if (selectedCount < group.minimumSelections) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Bitte bei „${group.name}“ mindestens '
              '${group.minimumSelections} Option(en) '
              'auswählen.',
            ),
          ),
        );
        return false;
      }

      final maximum = group.maximumSelections;

      if (maximum != null && selectedCount > maximum) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Bei „${group.name}“ sind höchstens '
              '$maximum Option(en) erlaubt.',
            ),
          ),
        );
        return false;
      }
    }

    return true;
  }

  void _toggleMultipleOption({
    required ServiceOptionGroup group,
    required ServiceCatalogOption option,
    required bool selected,
  }) {
    final selectedIds = Set<String>.from(
      _selectedOptionIds[group.id] ?? const {},
    );

    if (selected) {
      final maximum = group.maximumSelections;

      if (maximum != null && selectedIds.length >= maximum) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Bei „${group.name}“ sind höchstens '
              '$maximum Option(en) erlaubt.',
            ),
          ),
        );
        return;
      }

      selectedIds.add(option.id);
    } else {
      selectedIds.remove(option.id);
    }

    setState(() {
      _selectedOptionIds[group.id] = selectedIds;
    });
  }

  void _selectSingleOption({
    required ServiceOptionGroup group,
    required String? optionId,
  }) {
    setState(() {
      if (optionId == null) {
        _selectedOptionIds.remove(group.id);
      } else {
        _selectedOptionIds[group.id] = {optionId};
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          6,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                product.name,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${_currentPrice.toStringAsFixed(2)} €',
                style: const TextStyle(
                  color: Color(0xFFD4AF37),
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (product.description != null &&
                  product.description!.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  product.description!,
                  style: const TextStyle(color: Colors.white60),
                ),
              ],
              if (widget.optionGroups.isNotEmpty) ...[
                const SizedBox(height: 24),
                ...widget.optionGroups.map(
                  (group) => _OptionGroupSection(
                    group: group,
                    selectedIds: _selectedOptionIds[group.id] ?? const {},
                    onMultipleChanged: (option, selected) {
                      _toggleMultipleOption(
                        group: group,
                        option: option,
                        selected: selected,
                      );
                    },
                    onSingleChanged: (optionId) {
                      _selectSingleOption(group: group, optionId: optionId);
                    },
                  ),
                ),
              ],
              const SizedBox(height: 18),
              TextField(
                controller: _noteController,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Notiz',
                  hintText:
                      'z. B. erste Shisha, mild, '
                      'fruchtig frisch',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: () {
                  if (!_isValid()) return;

                  Navigator.of(context).pop(
                    _ConfiguredProduct(
                      options: _selectedOptions,
                      note: _noteController.text.trim(),
                    ),
                  );
                },
                icon: const Icon(Icons.add),
                label: Text(
                  'Hinzufügen · '
                  '${_currentPrice.toStringAsFixed(2)} €',
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(58),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionGroupSection extends StatelessWidget {
  const _OptionGroupSection({
    required this.group,
    required this.selectedIds,
    required this.onMultipleChanged,
    required this.onSingleChanged,
  });

  final ServiceOptionGroup group;
  final Set<String> selectedIds;
  final void Function(ServiceCatalogOption option, bool selected)
  onMultipleChanged;
  final ValueChanged<String?> onSingleChanged;

  @override
  Widget build(BuildContext context) {
    final requiredText = group.minimumSelections > 0 ? ' · Pflicht' : '';

    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${group.name}$requiredText',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            group.isSingleSelection
                ? 'Eine Option auswählen'
                : 'Mehrere Optionen möglich',
            style: const TextStyle(color: Colors.white60, fontSize: 13),
          ),
          const SizedBox(height: 8),
          if (group.isSingleSelection)
            RadioGroup<String>(
              groupValue: selectedIds.firstOrNull,
              onChanged: onSingleChanged,
              child: Column(
                children: group.options
                    .map(
                      (option) => RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        value: option.id,
                        title: Text(option.name),
                        subtitle: _priceSubtitle(option.priceDelta),
                      ),
                    )
                    .toList(growable: false),
              ),
            )
          else
            ...group.options.map(
              (option) => CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: selectedIds.contains(option.id),
                title: Text(option.name),
                subtitle: _priceSubtitle(option.priceDelta),
                onChanged: (selected) {
                  onMultipleChanged(option, selected == true);
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget? _priceSubtitle(double priceDelta) {
    if (priceDelta == 0) return null;

    final prefix = priceDelta > 0 ? '+' : '';

    return Text('$prefix${priceDelta.toStringAsFixed(2)} €');
  }
}

class _ConfiguredProduct {
  const _ConfiguredProduct({required this.options, required this.note});

  final List<CartOption> options;
  final String note;
}

class _CartSheet extends StatefulWidget {
  const _CartSheet({required this.cart});

  final ServiceCart cart;

  @override
  State<_CartSheet> createState() => _CartSheetState();
}

class _CartSheetState extends State<_CartSheet> {
  late ServiceCart _cart;
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _cart = widget.cart;
    _noteController = TextEditingController(text: _cart.generalNote ?? '');
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.86,
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  Text(
                    'Bestellzettel',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _cart.items.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (context, index) {
                  final item = _cart.items[index];

                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(item.product.name),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (item.options.isNotEmpty)
                          ..._groupedOptionLines(item.options),
                        if (item.note != null)
                          Text(
                            item.note!,
                            style: const TextStyle(fontStyle: FontStyle.italic),
                          ),
                        const SizedBox(height: 4),
                        Text(
                          '${item.lineTotal.toStringAsFixed(2)} €',
                          style: const TextStyle(
                            color: Color(0xFFD4AF37),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: () {
                            setState(() {
                              _cart = _cart.changeQuantity(
                                item.key,
                                item.quantity - 1,
                              );
                            });
                          },
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Text(
                          item.quantity.toString(),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            setState(() {
                              _cart = _cart.changeQuantity(
                                item.key,
                                item.quantity + 1,
                              );
                            });
                          },
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: TextField(
                controller: _noteController,
                decoration: const InputDecoration(
                  labelText: 'Allgemeine Bestellnotiz',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Text(
                        'Gesamt',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${_cart.total.toStringAsFixed(2)} €',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFD4AF37),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _cart.isEmpty
                        ? null
                        : () {
                            Navigator.of(
                              context,
                            ).pop(_cart.withGeneralNote(_noteController.text));
                          },
                    icon: const Icon(Icons.check),
                    label: const Text('Warenkorb übernehmen'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(58),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _groupedOptionLines(List<CartOption> options) {
    final grouped = <String, List<String>>{};

    for (final option in options) {
      grouped
          .putIfAbsent(option.groupName, () => <String>[])
          .add(option.optionName);
    }

    return grouped.entries
        .map((entry) => Text('${entry.key}: ${entry.value.join(", ")}'))
        .toList(growable: false);
  }
}

IconData _categoryIcon(String? name) {
  return switch (name) {
    'shisha' => Icons.air,
    'drink' => Icons.local_drink_outlined,
    'cocktail' => Icons.local_bar_outlined,
    'food' => Icons.restaurant_outlined,
    'snack' => Icons.fastfood_outlined,
    'dessert' => Icons.cake_outlined,
    'coffee' => Icons.coffee_outlined,
    'pizza' => Icons.local_pizza_outlined,
    'burger' => Icons.lunch_dining_outlined,
    _ => Icons.category_outlined,
  };
}

IconData _stationIcon(String? type) {
  return switch (type) {
    'bar' => Icons.local_bar_outlined,
    'kitchen' => Icons.restaurant_outlined,
    'shisha' => Icons.air,
    'service' => Icons.room_service_outlined,
    _ => Icons.inventory_2_outlined,
  };
}

extension _FirstOrNullExtension<T> on Iterable<T> {
  T? get firstOrNull {
    final iterator = this.iterator;

    return iterator.moveNext() ? iterator.current : null;
  }
}
