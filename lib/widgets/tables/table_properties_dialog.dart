import 'package:flutter/material.dart';

import '../../models/dining_table.dart';

class TablePropertiesResult {
  const TablePropertiesResult({
    required this.name,
    required this.seats,
    required this.shape,
    required this.width,
    required this.height,
    required this.rotation,
    required this.status,
  });

  final String name;
  final int seats;
  final DiningTableShape shape;
  final double width;
  final double height;
  final double rotation;
  final DiningTableStatus status;
}

class TablePropertiesDialog extends StatefulWidget {
  const TablePropertiesDialog({
    required this.title,
    required this.submitLabel,
    this.table,
    super.key,
  });

  final String title;
  final String submitLabel;
  final DiningTable? table;

  @override
  State<TablePropertiesDialog> createState() => _TablePropertiesDialogState();
}

class _TablePropertiesDialogState extends State<TablePropertiesDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _seatsController;
  late final TextEditingController _widthController;
  late final TextEditingController _heightController;
  late final TextEditingController _rotationController;

  late DiningTableShape _shape;
  late DiningTableStatus _status;

  @override
  void initState() {
    super.initState();

    final table = widget.table;

    _nameController = TextEditingController(text: table?.name ?? '');
    _seatsController = TextEditingController(
      text: (table?.seats ?? 4).toString(),
    );
    _widthController = TextEditingController(
      text: (table?.width ?? 120).round().toString(),
    );
    _heightController = TextEditingController(
      text: (table?.height ?? 80).round().toString(),
    );
    _rotationController = TextEditingController(
      text: (table?.rotation ?? 0).round().toString(),
    );

    _shape = table?.shape ?? DiningTableShape.rectangle;
    _status = table?.status ?? DiningTableStatus.free;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _seatsController.dispose();
    _widthController.dispose();
    _heightController.dispose();
    _rotationController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    final seats = int.tryParse(_seatsController.text.trim());
    final width = double.tryParse(_widthController.text.trim());
    final height = double.tryParse(_heightController.text.trim());
    final rotation = double.tryParse(_rotationController.text.trim());

    if (name.isEmpty) {
      _showMessage('Bitte einen Tischnamen eingeben.');
      return;
    }

    if (seats == null || seats <= 0) {
      _showMessage('Die Anzahl der Plätze ist ungültig.');
      return;
    }

    if (width == null || width < 50) {
      _showMessage('Die Breite muss mindestens 50 betragen.');
      return;
    }

    if (height == null || height < 50) {
      _showMessage('Die Höhe muss mindestens 50 betragen.');
      return;
    }

    Navigator.of(context).pop(
      TablePropertiesResult(
        name: name,
        seats: seats,
        shape: _shape,
        width: width,
        height: height,
        rotation: rotation ?? 0,
        status: _status,
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            children: [
              TextField(
                controller: _nameController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Tischname',
                  prefixIcon: Icon(Icons.label_outline),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _seatsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Plätze',
                  prefixIcon: Icon(Icons.chair_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<DiningTableShape>(
                initialValue: _shape,
                decoration: const InputDecoration(
                  labelText: 'Form',
                  prefixIcon: Icon(Icons.category_outlined),
                  border: OutlineInputBorder(),
                ),
                items: DiningTableShape.values
                    .map(
                      (shape) => DropdownMenuItem(
                        value: shape,
                        child: Text(shape.label),
                      ),
                    )
                    .toList(growable: false),
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    _shape = value;
                  });
                },
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _widthController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Breite',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _heightController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Höhe',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _rotationController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Drehung in Grad',
                  prefixIcon: Icon(Icons.rotate_right),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<DiningTableStatus>(
                initialValue: _status,
                decoration: const InputDecoration(
                  labelText: 'Status',
                  prefixIcon: Icon(Icons.circle_outlined),
                  border: OutlineInputBorder(),
                ),
                items: DiningTableStatus.values
                    .map(
                      (status) => DropdownMenuItem(
                        value: status,
                        child: Text(status.label),
                      ),
                    )
                    .toList(growable: false),
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    _status = value;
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
