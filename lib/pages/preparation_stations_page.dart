import 'package:flutter/material.dart';

import '../models/catalog_store.dart';
import '../models/preparation_station.dart';
import '../services/product_catalog_service.dart';

class PreparationStationsPage extends StatefulWidget {
  const PreparationStationsPage({
    required this.store,
    required this.canWrite,
    super.key,
  });

  final CatalogStore store;
  final bool canWrite;

  @override
  State<PreparationStationsPage> createState() =>
      _PreparationStationsPageState();
}

class _PreparationStationsPageState extends State<PreparationStationsPage> {
  final ProductCatalogService _service = ProductCatalogService();

  List<PreparationStation> _stations = [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadStations();
  }

  Future<void> _loadStations() async {
    try {
      final stations = await _service.loadAllPreparationStations(
        widget.store.id,
      );

      if (!mounted) return;

      setState(() {
        _stations = stations;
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

  Future<void> _createStation() async {
    if (!widget.canWrite || _saving) return;

    final result = await showDialog<_StationFormResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return const _StationDialog(
          title: 'Station anlegen',
          submitLabel: 'Anlegen',
        );
      },
    );

    if (result == null || !mounted) return;

    setState(() {
      _saving = true;
    });

    try {
      final station = await _service.createPreparationStation(
        storeId: widget.store.id,
        name: result.name,
        iconName: result.iconName,
        colorHex: result.colorHex,
      );

      if (!mounted) return;

      setState(() {
        _stations = [..._stations, station];
      });

      _showMessage('${station.name} wurde angelegt.');
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        'Station konnte nicht angelegt werden: '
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

  Future<void> _editStation(PreparationStation station) async {
    if (!widget.canWrite || _saving) return;

    final result = await showDialog<_StationFormResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return _StationDialog(
          title: 'Station bearbeiten',
          submitLabel: 'Speichern',
          station: station,
        );
      },
    );

    if (result == null || !mounted) return;

    setState(() {
      _saving = true;
    });

    try {
      final updated = await _service.updatePreparationStation(
        stationId: station.id,
        name: result.name,
        iconName: result.iconName,
        colorHex: result.colorHex,
        isActive: result.isActive,
      );

      if (!mounted) return;

      setState(() {
        _stations = _stations
            .map((item) => item.id == updated.id ? updated : item)
            .toList(growable: false);
      });
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        'Station konnte nicht gespeichert werden: '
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

  Future<void> _deleteStation(PreparationStation station) async {
    if (!widget.canWrite || _saving) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Station löschen?'),
          content: Text(
            '${station.name} wird dauerhaft gelöscht.\n\n'
            'Die Station kann nur gelöscht werden, '
            'wenn ihr keine Produkte und keine offenen '
            'Bestellpositionen zugeordnet sind.',
          ),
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
      await _service.deletePreparationStation(station.id);

      if (!mounted) return;

      setState(() {
        _stations = _stations
            .where((item) => item.id != station.id)
            .toList(growable: false);
      });
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        'Station konnte nicht gelöscht werden: '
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

    final reordered = List<PreparationStation>.from(_stations);
    final moved = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, moved);

    setState(() {
      _stations = reordered;
      _saving = true;
    });

    try {
      await _service.reorderPreparationStations(reordered);
    } catch (error) {
      if (!mounted) return;

      await _loadStations();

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
            const Text('Stationen'),
            Text(
              widget.store.name,
              style: const TextStyle(fontSize: 12, color: Colors.white60),
            ),
          ],
        ),
      ),
      floatingActionButton: widget.canWrite
          ? FloatingActionButton.extended(
              onPressed: _saving ? null : _createStation,
              backgroundColor: const Color(0xFFD4AF37),
              foregroundColor: Colors.black,
              icon: const Icon(Icons.add),
              label: const Text('Station'),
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
                'Stationen konnten nicht geladen '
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
                  _loadStations();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Erneut versuchen'),
              ),
            ],
          ),
        ),
      );
    }

    if (_stations.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.room_service_outlined,
                size: 72,
                color: Color(0xFFD4AF37),
              ),
              SizedBox(height: 18),
              Text(
                'Noch keine Stationen angelegt.',
                style: TextStyle(fontSize: 20),
              ),
              SizedBox(height: 8),
              Text(
                'Beispiele: Bar, Shishaküche, '
                'Küche oder Theke.',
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
      itemCount: _stations.length,
      onReorderItem: _reorder,
      itemBuilder: (context, index) {
        final station = _stations[index];
        final stationColor = _colorFromHex(station.colorHex);

        return Card(
          key: ValueKey(station.id),
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: stationColor.withValues(alpha: 0.16),
              foregroundColor: stationColor,
              child: Icon(_iconForStation(station.iconName)),
            ),
            title: Text(station.name),
            subtitle: Text(station.isActive ? 'Aktiv' : 'Inaktiv'),
            trailing: !widget.canWrite
                ? null
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Bearbeiten',
                        onPressed: () => _editStation(station),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                      IconButton(
                        tooltip: 'Löschen',
                        onPressed: () => _deleteStation(station),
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
                  ),
          ),
        );
      },
    );
  }
}

class _StationDialog extends StatefulWidget {
  const _StationDialog({
    required this.title,
    required this.submitLabel,
    this.station,
  });

  final String title;
  final String submitLabel;
  final PreparationStation? station;

  @override
  State<_StationDialog> createState() => _StationDialogState();
}

class _StationDialogState extends State<_StationDialog> {
  static const _icons = <String, String>{
    'counter': 'Theke',
    'bar': 'Bar',
    'shisha': 'Shishaküche',
    'kitchen': 'Küche',
    'dessert': 'Dessert',
    'coffee': 'Kaffee',
    'service': 'Service',
  };

  static const _colors = <String>[
    '#D4AF37',
    '#2E7D32',
    '#1565C0',
    '#6A1B9A',
    '#EF6C00',
    '#C62828',
    '#00838F',
  ];

  late final TextEditingController _nameController;
  late String _iconName;
  late String _colorHex;
  late bool _isActive;

  @override
  void initState() {
    super.initState();

    final station = widget.station;

    _nameController = TextEditingController(text: station?.name ?? '');
    _iconName = station?.iconName ?? 'counter';
    _colorHex = station?.colorHex ?? '#D4AF37';
    _isActive = station?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();

    if (name.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Der Name muss mindestens zwei '
            'Zeichen lang sein.',
          ),
        ),
      );
      return;
    }

    Navigator.of(context).pop(
      _StationFormResult(
        name: name,
        iconName: _iconName,
        colorHex: _colorHex,
        isActive: _isActive,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _nameController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  hintText: 'z. B. Bar oder Shishaküche',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _iconName,
                decoration: const InputDecoration(
                  labelText: 'Icon',
                  border: OutlineInputBorder(),
                ),
                items: _icons.entries
                    .map(
                      (entry) => DropdownMenuItem(
                        value: entry.key,
                        child: Row(
                          children: [
                            Icon(_iconForStation(entry.key)),
                            const SizedBox(width: 10),
                            Text(entry.value),
                          ],
                        ),
                      ),
                    )
                    .toList(growable: false),
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _iconName = value;
                    });
                  }
                },
              ),
              const SizedBox(height: 14),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Farbe',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: _colors
                    .map((colorHex) {
                      final selected = colorHex == _colorHex;
                      final color = _colorFromHex(colorHex);

                      return InkWell(
                        onTap: () {
                          setState(() {
                            _colorHex = colorHex;
                          });
                        },
                        borderRadius: BorderRadius.circular(30),
                        child: Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: color,
                            border: Border.all(
                              width: selected ? 4 : 1,
                              color: selected ? Colors.white : Colors.white24,
                            ),
                          ),
                          child: selected
                              ? const Icon(Icons.check, color: Colors.white)
                              : null,
                        ),
                      );
                    })
                    .toList(growable: false),
              ),
              if (widget.station != null) ...[
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Station aktiv'),
                  subtitle: const Text(
                    'Inaktive Stationen können '
                    'keinen neuen Produkten '
                    'zugewiesen werden.',
                  ),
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

class _StationFormResult {
  const _StationFormResult({
    required this.name,
    required this.iconName,
    required this.colorHex,
    required this.isActive,
  });

  final String name;
  final String iconName;
  final String colorHex;
  final bool isActive;
}

IconData _iconForStation(String name) {
  return switch (name) {
    'bar' => Icons.local_bar_outlined,
    'shisha' => Icons.air,
    'kitchen' => Icons.restaurant_outlined,
    'dessert' => Icons.cake_outlined,
    'coffee' => Icons.coffee_outlined,
    'service' => Icons.room_service_outlined,
    _ => Icons.storefront_outlined,
  };
}

Color _colorFromHex(String value) {
  final normalized = value.replaceAll('#', '').padLeft(8, 'F');

  return Color(int.parse(normalized, radix: 16));
}
