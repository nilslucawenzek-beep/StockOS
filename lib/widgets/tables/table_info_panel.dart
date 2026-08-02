import 'package:flutter/material.dart';

import '../../models/dining_table.dart';

class TableInfoPanel extends StatelessWidget {
  const TableInfoPanel({
    required this.table,
    required this.editMode,
    required this.canWrite,
    required this.onEdit,
    required this.onDelete,
    required this.onOpenTable,
    super.key,
  });

  final DiningTable? table;
  final bool editMode;
  final bool canWrite;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onOpenTable;

  Color _statusColor(DiningTableStatus status) {
    return switch (status) {
      DiningTableStatus.free => const Color(0xFF4CAF50),
      DiningTableStatus.reserved => const Color(0xFFFFC107),
      DiningTableStatus.occupied => const Color(0xFFF44336),
    };
  }

  @override
  Widget build(BuildContext context) {
    final selected = table;

    if (selected == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Wähle einen Tisch aus, um '
            'Details anzuzeigen.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white60),
          ),
        ),
      );
    }

    final statusColor = _statusColor(selected.status);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          selected.name,
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 18),
        Chip(
          avatar: Icon(Icons.circle, size: 14, color: statusColor),
          label: Text(selected.status.label),
          side: BorderSide(color: statusColor),
        ),
        const SizedBox(height: 18),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.chair_outlined),
          title: const Text('Plätze'),
          trailing: Text(
            selected.seats.toString(),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.category_outlined),
          title: const Text('Form'),
          trailing: Text(selected.shape.label),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.straighten),
          title: const Text('Größe'),
          trailing: Text(
            '${selected.width.round()} × '
            '${selected.height.round()}',
          ),
        ),
        const SizedBox(height: 20),
        if (editMode && canWrite) ...[
          FilledButton.icon(
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Eigenschaften bearbeiten'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: Colors.redAccent),
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline),
            label: const Text('Tisch löschen'),
          ),
        ] else ...[
          FilledButton.icon(
            onPressed: onOpenTable,
            icon: const Icon(Icons.login),
            label: const Text('Tisch öffnen'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Reservierungen folgen '
                    'in einem späteren Sprint.',
                  ),
                ),
              );
            },
            icon: const Icon(Icons.event_available_outlined),
            label: const Text('Reservieren'),
          ),
        ],
      ],
    );
  }
}
