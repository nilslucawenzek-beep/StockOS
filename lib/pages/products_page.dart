import 'package:flutter/material.dart';

import '../models/catalog_product.dart';
import '../models/catalog_store.dart';
import '../models/preparation_station.dart';
import '../models/product_category.dart';
import 'catalog_options_page.dart';
import 'product_extras_page.dart';
import 'preparation_stations_page.dart';
import '../services/product_catalog_service.dart';

enum _CatalogSection { categories, products }

class ProductsPage extends StatefulWidget {
  const ProductsPage({required this.canWrite, super.key});

  final bool canWrite;

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  final ProductCatalogService _service = ProductCatalogService();

  final TextEditingController _searchController = TextEditingController();

  List<CatalogStore> _stores = [];
  CatalogStore? _selectedStore;
  List<ProductCategory> _categories = [];
  List<CatalogProduct> _products = [];
  List<PreparationStation> _stations = [];

  _CatalogSection _section = _CatalogSection.categories;

  bool _loading = true;
  bool _saving = false;
  String _searchQuery = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _loadInitialData();
  }

  @override
  void dispose() {
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();

    super.dispose();
  }

  void _onSearchChanged() {
    final next = _searchController.text.trim().toLowerCase();

    if (next == _searchQuery) return;

    setState(() {
      _searchQuery = next;
    });
  }

  List<ProductCategory> get _visibleCategories {
    if (_searchQuery.isEmpty) return _categories;

    return _categories
        .where((category) => category.name.toLowerCase().contains(_searchQuery))
        .toList(growable: false);
  }

  List<CatalogProduct> get _visibleProducts {
    if (_searchQuery.isEmpty) return _products;

    return _products
        .where(
          (product) =>
              product.name.toLowerCase().contains(_searchQuery) ||
              product.categoryName.toLowerCase().contains(_searchQuery) ||
              (product.sku ?? '').toLowerCase().contains(_searchQuery),
        )
        .toList(growable: false);
  }

  Future<void> _loadInitialData() async {
    try {
      final stores = await _service.loadAvailableStores();

      if (stores.isEmpty) {
        throw StateError('Es ist kein verfügbarer Store vorhanden.');
      }

      final store = stores.first;

      final data = await Future.wait<dynamic>([
        _service.loadCategories(store.id),
        _service.loadProducts(store.id),
        _service.loadPreparationStations(store.id),
      ]);

      if (!mounted) return;

      setState(() {
        _stores = stores;
        _selectedStore = store;
        _categories = List<ProductCategory>.from(data[0] as List);
        _products = List<CatalogProduct>.from(data[1] as List);
        _stations = List<PreparationStation>.from(data[2] as List);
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

  Future<void> _selectStore(CatalogStore store) async {
    if (_selectedStore?.id == store.id) return;

    setState(() {
      _selectedStore = store;
      _categories = [];
      _products = [];
      _stations = [];
      _loading = true;
      _error = null;
    });

    try {
      final data = await Future.wait<dynamic>([
        _service.loadCategories(store.id),
        _service.loadProducts(store.id),
        _service.loadPreparationStations(store.id),
      ]);

      if (!mounted) return;

      setState(() {
        _categories = List<ProductCategory>.from(data[0] as List);
        _products = List<CatalogProduct>.from(data[1] as List);
        _stations = List<PreparationStation>.from(data[2] as List);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _refresh() async {
    final store = _selectedStore;
    if (store == null) return;

    try {
      final data = await Future.wait<dynamic>([
        _service.loadCategories(store.id),
        _service.loadProducts(store.id),
        _service.loadPreparationStations(store.id),
      ]);

      if (!mounted) return;

      setState(() {
        _categories = List<ProductCategory>.from(data[0] as List);
        _products = List<CatalogProduct>.from(data[1] as List);
        _stations = List<PreparationStation>.from(data[2] as List);
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        'Daten konnten nicht aktualisiert werden: '
        '$error',
        isError: true,
      );
    }
  }

  Future<void> _openOptionsPage() async {
    final store = _selectedStore;

    if (store == null) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) {
          return CatalogOptionsPage(
            store: store,
            categories: _categories,
            products: _products,
            canWrite: widget.canWrite,
          );
        },
      ),
    );
  }

  Future<void> _openStationsPage() async {
    final store = _selectedStore;

    if (store == null) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) {
          return PreparationStationsPage(
            store: store,
            canWrite: widget.canWrite,
          );
        },
      ),
    );

    if (mounted) {
      await _refresh();
    }
  }

  Future<void> _createCategory() async {
    final store = _selectedStore;
    if (store == null || _saving || !widget.canWrite) {
      return;
    }

    final result = await showDialog<_CategoryFormResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return const _CategoryDialog(
          title: 'Kategorie anlegen',
          submitLabel: 'Anlegen',
        );
      },
    );

    if (result == null || !mounted) return;

    setState(() {
      _saving = true;
    });

    try {
      final category = await _service.createCategory(
        storeId: store.id,
        name: result.name,
        iconName: result.iconName,
      );

      if (!mounted) return;

      setState(() {
        _categories = [..._categories, category];
      });

      _showMessage('${category.name} wurde angelegt.');
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        'Kategorie konnte nicht angelegt werden: '
        '$error',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<void> _editCategory(ProductCategory category) async {
    if (_saving || !widget.canWrite) return;

    final result = await showDialog<_CategoryFormResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return _CategoryDialog(
          title: 'Kategorie bearbeiten',
          submitLabel: 'Speichern',
          initialName: category.name,
          initialIconName: category.iconName ?? 'category',
          initialIsActive: category.isActive,
          showActiveSwitch: true,
        );
      },
    );

    if (result == null || !mounted) return;

    setState(() {
      _saving = true;
    });

    try {
      await _service.updateCategory(
        categoryId: category.id,
        name: result.name,
        iconName: result.iconName,
        isActive: result.isActive,
      );

      if (!mounted) return;

      setState(() {
        _categories = _categories
            .map(
              (item) => item.id == category.id
                  ? item.copyWith(
                      name: result.name,
                      iconName: result.iconName,
                      isActive: result.isActive,
                    )
                  : item,
            )
            .toList(growable: false);
      });
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        'Kategorie konnte nicht gespeichert '
        'werden: $error',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<void> _deleteCategory(ProductCategory category) async {
    if (_saving || !widget.canWrite) return;

    final confirmed = await _confirmDelete(
      title: 'Kategorie löschen?',
      message:
          '${category.name} wird dauerhaft gelöscht. '
          'Das ist nur möglich, wenn noch keine '
          'Produkte zugeordnet sind.',
    );

    if (!confirmed || !mounted) return;

    setState(() {
      _saving = true;
    });

    try {
      await _service.deleteCategory(category);

      if (!mounted) return;

      setState(() {
        _categories = _categories
            .where((item) => item.id != category.id)
            .toList(growable: false);
      });
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        'Kategorie konnte nicht gelöscht werden: '
        '$error',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<void> _reorderCategories(int oldIndex, int newIndex) async {
    if (!widget.canWrite || _saving || _searchQuery.isNotEmpty) {
      return;
    }

    final reordered = List<ProductCategory>.from(_categories);

    final moved = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, moved);

    setState(() {
      _categories = reordered;
      _saving = true;
    });

    try {
      await _service.reorderCategories(reordered);
    } catch (error) {
      if (!mounted) return;
      await _refresh();

      _showMessage(
        'Reihenfolge konnte nicht gespeichert '
        'werden: $error',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<void> _createProduct() async {
    final store = _selectedStore;

    if (store == null || _saving || !widget.canWrite) {
      return;
    }

    if (_categories.where((item) => item.isActive).isEmpty) {
      _showMessage(
        'Lege zuerst mindestens eine aktive '
        'Kategorie an.',
        isError: true,
      );
      return;
    }

    final result = await showDialog<_ProductFormResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return _ProductDialog(
          title: 'Artikel anlegen',
          submitLabel: 'Anlegen',
          categories: _categories,
          stations: _stations,
        );
      },
    );

    if (result == null || !mounted) return;

    setState(() {
      _saving = true;
    });

    try {
      final product = await _service.createProduct(
        storeId: store.id,
        categoryId: result.categoryId,
        preparationStationId: result.preparationStationId,
        name: result.name,
        description: result.description,
        sku: result.sku,
        basePrice: result.basePrice,
        taxRate: result.taxRate,
        trackInventory: result.trackInventory,
        isConfigurable: result.isConfigurable,
      );

      if (!mounted) return;

      setState(() {
        _products = [..._products, product];
      });

      _showMessage('${product.name} wurde angelegt.');
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        'Artikel konnte nicht angelegt werden: '
        '$error',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<void> _openProductExtras(CatalogProduct product) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) {
          return ProductExtrasPage(product: product, canWrite: widget.canWrite);
        },
      ),
    );
  }

  Future<void> _editProduct(CatalogProduct product) async {
    if (_saving || !widget.canWrite) return;

    final result = await showDialog<_ProductFormResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return _ProductDialog(
          title: 'Artikel bearbeiten',
          submitLabel: 'Speichern',
          categories: _categories,
          stations: _stations,
          product: product,
        );
      },
    );

    if (result == null || !mounted) return;

    setState(() {
      _saving = true;
    });

    try {
      final updated = await _service.updateProduct(
        productId: product.id,
        categoryId: result.categoryId,
        preparationStationId: result.preparationStationId,
        name: result.name,
        description: result.description,
        sku: result.sku,
        basePrice: result.basePrice,
        taxRate: result.taxRate,
        trackInventory: result.trackInventory,
        isConfigurable: result.isConfigurable,
        isActive: result.isActive,
      );

      if (!mounted) return;

      setState(() {
        _products = _products
            .map((item) => item.id == product.id ? updated : item)
            .toList(growable: false);
      });
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        'Artikel konnte nicht gespeichert werden: '
        '$error',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<void> _toggleProduct(CatalogProduct product, bool value) async {
    if (_saving || !widget.canWrite) return;

    setState(() {
      _saving = true;
    });

    try {
      await _service.setProductActive(productId: product.id, isActive: value);

      if (!mounted) return;

      setState(() {
        _products = _products
            .map(
              (item) =>
                  item.id == product.id ? item.copyWith(isActive: value) : item,
            )
            .toList(growable: false);
      });
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        'Status konnte nicht geändert werden: '
        '$error',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<void> _deleteProduct(CatalogProduct product) async {
    if (_saving || !widget.canWrite) return;

    final confirmed = await _confirmDelete(
      title: 'Artikel löschen?',
      message: '${product.name} wird dauerhaft gelöscht.',
    );

    if (!confirmed || !mounted) return;

    setState(() {
      _saving = true;
    });

    try {
      await _service.deleteProduct(product.id);

      if (!mounted) return;

      setState(() {
        _products = _products
            .where((item) => item.id != product.id)
            .toList(growable: false);
      });
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        'Artikel konnte nicht gelöscht werden: '
        '$error',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<bool> _confirmDelete({
    required String title,
    required String message,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('Abbrechen'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red.shade800,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('Löschen'),
            ),
          ],
        );
      },
    );

    return result == true;
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade800 : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Produktkatalog konnte nicht '
                'geladen werden:\n$_error',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () {
                  setState(() {
                    _loading = true;
                    _error = null;
                  });
                  _loadInitialData();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Erneut versuchen'),
              ),
            ],
          ),
        ),
      );
    }

    final compact = MediaQuery.sizeOf(context).width < 700;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: !widget.canWrite
          ? null
          : FloatingActionButton.extended(
              onPressed: _saving
                  ? null
                  : _section == _CatalogSection.categories
                  ? _createCategory
                  : _createProduct,
              backgroundColor: const Color(0xFFD4AF37),
              foregroundColor: Colors.black,
              icon: const Icon(Icons.add),
              label: Text(
                _section == _CatalogSection.categories
                    ? 'Kategorie'
                    : 'Artikel',
              ),
            ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _CatalogHeader(
                stores: _stores,
                selectedStore: _selectedStore,
                compact: compact,
                searchController: _searchController,
                saving: _saving,
                section: _section,
                onStoreSelected: _selectStore,
                onOptionsPressed: _openOptionsPage,
                onStationsPressed: _openStationsPage,
                onSectionSelected: (section) {
                  setState(() {
                    _section = section;
                    _searchController.clear();
                  });
                },
              ),
            ),
            if (_section == _CatalogSection.categories)
              _buildCategoriesSliver()
            else
              _buildProductsSliver(compact),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoriesSliver() {
    if (_categories.isEmpty) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: _EmptyState(
          icon: Icons.category_outlined,
          title: 'Noch keine Kategorien angelegt.',
          description:
              'Lege Kategorien wie Shishas, '
              'Getränke, Cocktails oder Snacks an.',
        ),
      );
    }

    if (_visibleCategories.isEmpty) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: Text('Keine Kategorien passen zu deiner Suche.')),
      );
    }

    if (_searchQuery.isNotEmpty) {
      return SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
        sliver: SliverList.builder(
          itemCount: _visibleCategories.length,
          itemBuilder: (context, index) {
            final category = _visibleCategories[index];

            return _CategoryCard(
              key: ValueKey(category.id),
              category: category,
              canWrite: widget.canWrite,
              showDragHandle: false,
              onEdit: () => _editCategory(category),
              onDelete: () => _deleteCategory(category),
            );
          },
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
      sliver: SliverReorderableList(
        itemCount: _categories.length,
        onReorderItem: _reorderCategories,
        itemBuilder: (context, index) {
          final category = _categories[index];

          return _CategoryCard(
            key: ValueKey(category.id),
            category: category,
            canWrite: widget.canWrite,
            showDragHandle: widget.canWrite,
            dragIndex: index,
            onEdit: () => _editCategory(category),
            onDelete: () => _deleteCategory(category),
          );
        },
      ),
    );
  }

  Widget _buildProductsSliver(bool compact) {
    if (_products.isEmpty) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: _EmptyState(
          icon: Icons.inventory_2_outlined,
          title: 'Noch keine Artikel angelegt.',
          description:
              'Lege Produkte wie Traube Minze, '
              'Pepsi Zero, Burger oder Cocktails an.',
        ),
      );
    }

    if (_visibleProducts.isEmpty) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: Text('Keine Artikel passen zu deiner Suche.')),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
      sliver: SliverGrid.builder(
        itemCount: _visibleProducts.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: compact ? 1 : 3,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: compact ? 2.45 : 1.6,
        ),
        itemBuilder: (context, index) {
          final product = _visibleProducts[index];

          return _ProductCard(
            product: product,
            canWrite: widget.canWrite,
            onExtras: () => _openProductExtras(product),
            onEdit: () => _editProduct(product),
            onDelete: () => _deleteProduct(product),
            onActiveChanged: (value) {
              _toggleProduct(product, value);
            },
          );
        },
      ),
    );
  }
}

class _CatalogHeader extends StatelessWidget {
  const _CatalogHeader({
    required this.stores,
    required this.selectedStore,
    required this.compact,
    required this.searchController,
    required this.saving,
    required this.section,
    required this.onStoreSelected,
    required this.onOptionsPressed,
    required this.onStationsPressed,
    required this.onSectionSelected,
  });

  final List<CatalogStore> stores;
  final CatalogStore? selectedStore;
  final bool compact;
  final TextEditingController searchController;
  final bool saving;
  final _CatalogSection section;
  final ValueChanged<CatalogStore> onStoreSelected;
  final VoidCallback onOptionsPressed;
  final VoidCallback onStationsPressed;
  final ValueChanged<_CatalogSection> onSectionSelected;

  @override
  Widget build(BuildContext context) {
    final selector = DropdownButtonFormField<String>(
      initialValue: selectedStore?.id,
      decoration: const InputDecoration(
        labelText: 'Store',
        prefixIcon: Icon(Icons.storefront_outlined),
        border: OutlineInputBorder(),
      ),
      items: stores
          .map(
            (store) => DropdownMenuItem<String>(
              value: store.id,
              child: Text(store.name),
            ),
          )
          .toList(growable: false),
      onChanged: saving
          ? null
          : (storeId) {
              if (storeId == null) return;
              onStoreSelected(stores.firstWhere((item) => item.id == storeId));
            },
    );

    final search = TextField(
      controller: searchController,
      decoration: InputDecoration(
        labelText: section == _CatalogSection.categories
            ? 'Kategorie suchen'
            : 'Artikel suchen',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: searchController.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Suche löschen',
                onPressed: searchController.clear,
                icon: const Icon(Icons.close),
              ),
        border: const OutlineInputBorder(),
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Produktkatalog',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          const Text(
            'Der Katalog wird vollständig vom '
            'jeweiligen Unternehmen gepflegt.',
            style: TextStyle(color: Colors.white60),
          ),
          const SizedBox(height: 20),
          if (compact) ...[
            selector,
            const SizedBox(height: 14),
            search,
          ] else
            Row(
              children: [
                SizedBox(width: 280, child: selector),
                const SizedBox(width: 14),
                Expanded(child: search),
              ],
            ),
          const SizedBox(height: 18),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<_CatalogSection>(
              segments: const [
                ButtonSegment(
                  value: _CatalogSection.categories,
                  icon: Icon(Icons.category_outlined),
                  label: Text('Kategorien'),
                ),
                ButtonSegment(
                  value: _CatalogSection.products,
                  icon: Icon(Icons.inventory_2_outlined),
                  label: Text('Artikel'),
                ),
              ],
              selected: {section},
              onSelectionChanged: saving
                  ? null
                  : (selection) {
                      onSectionSelected(selection.first);
                    },
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              OutlinedButton.icon(
                onPressed: saving ? null : onOptionsPressed,
                icon: const Icon(Icons.tune),
                label: const Text('Optionen verwalten'),
              ),
              OutlinedButton.icon(
                onPressed: saving ? null : onStationsPressed,
                icon: const Icon(Icons.room_service_outlined),
                label: const Text('Stationen verwalten'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required super.key,
    required this.category,
    required this.canWrite,
    required this.showDragHandle,
    required this.onEdit,
    required this.onDelete,
    this.dragIndex,
  });

  final ProductCategory category;
  final bool canWrite;
  final bool showDragHandle;
  final int? dragIndex;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFD4AF37).withValues(alpha: 0.12),
          foregroundColor: const Color(0xFFD4AF37),
          child: Icon(_iconForName(category.iconName)),
        ),
        title: Text(category.name),
        subtitle: Text(
          '${category.productCount} Artikel · '
          '${category.isActive ? "Aktiv" : "Inaktiv"}',
        ),
        trailing: !canWrite
            ? null
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Bearbeiten',
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: 'Löschen',
                    onPressed: onDelete,
                    icon: const Icon(
                      Icons.delete_outline,
                      color: Colors.redAccent,
                    ),
                  ),
                  if (showDragHandle && dragIndex != null)
                    ReorderableDragStartListener(
                      index: dragIndex!,
                      child: const Padding(
                        padding: EdgeInsets.all(10),
                        child: Icon(Icons.drag_handle, color: Colors.white54),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.canWrite,
    required this.onExtras,
    required this.onEdit,
    required this.onDelete,
    required this.onActiveChanged,
  });

  final CatalogProduct product;
  final bool canWrite;
  final VoidCallback onExtras;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<bool> onActiveChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (canWrite)
                  PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'extras') {
                        onExtras();
                      } else if (value == 'edit') {
                        onEdit();
                      } else if (value == 'delete') {
                        onDelete();
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'extras',
                        child: Text('Extras verwalten'),
                      ),
                      PopupMenuItem(value: 'edit', child: Text('Bearbeiten')),
                      PopupMenuItem(value: 'delete', child: Text('Löschen')),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${product.basePrice.toStringAsFixed(2)} €',
              style: const TextStyle(
                color: Color(0xFFD4AF37),
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            Text(
              product.categoryName,
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 4),
            Text(
              product.preparationStationName ?? 'Keine Station',
              style: const TextStyle(color: Colors.white54),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (product.trackInventory)
                  const Chip(
                    label: Text('Lager'),
                    visualDensity: VisualDensity.compact,
                  ),
                const Spacer(),
                if (canWrite)
                  Switch(value: product.isActive, onChanged: onActiveChanged)
                else
                  Text(product.isActive ? 'Aktiv' : 'Inaktiv'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductDialog extends StatefulWidget {
  const _ProductDialog({
    required this.title,
    required this.submitLabel,
    required this.categories,
    required this.stations,
    this.product,
  });

  final String title;
  final String submitLabel;
  final List<ProductCategory> categories;
  final List<PreparationStation> stations;
  final CatalogProduct? product;

  @override
  State<_ProductDialog> createState() => _ProductDialogState();
}

class _ProductDialogState extends State<_ProductDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _skuController;
  late final TextEditingController _priceController;
  late final TextEditingController _taxController;

  late String _categoryId;
  String? _stationId;
  late bool _trackInventory;
  late bool _isConfigurable;
  late bool _isActive;

  @override
  void initState() {
    super.initState();

    final product = widget.product;
    final activeCategories = widget.categories
        .where((item) => item.isActive)
        .toList(growable: false);

    _categoryId = product?.categoryId ?? activeCategories.first.id;
    _stationId = product?.preparationStationId;
    _trackInventory = product?.trackInventory ?? false;
    _isConfigurable = product?.isConfigurable ?? false;
    _isActive = product?.isActive ?? true;

    _nameController = TextEditingController(text: product?.name ?? '');
    _descriptionController = TextEditingController(
      text: product?.description ?? '',
    );
    _skuController = TextEditingController(text: product?.sku ?? '');
    _priceController = TextEditingController(
      text: product?.basePrice.toStringAsFixed(2) ?? '',
    );
    _taxController = TextEditingController(
      text: product?.taxRate.toStringAsFixed(0) ?? '19',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _skuController.dispose();
    _priceController.dispose();
    _taxController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    final price = double.tryParse(
      _priceController.text.trim().replaceAll(',', '.'),
    );
    final tax = double.tryParse(
      _taxController.text.trim().replaceAll(',', '.'),
    );

    if (name.length < 2) {
      _showError(
        'Der Artikelname muss mindestens '
        '2 Zeichen lang sein.',
      );
      return;
    }

    if (price == null || price < 0) {
      _showError('Bitte einen gültigen Preis eingeben.');
      return;
    }

    if (tax == null || tax < 0 || tax > 100) {
      _showError('Bitte einen gültigen Steuersatz eingeben.');
      return;
    }

    Navigator.of(context).pop(
      _ProductFormResult(
        categoryId: _categoryId,
        preparationStationId: _stationId,
        name: name,
        description: _descriptionController.text.trim(),
        sku: _skuController.text.trim(),
        basePrice: price,
        taxRate: tax,
        trackInventory: _trackInventory,
        isConfigurable: _isConfigurable,
        isActive: _isActive,
      ),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _nameController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Artikelname',
                  hintText: 'z. B. Traube Minze oder Pepsi Zero',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _categoryId,
                decoration: const InputDecoration(
                  labelText: 'Kategorie',
                  border: OutlineInputBorder(),
                ),
                items: widget.categories
                    .where(
                      (item) =>
                          item.isActive ||
                          item.id == widget.product?.categoryId,
                    )
                    .map(
                      (item) => DropdownMenuItem<String>(
                        value: item.id,
                        child: Text(item.name),
                      ),
                    )
                    .toList(growable: false),
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _categoryId = value;
                    });
                  }
                },
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String?>(
                initialValue: _stationId,
                decoration: const InputDecoration(
                  labelText: 'Vorbereitungsstation',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Keine Station'),
                  ),
                  ...widget.stations.map(
                    (item) => DropdownMenuItem<String?>(
                      value: item.id,
                      child: Text(item.name),
                    ),
                  ),
                ],
                onChanged: (value) {
                  setState(() {
                    _stationId = value;
                  });
                },
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _priceController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Preis',
                        suffixText: '€',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _taxController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Steuersatz',
                        suffixText: '%',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _skuController,
                decoration: const InputDecoration(
                  labelText: 'SKU / Artikelnummer',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _descriptionController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Beschreibung',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Lagerbestand verwenden'),
                subtitle: const Text(
                  'Der Artikel kann später mit '
                  'Lagerartikeln verknüpft werden.',
                ),
                value: _trackInventory,
                onChanged: (value) {
                  setState(() {
                    _trackInventory = value;
                  });
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Konfigurierbarer Artikel'),
                subtitle: const Text(
                  'Geeignet für Shisha-Mischungen, '
                  'Varianten und Extras.',
                ),
                value: _isConfigurable,
                onChanged: (value) {
                  setState(() {
                    _isConfigurable = value;
                  });
                },
              ),
              if (widget.product != null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Artikel aktiv'),
                  value: _isActive,
                  onChanged: (value) {
                    setState(() {
                      _isActive = value;
                    });
                  },
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
          },
          child: const Text('Abbrechen'),
        ),
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.save_outlined),
          label: Text(widget.submitLabel),
        ),
      ],
    );
  }
}

class _ProductFormResult {
  const _ProductFormResult({
    required this.categoryId,
    required this.preparationStationId,
    required this.name,
    required this.description,
    required this.sku,
    required this.basePrice,
    required this.taxRate,
    required this.trackInventory,
    required this.isConfigurable,
    required this.isActive,
  });

  final String categoryId;
  final String? preparationStationId;
  final String name;
  final String description;
  final String sku;
  final double basePrice;
  final double taxRate;
  final bool trackInventory;
  final bool isConfigurable;
  final bool isActive;
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog({
    required this.title,
    required this.submitLabel,
    this.initialName = '',
    this.initialIconName = 'category',
    this.initialIsActive = true,
    this.showActiveSwitch = false,
  });

  final String title;
  final String submitLabel;
  final String initialName;
  final String initialIconName;
  final bool initialIsActive;
  final bool showActiveSwitch;

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  late final TextEditingController _controller;
  late String _iconName;
  late bool _isActive;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
    _iconName = widget.initialIconName;
    _isActive = widget.initialIsActive;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();

    if (name.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Der Kategoriename muss mindestens '
            '2 Zeichen lang sein.',
          ),
        ),
      );
      return;
    }

    Navigator.of(context).pop(
      _CategoryFormResult(name: name, iconName: _iconName, isActive: _isActive),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _controller,
                autofocus: true,
                onSubmitted: (_) => _submit(),
                decoration: const InputDecoration(
                  labelText: 'Kategoriename',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 18),
              const Text('Icon', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: _categoryIcons.entries
                    .map(
                      (entry) => ChoiceChip(
                        selected: _iconName == entry.key,
                        avatar: Icon(entry.value, size: 18),
                        label: Text(_iconLabel(entry.key)),
                        onSelected: (_) {
                          setState(() {
                            _iconName = entry.key;
                          });
                        },
                      ),
                    )
                    .toList(growable: false),
              ),
              if (widget.showActiveSwitch) ...[
                const SizedBox(height: 18),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Kategorie aktiv'),
                  value: _isActive,
                  onChanged: (value) {
                    setState(() {
                      _isActive = value;
                    });
                  },
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
          },
          child: const Text('Abbrechen'),
        ),
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.save_outlined),
          label: Text(widget.submitLabel),
        ),
      ],
    );
  }
}

class _CategoryFormResult {
  const _CategoryFormResult({
    required this.name,
    required this.iconName,
    required this.isActive,
  });

  final String name;
  final String iconName;
  final bool isActive;
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 72, color: const Color(0xFFD4AF37)),
            const SizedBox(height: 18),
            Text(title, style: const TextStyle(fontSize: 20)),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white60),
            ),
          ],
        ),
      ),
    );
  }
}

const Map<String, IconData> _categoryIcons = {
  'category': Icons.category_outlined,
  'shisha': Icons.air,
  'drink': Icons.local_drink_outlined,
  'cocktail': Icons.local_bar_outlined,
  'food': Icons.restaurant_outlined,
  'snack': Icons.fastfood_outlined,
  'dessert': Icons.cake_outlined,
  'coffee': Icons.coffee_outlined,
  'pizza': Icons.local_pizza_outlined,
  'burger': Icons.lunch_dining_outlined,
};

IconData _iconForName(String? name) {
  return _categoryIcons[name] ?? Icons.category_outlined;
}

String _iconLabel(String name) {
  return switch (name) {
    'shisha' => 'Shisha',
    'drink' => 'Getränk',
    'cocktail' => 'Cocktail',
    'food' => 'Speisen',
    'snack' => 'Snack',
    'dessert' => 'Dessert',
    'coffee' => 'Kaffee',
    'pizza' => 'Pizza',
    'burger' => 'Burger',
    _ => 'Allgemein',
  };
}
