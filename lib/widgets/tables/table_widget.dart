import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/dining_table.dart';

class DiningTableWidget extends StatelessWidget {
  const DiningTableWidget({
    required this.table,
    required this.selected,
    required this.editMode,
    required this.visualScale,
    required this.onTap,
    this.displayWidth,
    this.displayHeight,
    this.minimumNameFontSize,
    this.minimumSeatsFontSize,
    required this.onDragUpdate,
    required this.onDragEnd,
    super.key,
  });

  final DiningTable table;
  final bool selected;
  final bool editMode;

  /// Skaliert ausschließlich die Darstellung.
  /// Die in Supabase gespeicherte Tischgröße bleibt unverändert.
  final double visualScale;

  final double? displayWidth;
  final double? displayHeight;
  final double? minimumNameFontSize;
  final double? minimumSeatsFontSize;

  final VoidCallback onTap;
  final ValueChanged<Offset> onDragUpdate;
  final VoidCallback onDragEnd;

  Color _statusColor() {
    return switch (table.status) {
      DiningTableStatus.free => const Color(0xFF2E7D32),
      DiningTableStatus.reserved => const Color(0xFFF9A825),
      DiningTableStatus.occupied => const Color(0xFFC62828),
    };
  }

  BorderRadius _borderRadius() {
    return switch (table.shape) {
      DiningTableShape.round => BorderRadius.circular(999),
      DiningTableShape.square => BorderRadius.circular(12 * visualScale),
      DiningTableShape.rectangle => BorderRadius.circular(12 * visualScale),
    };
  }

  @override
  Widget build(BuildContext context) {
    final color = _statusColor();

    final displayWidth = table.width * visualScale;

    final displayHeight = table.height * visualScale;

    // Auf kleinen Displays bleibt der Text auch bei einer weiter
    // herausgezoomten Gesamtansicht gut lesbar.
    final tableNameFontSize = math.max(
      minimumNameFontSize ?? 15.5,
      19 * visualScale,
    );

    final seatsFontSize = math.max(
      minimumSeatsFontSize ?? 11.5,
      13.5 * visualScale,
    );

    final content = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: displayWidth,
      height: displayHeight,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.22),
        borderRadius: _borderRadius(),
        border: Border.all(
          color: selected ? const Color(0xFFD4AF37) : color,
          width: selected ? 3 : 2,
        ),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: const Color(0xFFD4AF37).withValues(alpha: 0.28),
                  blurRadius: 16,
                ),
              ]
            : null,
      ),
      child: Stack(
        children: [
          Center(
            child: Padding(
              padding: EdgeInsets.all(math.max(4, 8 * visualScale)),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      table.name,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: tableNameFontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: math.max(2, 3 * visualScale)),
                    Text(
                      '${table.seats} Plätze',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: seatsFontSize,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (editMode)
            Positioned(
              right: math.max(3, 5 * visualScale),
              top: math.max(3, 5 * visualScale),
              child: Icon(
                Icons.open_with,
                size: math.max(14, 16 * visualScale),
                color: const Color(0xFFD4AF37),
              ),
            ),
        ],
      ),
    );

    return Transform.rotate(
      angle: table.rotation * math.pi / 180,
      child: Material(
        color: Colors.transparent,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          onPanStart: editMode ? (_) => onTap() : null,
          onPanUpdate: editMode
              ? (details) => onDragUpdate(details.delta)
              : null,
          onPanEnd: editMode ? (_) => onDragEnd() : null,
          child: content,
        ),
      ),
    );
  }
}
