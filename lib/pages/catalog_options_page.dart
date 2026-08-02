import 'package:flutter/material.dart';

import '../models/catalog_option_group.dart';
import '../models/catalog_product.dart';
import '../models/catalog_store.dart';
import '../models/product_category.dart';
import '../services/product_catalog_service.dart';

class CatalogOptionsPage extends StatefulWidget {
  const CatalogOptionsPage({
    required this.store,
    required this.categories,
    required this.products,
    required this.canWrite,
    super.key,
  });

  final CatalogStore store;
  final List<ProductCategory> categories;
  final List<CatalogProduct> products;
  final bool canWrite;

  @override
  State<CatalogOptionsPage> createState() => _CatalogOptionsPageState();
}

class _CatalogOptionsPageState extends State<CatalogOptionsPage> {
  final ProductCatalogService _service = ProductCatalogService();

  List<CatalogOptionGroup> _groups = [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadGroups();
  }

  Future<void> _loadGroups() async {
    try {
      final groups = await _service.loadOptionGroups(widget.store.id);

      if (!mounted) return;

      setState(() {
        _groups = groups;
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

  Future<void> _createGroup() async {
    if (!widget.canWrite || _saving) return;

    final result = await showDialog<_GroupFormResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _GroupDialog(
        categories: widget.categories,
        products: widget.products,
      ),
    );

    if (result == null || !mounted) return;

    setState(() {
      _saving = true;
    });

    try {
      await _service.createOptionGroup(
        storeId: widget.store.id,
        name: result.name,
        selectionType: result.selectionType,
        scope: result.scope,
        categoryId: result.categoryId,
        productId: result.productId,
      );

      await _loadGroups();
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        'Optionsgruppe konnte nicht angelegt '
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

  Future<void> _addOption(CatalogOptionGroup group) async {
    if (!widget.canWrite || _saving) return;

    final result = await showDialog<_OptionFormResult>(
      context: context,
      builder: (_) => const _OptionDialog(),
    );

    if (result == null || !mounted) return;

    setState(() {
      _saving = true;
    });

    try {
      await _service.createCatalogOption(
        groupId: group.id,
        name: result.name,
        priceDelta: result.priceDelta,
      );

      await _loadGroups();
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        'Option konnte nicht angelegt werden: '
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

  Future<void> _deleteGroup(CatalogOptionGroup group) async {
    if (!widget.canWrite || _saving) return;

    final confirmed = await _confirm(
      'Optionsgruppe löschen?',
      '${group.name} und alle enthaltenen '
          'Optionen werden gelöscht.',
    );

    if (!confirmed) return;

    setState(() {
      _saving = true;
    });

    try {
      await _service.deleteOptionGroup(group.id);
      await _loadGroups();
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        'Optionsgruppe konnte nicht gelöscht '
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

  Future<void> _deleteOption(String optionId) async {
    if (!widget.canWrite || _saving) return;

    final confirmed = await _confirm(
      'Option löschen?',
      'Die Option wird dauerhaft gelöscht.',
    );

    if (!confirmed) return;

    setState(() {
      _saving = true;
    });

    try {
      await _service.deleteCatalogOption(optionId);
      await _loadGroups();
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        'Option konnte nicht gelöscht werden: '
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

  Future<bool> _confirm(String title, String text) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) {
            return AlertDialog(
              title: Text(title),
              content: Text(text),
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
                  ),
                  onPressed: () {
                    Navigator.of(dialogContext).pop(true);
                  },
                  child: const Text('Löschen'),
                ),
              ],
            );
          },
        ) ==
        true;
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade800 : null,
      ),
    );
  }

  String _scopeText(CatalogOptionGroup group) {
    if (group.scope == 'category') {
      final category = widget.categories
          .where((item) => item.id == group.categoryId)
          .firstOrNull;
      return 'Kategorie: '
          '${category?.name ?? "Unbekannt"}';
    }

    if (group.scope == 'product') {
      final product = widget.products
          .where((item) => item.id == group.productId)
          .firstOrNull;
      return 'Produkt: '
          '${product?.name ?? "Unbekannt"}';
    }

    return 'Alle Produkte';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Optionen'),
            Text(
              widget.store.name,
              style: const TextStyle(fontSize: 12, color: Colors.white60),
            ),
          ],
        ),
      ),
      floatingActionButton: widget.canWrite
          ? FloatingActionButton.extended(
              onPressed: _saving ? null : _createGroup,
              backgroundColor: const Color(0xFFD4AF37),
              foregroundColor: Colors.black,
              icon: const Icon(Icons.add),
              label: const Text('Optionsgruppe'),
            )
          : null,
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Optionen konnten nicht geladen '
            'werden:\n$_error',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    if (_groups.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.tune, size: 72, color: Color(0xFFD4AF37)),
              SizedBox(height: 18),
              Text(
                'Noch keine Optionsgruppen.',
                style: TextStyle(fontSize: 20),
              ),
              SizedBox(height: 8),
              Text(
                'Beispiel: Shisha-Extras mit '
                'Ice Bazooka für die Kategorie '
                'Shishas.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      itemCount: _groups.length,
      itemBuilder: (context, index) {
        final group = _groups[index];

        return Card(
          margin: const EdgeInsets.only(bottom: 14),
          child: ExpansionTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0x22D4AF37),
              foregroundColor: Color(0xFFD4AF37),
              child: Icon(Icons.tune),
            ),
            title: Text(group.name),
            subtitle: Text(
              '${_scopeText(group)} · '
              '${group.selectionType == "single" ? "Einzelauswahl" : "Mehrfachauswahl"}',
            ),
            trailing: widget.canWrite
                ? PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'add') {
                        _addOption(group);
                      } else if (value == 'delete') {
                        _deleteGroup(group);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'add',
                        child: Text('Option hinzufügen'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Gruppe löschen'),
                      ),
                    ],
                  )
                : null,
            children: [
              if (group.options.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Noch keine Optionen in '
                    'dieser Gruppe.',
                  ),
                )
              else
                ...group.options.map(
                  (option) => ListTile(
                    leading: const Icon(Icons.add_circle_outline),
                    title: Text(option.name),
                    subtitle: Text(
                      '${option.priceDelta >= 0 ? "+" : ""}'
                      '${option.priceDelta.toStringAsFixed(2)} €',
                    ),
                    trailing: widget.canWrite
                        ? IconButton(
                            tooltip: 'Löschen',
                            onPressed: () {
                              _deleteOption(option.id);
                            },
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.redAccent,
                            ),
                          )
                        : null,
                  ),
                ),
              if (widget.canWrite)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: OutlinedButton.icon(
                    onPressed: () => _addOption(group),
                    icon: const Icon(Icons.add),
                    label: const Text('Option hinzufügen'),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _GroupDialog extends StatefulWidget {
  const _GroupDialog({required this.categories, required this.products});

  final List<ProductCategory> categories;
  final List<CatalogProduct> products;

  @override
  State<_GroupDialog> createState() => _GroupDialogState();
}

class _GroupDialogState extends State<_GroupDialog> {
  final TextEditingController _nameController = TextEditingController();

  String _selectionType = 'multiple';
  String _scope = 'category';
  String? _categoryId;
  String? _productId;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.categories.isEmpty ? null : widget.categories.first.id;
    _productId = widget.products.isEmpty ? null : widget.products.first.id;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();

    if (name.length < 2) {
      return;
    }

    if (_scope == 'category' && _categoryId == null) {
      return;
    }

    if (_scope == 'product' && _productId == null) {
      return;
    }

    Navigator.of(context).pop(
      _GroupFormResult(
        name: name,
        selectionType: _selectionType,
        scope: _scope,
        categoryId: _scope == 'category' ? _categoryId : null,
        productId: _scope == 'product' ? _productId : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Optionsgruppe anlegen'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _nameController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  hintText: 'z. B. Shisha-Extras',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _selectionType,
                decoration: const InputDecoration(
                  labelText: 'Auswahltyp',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'multiple',
                    child: Text('Mehrfachauswahl'),
                  ),
                  DropdownMenuItem(
                    value: 'single',
                    child: Text('Einzelauswahl'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _selectionType = value;
                    });
                  }
                },
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _scope,
                decoration: const InputDecoration(
                  labelText: 'Gültig für',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'global',
                    child: Text('Alle Produkte'),
                  ),
                  DropdownMenuItem(
                    value: 'category',
                    child: Text('Eine Kategorie'),
                  ),
                  DropdownMenuItem(
                    value: 'product',
                    child: Text('Ein Produkt'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _scope = value;
                    });
                  }
                },
              ),
              if (_scope == 'category') ...[
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: _categoryId,
                  decoration: const InputDecoration(
                    labelText: 'Kategorie',
                    border: OutlineInputBorder(),
                  ),
                  items: widget.categories
                      .map(
                        (category) => DropdownMenuItem(
                          value: category.id,
                          child: Text(category.name),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (value) {
                    setState(() {
                      _categoryId = value;
                    });
                  },
                ),
              ],
              if (_scope == 'product') ...[
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: _productId,
                  decoration: const InputDecoration(
                    labelText: 'Produkt',
                    border: OutlineInputBorder(),
                  ),
                  items: widget.products
                      .map(
                        (product) => DropdownMenuItem(
                          value: product.id,
                          child: Text(product.name),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (value) {
                    setState(() {
                      _productId = value;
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
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Abbrechen'),
        ),
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.save),
          label: const Text('Anlegen'),
        ),
      ],
    );
  }
}

class _OptionDialog extends StatefulWidget {
  const _OptionDialog();

  @override
  State<_OptionDialog> createState() => _OptionDialogState();
}

class _OptionDialogState extends State<_OptionDialog> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _priceController = TextEditingController(
    text: '0,00',
  );

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    final price = double.tryParse(
      _priceController.text.replaceAll(',', '.').trim(),
    );

    if (name.isEmpty || price == null) return;

    Navigator.of(context).pop(_OptionFormResult(name: name, priceDelta: price));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Option hinzufügen'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'z. B. Ice Bazooka',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _priceController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Preisaufschlag',
                suffixText: '€',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Abbrechen'),
        ),
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.add),
          label: const Text('Hinzufügen'),
        ),
      ],
    );
  }
}

class _GroupFormResult {
  const _GroupFormResult({
    required this.name,
    required this.selectionType,
    required this.scope,
    required this.categoryId,
    required this.productId,
  });

  final String name;
  final String selectionType;
  final String scope;
  final String? categoryId;
  final String? productId;
}

class _OptionFormResult {
  const _OptionFormResult({required this.name, required this.priceDelta});

  final String name;
  final double priceDelta;
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull {
    final iterator = this.iterator;
    return iterator.moveNext() ? iterator.current : null;
  }
}
