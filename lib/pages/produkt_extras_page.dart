import 'package:flutter/material.dart';

import '../models/catalog_product.dart';
import '../models/product_extra.dart';
import '../services/product_catalog_service.dart';

class ProductExtrasPage extends StatefulWidget {
  const ProductExtrasPage({
    required this.product,
    required this.canWrite,
    super.key,
  });

  final CatalogProduct product;
  final bool canWrite;

  @override
  State<ProductExtrasPage> createState() => _ProductExtrasPageState();
}

class _ProductExtrasPageState extends State<ProductExtrasPage> {
  final ProductCatalogService _service = ProductCatalogService();

  List<ProductExtra> _extras = [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadExtras();
  }

  Future<void> _loadExtras() async {
    try {
      final extras = await _service.loadProductExtras(widget.product.id);

      if (!mounted) return;

      setState(() {
        _extras = extras;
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

  Future<void> _createExtra() async {
    if (!widget.canWrite || _saving) return;

    final result = await showDialog<_ExtraFormResult>(
      context: context,
      builder: (_) {
        return const _ExtraDialog(
          title: 'Extra hinzufügen',
          submitLabel: 'Hinzufügen',
        );
      },
    );

    if (result == null || !mounted) return;

    setState(() {
      _saving = true;
    });

    try {
      final extra = await _service.createProductExtra(
        productId: widget.product.id,
        name: result.name,
        priceDelta: result.priceDelta,
      );

      if (!mounted) return;

      setState(() {
        _extras = [..._extras, extra];
      });
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        'Extra konnte nicht angelegt werden: '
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

  Future<void> _editExtra(ProductExtra extra) async {
    if (!widget.canWrite || _saving) return;

    final result = await showDialog<_ExtraFormResult>(
      context: context,
      builder: (_) {
        return _ExtraDialog(
          title: 'Extra bearbeiten',
          submitLabel: 'Speichern',
          initialName: extra.name,
          initialPriceDelta: extra.priceDelta,
          initialIsActive: extra.isActive,
          showActiveSwitch: true,
        );
      },
    );

    if (result == null || !mounted) return;

    setState(() {
      _saving = true;
    });

    try {
      await _service.updateProductExtra(
        extraId: extra.id,
        name: result.name,
        priceDelta: result.priceDelta,
        isActive: result.isActive,
      );

      if (!mounted) return;

      setState(() {
        _extras = _extras
            .map(
              (item) => item.id == extra.id
                  ? item.copyWith(
                      name: result.name,
                      priceDelta: result.priceDelta,
                      isActive: result.isActive,
                    )
                  : item,
            )
            .toList(growable: false);
      });
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        'Extra konnte nicht gespeichert werden: '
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

  Future<void> _deleteExtra(ProductExtra extra) async {
    if (!widget.canWrite || _saving) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Extra löschen?'),
          content: Text('${extra.name} wird dauerhaft gelöscht.'),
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

    if (confirmed != true || !mounted) return;

    setState(() {
      _saving = true;
    });

    try {
      await _service.deleteProductExtra(extra.id);

      if (!mounted) return;

      setState(() {
        _extras = _extras
            .where((item) => item.id != extra.id)
            .toList(growable: false);
      });
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        'Extra konnte nicht gelöscht werden: '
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

  Future<void> _reorder(int oldIndex, int newIndex) async {
    if (!widget.canWrite || _saving) return;

    final reordered = List<ProductExtra>.from(_extras);
    final moved = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, moved);

    setState(() {
      _extras = reordered;
      _saving = true;
    });

    try {
      await _service.reorderProductExtras(reordered);
    } catch (error) {
      if (!mounted) return;
      await _loadExtras();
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

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade800 : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Extras'),
            Text(
              widget.product.name,
              style: const TextStyle(fontSize: 12, color: Colors.white60),
            ),
          ],
        ),
      ),
      floatingActionButton: widget.canWrite
          ? FloatingActionButton.extended(
              onPressed: _saving ? null : _createExtra,
              backgroundColor: const Color(0xFFD4AF37),
              foregroundColor: Colors.black,
              icon: const Icon(Icons.add),
              label: const Text('Extra'),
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Extras konnten nicht geladen '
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
                  _loadExtras();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Erneut versuchen'),
              ),
            ],
          ),
        ),
      );
    }

    if (_extras.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.add_circle_outline,
                size: 72,
                color: Color(0xFFD4AF37),
              ),
              SizedBox(height: 18),
              Text(
                'Noch keine Extras hinterlegt.',
                style: TextStyle(fontSize: 20),
              ),
              SizedBox(height: 8),
              Text(
                'Beispiel: Ice Bazooka +2,00 €',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60),
              ),
            ],
          ),
        ),
      );
    }

    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      itemCount: _extras.length,
      onReorderItem: _reorder,
      itemBuilder: (context, index) {
        final extra = _extras[index];

        return Card(
          key: ValueKey(extra.id),
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: const Color(0xFFD4AF37).withValues(alpha: 0.12),
              foregroundColor: const Color(0xFFD4AF37),
              child: const Icon(Icons.add),
            ),
            title: Text(extra.name),
            subtitle: Text(
              '${extra.priceDelta >= 0 ? "+" : ""}'
              '${extra.priceDelta.toStringAsFixed(2)} €'
              ' · '
              '${extra.isActive ? "Aktiv" : "Inaktiv"}',
            ),
            trailing: widget.canWrite
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Bearbeiten',
                        onPressed: () => _editExtra(extra),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                      IconButton(
                        tooltip: 'Löschen',
                        onPressed: () => _deleteExtra(extra),
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.redAccent,
                        ),
                      ),
                      ReorderableDragStartListener(
                        index: index,
                        child: const Padding(
                          padding: EdgeInsets.all(10),
                          child: Icon(Icons.drag_handle, color: Colors.white54),
                        ),
                      ),
                    ],
                  )
                : null,
          ),
        );
      },
    );
  }
}

class _ExtraDialog extends StatefulWidget {
  const _ExtraDialog({
    required this.title,
    required this.submitLabel,
    this.initialName = '',
    this.initialPriceDelta = 0,
    this.initialIsActive = true,
    this.showActiveSwitch = false,
  });

  final String title;
  final String submitLabel;
  final String initialName;
  final double initialPriceDelta;
  final bool initialIsActive;
  final bool showActiveSwitch;

  @override
  State<_ExtraDialog> createState() => _ExtraDialogState();
}

class _ExtraDialogState extends State<_ExtraDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _priceController;
  late bool _isActive;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _priceController = TextEditingController(
      text: widget.initialPriceDelta.toStringAsFixed(2),
    );
    _isActive = widget.initialIsActive;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    final price = double.tryParse(
      _priceController.text.trim().replaceAll(',', '.'),
    );

    if (name.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Der Name muss mindestens '
            '2 Zeichen lang sein.',
          ),
        ),
      );
      return;
    }

    if (price == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bitte einen gültigen Preis eingeben.')),
      );
      return;
    }

    Navigator.of(
      context,
    ).pop(_ExtraFormResult(name: name, priceDelta: price, isActive: _isActive));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 460,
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
            if (widget.showActiveSwitch) ...[
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Extra aktiv'),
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

class _ExtraFormResult {
  const _ExtraFormResult({
    required this.name,
    required this.priceDelta,
    required this.isActive,
  });

  final String name;
  final double priceDelta;
  final bool isActive;
}
