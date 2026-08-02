import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/dining_table.dart';
import '../modules/service/pages/service_order_page.dart';
import '../models/store_area.dart';
import '../services/table_service.dart';
import '../widgets/tables/area_selector.dart';
import '../widgets/tables/table_canvas.dart';
import '../widgets/tables/table_editor_toolbar.dart';
import '../widgets/tables/table_info_panel.dart';
import '../widgets/tables/table_properties_dialog.dart';

class TablesPage extends StatefulWidget {
  const TablesPage({required this.canWrite, super.key});

  final bool canWrite;

  @override
  State<TablesPage> createState() => _TablesPageState();
}

class _TablesPageState extends State<TablesPage> {
  static const double _gridSize = 40;

  final TableService _tableService = TableService();
  final GlobalKey<TableCanvasState> _tableCanvasKey =
      GlobalKey<TableCanvasState>();

  List<StoreOption> _stores = [];
  StoreOption? _selectedStore;
  TablePlanData? _plan;
  StoreArea? _selectedArea;
  List<DiningTable> _tables = [];
  DiningTable? _selectedTable;
  RealtimeChannel? _tableChannel;

  final Map<String, Offset> _draftPositions = {};

  bool _loading = true;
  bool _loadingTables = false;
  bool _saving = false;
  bool _editMode = false;
  bool _snapToGrid = true;
  int _fitRequest = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPlan();
  }

  @override
  void dispose() {
    _tableService.removeChannel(_tableChannel);
    super.dispose();
  }

  Future<void> _loadPlan() async {
    try {
      final stores = await _tableService.loadAvailableStores();

      if (stores.isEmpty) {
        throw StateError('Es ist kein verfügbarer Store vorhanden.');
      }

      final selectedStore =
          _selectedStore != null &&
              stores.any((store) => store.id == _selectedStore!.id)
          ? stores.firstWhere((store) => store.id == _selectedStore!.id)
          : stores.first;

      final plan = await _tableService.loadPlanData(storeId: selectedStore.id);

      if (!mounted) return;

      setState(() {
        _stores = stores;
        _selectedStore = selectedStore;
        _plan = plan;
        _selectedArea = plan.areas.isEmpty ? null : plan.areas.first;
        _tables = [];
        _selectedTable = null;
        _draftPositions.clear();
        _editMode = false;
        _loading = false;
        _error = null;
      });

      final area = _selectedArea;

      if (area != null) {
        await _selectArea(area);
      }
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _selectStore(StoreOption store) async {
    if (_selectedStore?.id == store.id) {
      return;
    }

    await _tableService.removeChannel(_tableChannel);

    if (!mounted) return;

    setState(() {
      _selectedStore = store;
      _plan = null;
      _selectedArea = null;
      _tables = [];
      _selectedTable = null;
      _draftPositions.clear();
      _editMode = false;
      _loading = true;
      _error = null;
    });

    await _loadPlan();
  }

  Future<void> _renameSelectedArea() async {
    final plan = _plan;
    final area = _selectedArea;

    if (plan == null || area == null) {
      _showMessage('Es ist kein Bereich ausgewählt.', isError: true);
      return;
    }

    if (!widget.canWrite) {
      _showMessage(
        'Du hast keine Berechtigung, '
        'Bereiche zu bearbeiten.',
        isError: true,
      );
      return;
    }

    if (_saving) {
      _showMessage(
        'Bitte warte, bis der aktuelle '
        'Vorgang abgeschlossen ist.',
      );
      return;
    }

    final controller = TextEditingController(text: area.name);

    final newName = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Bereich umbenennen'),
          content: SizedBox(
            width: 420,
            child: TextField(
              controller: controller,
              autofocus: true,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Bereichsname',
                hintText: 'z. B. Innenbereich',
                prefixIcon: Icon(Icons.edit_outlined),
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) {
                final value = controller.text.trim();

                if (value.length >= 2) {
                  Navigator.of(dialogContext).pop(value);
                }
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
              child: const Text('Abbrechen'),
            ),
            FilledButton.icon(
              onPressed: () {
                final value = controller.text.trim();

                if (value.length < 2) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Der Name muss mindestens '
                        '2 Zeichen lang sein.',
                      ),
                    ),
                  );
                  return;
                }

                Navigator.of(dialogContext).pop(value);
              },
              icon: const Icon(Icons.save_outlined),
              label: const Text('Speichern'),
            ),
          ],
        );
      },
    );

    controller.dispose();

    if (newName == null || !mounted) {
      return;
    }

    if (newName.trim() == area.name.trim()) {
      return;
    }

    setState(() {
      _saving = true;
    });

    try {
      await _tableService.renameArea(areaId: area.id, name: newName);

      final updatedPlan = await _tableService.loadPlanData(
        storeId: plan.storeId,
      );

      if (!mounted) return;

      StoreArea? updatedArea;

      for (final item in updatedPlan.areas) {
        if (item.id == area.id) {
          updatedArea = item;
          break;
        }
      }

      setState(() {
        _plan = updatedPlan;
        _selectedArea =
            updatedArea ??
            (updatedPlan.areas.isEmpty ? null : updatedPlan.areas.first);
      });

      _showMessage(
        'Bereich wurde in "$newName" '
        'umbenannt.',
      );
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        'Bereich konnte nicht umbenannt '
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

  Future<void> _selectArea(StoreArea area) async {
    await _tableService.removeChannel(_tableChannel);

    if (!mounted) return;

    setState(() {
      _selectedArea = area;
      _selectedTable = null;
      _draftPositions.clear();
      _loadingTables = true;
    });

    try {
      final tables = await _tableService.loadTables(area.id);

      if (!mounted) return;

      setState(() {
        _tables = tables;
        _loadingTables = false;
        _fitRequest++;
      });

      _tableChannel = _tableService.subscribeToTables(
        areaId: area.id,
        onChanged: _reloadSelectedArea,
      );
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loadingTables = false;
      });

      _showMessage(
        'Tische konnten nicht geladen werden: '
        '$error',
        isError: true,
      );
    }
  }

  Future<void> _reloadSelectedArea() async {
    final area = _selectedArea;
    if (area == null) return;

    try {
      final tables = await _tableService.loadTables(area.id);

      if (!mounted) return;

      final selectedId = _selectedTable?.id;

      setState(() {
        _tables = tables;
        _selectedTable = selectedId == null
            ? null
            : tables.where((table) => table.id == selectedId).firstOrNull;
      });
    } catch (error) {
      if (!mounted) return;

      _showMessage('Aktualisierung fehlgeschlagen: $error', isError: true);
    }
  }

  void _selectTable(DiningTable table) {
    final compact = MediaQuery.sizeOf(context).width < 900;

    setState(() {
      _selectedTable = table;
    });

    if (compact && !_editMode) {
      _showTableBottomSheet(table);
    }
  }

  Future<void> _showTableBottomSheet(DiningTable table) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) {
        return SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.65,
          child: TableInfoPanel(
            table: table,
            editMode: _editMode,
            canWrite: widget.canWrite,
            onEdit: () {
              Navigator.of(context).pop();
              _editSelectedTable();
            },
            onDelete: () {
              Navigator.of(context).pop();
              _deleteSelectedTable();
            },
            onOpenTable: () {
              Navigator.of(context).pop();
              _openTableForOrder(table);
            },
          ),
        );
      },
    );
  }

  Future<void> _openTableForOrder(DiningTable table) async {
    final plan = _plan;

    if (plan == null) {
      _showMessage('Der Store konnte nicht geladen werden.', isError: true);
      return;
    }

    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) {
          return ServiceOrderPage(table: table, storeName: plan.storeName);
        },
      ),
    );

    if (changed == true && mounted) {
      await _reloadSelectedArea();
    }
  }

  void _toggleEditMode() {
    if (!widget.canWrite) return;

    setState(() {
      _editMode = !_editMode;
      _draftPositions.clear();

      if (!_editMode) {
        _selectedTable = null;
      }
    });

    _showMessage(
      _editMode ? 'Bearbeitungsmodus aktiviert.' : 'Bearbeitungsmodus beendet.',
    );
  }

  void _updateDraftPosition(DiningTable table, Offset delta) {
    final current =
        _draftPositions[table.id] ?? Offset(table.positionX, table.positionY);

    final next = Offset(
      math.max(
        0,
        math.min(
          TableCanvas.canvasSize.width - table.width,
          current.dx + delta.dx,
        ),
      ),
      math.max(
        0,
        math.min(
          TableCanvas.canvasSize.height - table.height,
          current.dy + delta.dy,
        ),
      ),
    );

    setState(() {
      _draftPositions[table.id] = next;
      _selectedTable = table;
    });
  }

  Future<void> _saveDraftPosition(DiningTable table) async {
    final draft = _draftPositions[table.id];
    if (draft == null || _saving) return;

    final target = _snapToGrid
        ? Offset(_snap(draft.dx), _snap(draft.dy))
        : draft;

    setState(() {
      _saving = true;
      _draftPositions[table.id] = target;
    });

    try {
      await _tableService.updatePosition(
        tableId: table.id,
        positionX: target.dx,
        positionY: target.dy,
      );

      if (!mounted) return;

      setState(() {
        _tables = _tables
            .map(
              (item) => item.id == table.id
                  ? item.copyWith(positionX: target.dx, positionY: target.dy)
                  : item,
            )
            .toList(growable: false);

        _selectedTable = _selectedTable?.id == table.id
            ? table.copyWith(positionX: target.dx, positionY: target.dy)
            : _selectedTable;

        _draftPositions.remove(table.id);
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _draftPositions.remove(table.id);
      });

      _showMessage(
        'Position konnte nicht gespeichert '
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

  double _snap(double value) {
    return (value / _gridSize).round() * _gridSize;
  }

  Future<void> _createTable() async {
    final plan = _plan;

    if (plan == null) {
      _showMessage(
        'Der ausgewählte Store konnte nicht geladen werden.',
        isError: true,
      );
      return;
    }

    if (_saving) {
      _showMessage('Bitte warte, bis der aktuelle Vorgang abgeschlossen ist.');
      return;
    }

    var area = _selectedArea;

    if (area == null) {
      final areaName = await _showCreateAreaDialog();

      if (areaName == null || !mounted) {
        return;
      }

      setState(() {
        _saving = true;
      });

      try {
        final createdArea = await _tableService.createArea(
          storeId: plan.storeId,
          name: areaName,
        );

        if (!mounted) return;

        final updatedPlan = TablePlanData(
          storeId: plan.storeId,
          storeName: plan.storeName,
          areas: [...plan.areas, createdArea],
        );

        setState(() {
          _plan = updatedPlan;
          _selectedArea = createdArea;
          area = createdArea;
          _tables = [];
          _selectedTable = null;
        });

        _showMessage('Bereich "$areaName" wurde angelegt.');
      } catch (error) {
        if (!mounted) return;

        _showMessage(
          'Bereich konnte nicht angelegt werden: '
          '$error',
          isError: true,
        );

        return;
      } finally {
        if (mounted) {
          setState(() {
            _saving = false;
          });
        }
      }
    }

    final selectedArea = area;

    if (selectedArea == null || !mounted) {
      return;
    }

    final result = await showDialog<TablePropertiesResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return const TablePropertiesDialog(
          title: 'Neuen Tisch anlegen',
          submitLabel: 'Tisch anlegen',
        );
      },
    );

    if (result == null || !mounted) return;

    setState(() {
      _saving = true;
    });

    try {
      final offset = _nextFreePosition();

      final created = await _tableService.createTable(
        storeId: plan.storeId,
        areaId: selectedArea.id,
        name: result.name,
        seats: result.seats,
        shape: result.shape,
        width: result.width,
        height: result.height,
        positionX: offset.dx,
        positionY: offset.dy,
      );

      if (!mounted) return;

      setState(() {
        _tables = [..._tables, created];
        _selectedTable = created;
        _fitRequest++;
      });

      _tableChannel = _tableService.subscribeToTables(
        areaId: selectedArea.id,
        onChanged: _reloadSelectedArea,
      );

      _showMessage('${created.name} wurde angelegt.');
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        'Tisch konnte nicht angelegt werden: '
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

  Future<String?> _showCreateAreaDialog() async {
    final controller = TextEditingController(text: 'Hauptbereich');

    final result = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Ersten Bereich anlegen'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Für diesen Store existiert noch '
                  'kein aktiver Bereich. Lege zuerst '
                  'einen Bereich an.',
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: controller,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Bereichsname',
                    hintText: 'z. B. Innenbereich',
                    prefixIcon: Icon(Icons.layers_outlined),
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: (_) {
                    final value = controller.text.trim();

                    if (value.isNotEmpty) {
                      Navigator.of(dialogContext).pop(value);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
              child: const Text('Abbrechen'),
            ),
            FilledButton.icon(
              onPressed: () {
                final value = controller.text.trim();

                if (value.isEmpty) {
                  return;
                }

                Navigator.of(dialogContext).pop(value);
              },
              icon: const Icon(Icons.add_business_outlined),
              label: const Text('Bereich anlegen'),
            ),
          ],
        );
      },
    );

    controller.dispose();
    return result;
  }

  Offset _nextFreePosition() {
    const margin = 80.0;
    const step = 160.0;

    final index = _tables.length;
    final column = index % 6;
    final row = index ~/ 6;

    return Offset(margin + column * step, margin + row * step);
  }

  Future<void> _editSelectedTable() async {
    final selected = _selectedTable;

    if (selected == null || _saving) return;

    final result = await showDialog<TablePropertiesResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return TablePropertiesDialog(
          title: 'Tisch bearbeiten',
          submitLabel: 'Speichern',
          table: selected,
        );
      },
    );

    if (result == null || !mounted) return;

    setState(() {
      _saving = true;
    });

    try {
      final updated = await _tableService.updateTable(
        table: selected.copyWith(
          name: result.name,
          seats: result.seats,
          shape: result.shape,
          width: result.width,
          height: result.height,
          rotation: result.rotation,
          status: result.status,
        ),
      );

      if (!mounted) return;

      setState(() {
        _tables = _tables
            .map((table) => table.id == updated.id ? updated : table)
            .toList(growable: false);
        _selectedTable = updated;
      });

      _showMessage('${updated.name} wurde aktualisiert.');
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        'Tisch konnte nicht gespeichert werden: '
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

  Future<void> _deleteSelectedTable() async {
    final selected = _selectedTable;

    if (selected == null || _saving) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Tisch löschen?'),
          content: Text(
            '${selected.name} wird dauerhaft '
            'gelöscht.',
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
      await _tableService.deleteTable(selected.id);

      if (!mounted) return;

      setState(() {
        _tables = _tables
            .where((table) => table.id != selected.id)
            .toList(growable: false);
        _selectedTable = null;
      });

      _showMessage('${selected.name} wurde gelöscht.');
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        'Tisch konnte nicht gelöscht werden: '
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

    if (_error != null || _plan == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Der Tischplan konnte nicht '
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
                  _loadPlan();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Erneut versuchen'),
              ),
            ],
          ),
        ),
      );
    }

    final plan = _plan!;
    final compact = MediaQuery.sizeOf(context).width < 900;

    return Column(
      children: [
        Material(
          color: const Color(0xFF181818),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Wrap(
              spacing: 18,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.storefront_outlined,
                      color: Color(0xFFD4AF37),
                    ),
                    const SizedBox(width: 10),
                    if (_stores.length > 1)
                      DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _selectedStore?.id,
                          borderRadius: BorderRadius.circular(12),
                          items: _stores
                              .map(
                                (store) => DropdownMenuItem<String>(
                                  value: store.id,
                                  child: Text(
                                    store.name,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              )
                              .toList(growable: false),
                          onChanged: _loading
                              ? null
                              : (storeId) {
                                  if (storeId == null) {
                                    return;
                                  }

                                  final store = _stores.firstWhere(
                                    (item) => item.id == storeId,
                                  );

                                  _selectStore(store);
                                },
                        ),
                      )
                    else
                      Text(
                        plan.storeName,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: compact ? 340 : 420,
                      child: AreaSelector(
                        areas: plan.areas,
                        selectedAreaId: _selectedArea?.id,
                        onSelected: _selectArea,
                      ),
                    ),
                    if (!compact &&
                        widget.canWrite &&
                        _selectedArea != null) ...[
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: 'Bereich umbenennen',
                        onPressed: _saving ? null : _renameSelectedArea,
                        icon: const Icon(Icons.edit_outlined),
                      ),
                    ],
                  ],
                ),
                if (!compact)
                  TableEditorToolbar(
                    editMode: _editMode,
                    canWrite: widget.canWrite,
                    saving: _saving,
                    snapToGrid: _snapToGrid,
                    onToggleEditMode: _toggleEditMode,
                    onAddTable: _createTable,
                    onToggleSnap: (value) {
                      setState(() {
                        _snapToGrid = value;
                      });
                    },
                  ),
                if (!compact)
                  IconButton(
                    tooltip: 'Ansicht zurücksetzen',
                    onPressed: () {
                      _tableCanvasKey.currentState?.fitToTables();
                    },
                    icon: const Icon(Icons.fit_screen),
                  ),
                IconButton(
                  tooltip: 'Aktualisieren',
                  onPressed: _reloadSelectedArea,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
        ),
        if (_editMode)
          Container(
            width: double.infinity,
            color: const Color(0xFFD4AF37).withValues(alpha: 0.1),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: const Text(
              'Bearbeitungsmodus: Tisch ziehen, '
              'um seine Position zu speichern. '
              'Zoomen und Verschieben des Plans '
              'ist währenddessen deaktiviert.',
              style: TextStyle(color: Color(0xFFD4AF37)),
            ),
          ),
        Expanded(
          child: plan.areas.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.table_restaurant_outlined,
                          size: 72,
                          color: Color(0xFFD4AF37),
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'Für diesen Store sind noch keine '
                          'aktiven Bereiche angelegt.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 18),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Lege jetzt den ersten Bereich und '
                          'anschließend den ersten Tisch an.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white60),
                        ),
                        if (widget.canWrite) ...[
                          const SizedBox(height: 24),
                          FilledButton.icon(
                            onPressed: _saving ? null : _createTable,
                            icon: const Icon(Icons.add),
                            label: const Text('Ersten Tisch anlegen'),
                          ),
                        ],
                      ],
                    ),
                  ),
                )
              : Row(
                  children: [
                    Expanded(
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: TableCanvas(
                              key: _tableCanvasKey,
                              tables: _tables,
                              selectedTableId: _selectedTable?.id,
                              editMode: _editMode,
                              draftPositions: _draftPositions,
                              fitRequest: _fitRequest,
                              onTableSelected: _selectTable,
                              onTableDragUpdate: _updateDraftPosition,
                              onTableDragEnd: _saveDraftPosition,
                            ),
                          ),
                          if (_loadingTables)
                            const Positioned.fill(
                              child: ColoredBox(
                                color: Color(0x66000000),
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (!compact)
                      SizedBox(
                        width: 310,
                        child: Material(
                          color: const Color(0xFF181818),
                          child: TableInfoPanel(
                            table: _selectedTable,
                            editMode: _editMode,
                            canWrite: widget.canWrite,
                            onEdit: _editSelectedTable,
                            onDelete: _deleteSelectedTable,
                            onOpenTable: () {
                              final selected = _selectedTable;
                              if (selected != null) {
                                _openTableForOrder(selected);
                              }
                            },
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

extension _FirstOrNullExtension<T> on Iterable<T> {
  T? get firstOrNull {
    final iterator = this.iterator;
    return iterator.moveNext() ? iterator.current : null;
  }
}
