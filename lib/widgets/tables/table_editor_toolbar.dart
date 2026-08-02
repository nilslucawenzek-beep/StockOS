import 'package:flutter/material.dart';

class TableEditorToolbar extends StatelessWidget {
  const TableEditorToolbar({
    required this.editMode,
    required this.canWrite,
    required this.saving,
    required this.snapToGrid,
    required this.onToggleEditMode,
    required this.onAddTable,
    required this.onToggleSnap,
    super.key,
  });

  final bool editMode;
  final bool canWrite;
  final bool saving;
  final bool snapToGrid;

  final VoidCallback onToggleEditMode;
  final VoidCallback onAddTable;
  final ValueChanged<bool> onToggleSnap;

  @override
  Widget build(BuildContext context) {
    if (!canWrite) {
      return const SizedBox.shrink();
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (editMode)
          FilterChip(
            selected: snapToGrid,
            avatar: const Icon(Icons.grid_on_outlined, size: 18),
            label: const Text('Raster'),
            onSelected: saving
                ? null
                : (selected) {
                    onToggleSnap(selected);
                  },
          ),
        if (editMode)
          FilledButton.icon(
            onPressed: saving
                ? null
                : () {
                    onAddTable();
                  },
            icon: const Icon(Icons.add),
            label: const Text('Tisch'),
          ),
        OutlinedButton.icon(
          onPressed: saving
              ? null
              : () {
                  onToggleEditMode();
                },
          icon: Icon(editMode ? Icons.check : Icons.edit_outlined),
          label: Text(editMode ? 'Bearbeitung beenden' : 'Bearbeiten'),
        ),
        if (saving)
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
      ],
    );
  }
}
