import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/dining_table.dart';
import 'table_widget.dart';

class TableCanvas extends StatefulWidget {
  const TableCanvas({
    required this.tables,
    required this.selectedTableId,
    required this.editMode,
    required this.draftPositions,
    required this.fitRequest,
    required this.onTableSelected,
    required this.onTableDragUpdate,
    required this.onTableDragEnd,
    super.key,
  });

  final List<DiningTable> tables;
  final String? selectedTableId;
  final bool editMode;
  final Map<String, Offset> draftPositions;
  final int fitRequest;

  final ValueChanged<DiningTable> onTableSelected;

  final void Function(DiningTable table, Offset delta) onTableDragUpdate;

  final ValueChanged<DiningTable> onTableDragEnd;

  static const Size canvasSize = Size(1400, 900);

  @override
  State<TableCanvas> createState() => TableCanvasState();
}

class TableCanvasState extends State<TableCanvas> {
  static const double _minimumScale = 0.20;
  static const double _maximumScale = 2.50;

  final TransformationController _transformationController =
      TransformationController();

  Size _viewportSize = Size.zero;
  bool _fitScheduled = false;

  bool get _isCompact => _viewportSize.width < 900;

  @override
  void initState() {
    super.initState();
    _scheduleFit();
  }

  @override
  void didUpdateWidget(covariant TableCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.fitRequest != widget.fitRequest) {
      _scheduleFit();
    }
  }

  @override
  void dispose() {
    _transformationController.dispose();
    super.dispose();
  }

  /// Setzt nur die Desktop-Ansicht zurück.
  ///
  /// Auf dem Handy gibt es absichtlich keinen Zoom und kein Verschieben
  /// der gesamten Zeichenfläche.
  void fitToTables() {
    if (!mounted ||
        _viewportSize.isEmpty ||
        widget.tables.isEmpty ||
        _isCompact) {
      return;
    }

    final bounds = Rect.fromLTWH(
      0,
      0,
      TableCanvas.canvasSize.width,
      TableCanvas.canvasSize.height,
    );

    final availableWidth = math.max(1, _viewportSize.width - 36);

    final availableHeight = math.max(1, _viewportSize.height - 36);

    final scale = math
        .min(availableWidth / bounds.width, availableHeight / bounds.height)
        .clamp(_minimumScale, 1.0)
        .toDouble();

    final scaledWidth = bounds.width * scale;
    final scaledHeight = bounds.height * scale;

    final offsetX = (_viewportSize.width - scaledWidth) / 2;
    final offsetY = (_viewportSize.height - scaledHeight) / 2;

    final matrix = Matrix4.identity()
      ..setEntry(0, 0, scale)
      ..setEntry(1, 1, scale)
      ..setEntry(0, 3, offsetX)
      ..setEntry(1, 3, offsetY);

    _transformationController.value = matrix;
  }

  void _scheduleFit() {
    if (_fitScheduled) return;

    _fitScheduled = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fitScheduled = false;
      fitToTables();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.tables.isEmpty) {
      return const ColoredBox(
        color: Color(0xFF111111),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.table_restaurant_outlined,
                size: 72,
                color: Color(0xFFD4AF37),
              ),
              SizedBox(height: 16),
              Text(
                'In diesem Bereich sind noch keine '
                'Tische angelegt.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18),
              ),
            ],
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final nextViewport = Size(constraints.maxWidth, constraints.maxHeight);

        final viewportChanged =
            nextViewport != _viewportSize &&
            nextViewport.width.isFinite &&
            nextViewport.height.isFinite &&
            nextViewport.width > 0 &&
            nextViewport.height > 0;

        if (viewportChanged) {
          final hadViewport = !_viewportSize.isEmpty;
          _viewportSize = nextViewport;

          if (!hadViewport || !widget.editMode) {
            _scheduleFit();
          }
        }

        if (_isCompact) {
          return _buildCompactCanvas();
        }

        return _buildDesktopCanvas();
      },
    );
  }

  Widget _buildCompactCanvas() {
    final indoor = _isIndoorArea();

    return ClipRect(
      child: ColoredBox(
        color: const Color(0xFF111111),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _GridPainter(emphasized: false)),
            ),
            if (indoor)
              ..._buildIndoorMobileTables()
            else
              ..._buildOutdoorMobileTables(),
          ],
        ),
      ),
    );
  }

  bool _isIndoorArea() {
    final dCount = widget.tables
        .where((table) => table.name.trim().toUpperCase().startsWith('D'))
        .length;

    return dCount >= math.max(1, (widget.tables.length * 0.7).ceil());
  }

  List<Widget> _buildIndoorMobileTables() {
    const horizontalPadding = 28.0;
    const topPadding = 18.0;
    const bottomPadding = 28.0;
    const columnGap = 28.0;
    const rowGap = 20.0;

    final width = _viewportSize.width;
    final height = _viewportSize.height;

    final cardWidth = (width - horizontalPadding * 2 - columnGap) / 2;

    final d1Height = math.min(112.0, height * 0.14);

    final rowHeight =
        (height - topPadding - bottomPadding - d1Height - rowGap * 4) / 4;

    final cardHeight = math.max(82.0, math.min(130.0, rowHeight));

    final leftX = horizontalPadding;
    final rightX = width - horizontalPadding - cardWidth;

    const leftNames = ['D6', 'D7', 'D8', 'D9'];
    const rightNames = ['D5', 'D4', 'D3', 'D2'];

    final result = <Widget>[];

    for (var index = 0; index < 4; index++) {
      final y = topPadding + index * (cardHeight + rowGap);

      final left = _findTable(leftNames[index]);
      final right = _findTable(rightNames[index]);

      if (left != null) {
        result.add(
          _mobileTable(
            table: left,
            left: leftX,
            top: y,
            width: cardWidth,
            height: cardHeight,
            nameFontSize: 22,
            seatsFontSize: 16,
          ),
        );
      }

      if (right != null) {
        result.add(
          _mobileTable(
            table: right,
            left: rightX,
            top: y,
            width: cardWidth,
            height: cardHeight,
            nameFontSize: 22,
            seatsFontSize: 16,
          ),
        );
      }
    }

    final d1 = _findTable('D1');

    if (d1 != null) {
      final d1Width = math.min(width * 0.54, cardWidth * 1.4);

      result.add(
        _mobileTable(
          table: d1,
          left: (width - d1Width) / 2,
          top: height - bottomPadding - d1Height,
          width: d1Width,
          height: d1Height,
          nameFontSize: 24,
          seatsFontSize: 17,
        ),
      );
    }

    return result;
  }

  List<Widget> _buildOutdoorMobileTables() {
    const sidePadding = 18.0;
    const topPadding = 16.0;
    const bottomPadding = 26.0;
    const rowGap = 12.0;

    final width = _viewportSize.width;
    final height = _viewportSize.height;

    final sideCardWidth = math.min(88.0, width * 0.19);

    final topCardWidth = math.min(94.0, width * 0.21);

    final topCardHeight = math.min(72.0, height * 0.085);

    final bottomCardHeight = math.min(70.0, height * 0.08);

    const bottomNames = ['T18', 'A1', 'A2', 'ST', 'T2'];

    const bottomGap = 10.0;

    final bottomWidth =
        (width - sidePadding * 2 - bottomGap * (bottomNames.length - 1)) /
        bottomNames.length;

    final bottomY = height - bottomPadding - bottomCardHeight;

    const leftNames = ['T13', 'T14', 'T15', 'T16', 'T17'];

    const rightNames = ['T8', 'T7', 'T6', 'T5', 'T4', 'T3'];

    final columnsTop = topPadding + topCardHeight + 24;

    final columnsBottom = bottomY - 18;

    final leftHeight = math.min(
      72.0,
      (columnsBottom - columnsTop - rowGap * (leftNames.length - 1)) /
          leftNames.length,
    );

    final rightHeight = math.min(
      72.0,
      (columnsBottom - columnsTop - rowGap * (rightNames.length - 1)) /
          rightNames.length,
    );

    final result = <Widget>[];

    const topNames = ['T12', 'T10', 'T9'];
    const topGap = 8.0;

    for (var index = 0; index < topNames.length; index++) {
      final table = _findTable(topNames[index]);

      if (table != null) {
        result.add(
          _mobileTable(
            table: table,
            left: sidePadding + index * (topCardWidth + topGap),
            top: topPadding,
            width: topCardWidth,
            height: topCardHeight,
            nameFontSize: 18,
            seatsFontSize: 13,
          ),
        );
      }
    }

    for (var index = 0; index < leftNames.length; index++) {
      final table = _findTable(leftNames[index]);

      if (table != null) {
        result.add(
          _mobileTable(
            table: table,
            left: sidePadding,
            top: columnsTop + index * (leftHeight + rowGap),
            width: sideCardWidth,
            height: leftHeight,
            nameFontSize: 17,
            seatsFontSize: 12,
          ),
        );
      }
    }

    for (var index = 0; index < rightNames.length; index++) {
      final table = _findTable(rightNames[index]);

      if (table != null) {
        result.add(
          _mobileTable(
            table: table,
            left: width - sidePadding - sideCardWidth,
            top: columnsTop + index * (rightHeight + rowGap),
            width: sideCardWidth,
            height: rightHeight,
            nameFontSize: 17,
            seatsFontSize: 12,
          ),
        );
      }
    }

    for (var index = 0; index < bottomNames.length; index++) {
      final table = _findTable(bottomNames[index]);

      if (table != null) {
        result.add(
          _mobileTable(
            table: table,
            left: sidePadding + index * (bottomWidth + bottomGap),
            top: bottomY,
            width: bottomWidth,
            height: bottomCardHeight,
            nameFontSize: 16,
            seatsFontSize: 11.5,
          ),
        );
      }
    }

    final known = {...topNames, ...leftNames, ...rightNames, ...bottomNames};

    final remaining = widget.tables.where(
      (table) => !known.contains(table.name.trim().toUpperCase()),
    );

    var index = 0;

    for (final table in remaining) {
      final column = index % 3;
      final row = index ~/ 3;

      result.add(
        _mobileTable(
          table: table,
          left: width * 0.28 + column * 92,
          top: height * 0.30 + row * 82,
          width: 82,
          height: 64,
          nameFontSize: 15,
          seatsFontSize: 11,
        ),
      );

      index++;
    }

    return result;
  }

  DiningTable? _findTable(String name) {
    final normalized = name.trim().toUpperCase();

    for (final table in widget.tables) {
      if (table.name.trim().toUpperCase() == normalized) {
        return table;
      }
    }

    return null;
  }

  Widget _mobileTable({
    required DiningTable table,
    required double left,
    required double top,
    required double width,
    required double height,
    required double nameFontSize,
    required double seatsFontSize,
  }) {
    return Positioned(
      left: left,
      top: top,
      width: width,
      height: height,
      child: DiningTableWidget(
        table: table,
        selected: table.id == widget.selectedTableId,
        editMode: false,
        visualScale: 1,
        displayWidth: width,
        displayHeight: height,
        minimumNameFontSize: nameFontSize,
        minimumSeatsFontSize: seatsFontSize,
        onTap: () => widget.onTableSelected(table),
        onDragUpdate: (_) {},
        onDragEnd: () {},
      ),
    );
  }

  Widget _buildDesktopCanvas() {
    return Stack(
      children: [
        Positioned.fill(
          child: InteractiveViewer(
            transformationController: _transformationController,
            minScale: _minimumScale,
            maxScale: _maximumScale,
            boundaryMargin: const EdgeInsets.all(300),
            constrained: false,
            panEnabled: !widget.editMode,
            scaleEnabled: !widget.editMode,
            child: Container(
              width: TableCanvas.canvasSize.width,
              height: TableCanvas.canvasSize.height,
              decoration: BoxDecoration(
                color: const Color(0xFF111111),
                border: Border.all(color: const Color(0xFF303030)),
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _GridPainter(emphasized: widget.editMode),
                    ),
                  ),
                  for (final table in widget.tables)
                    _buildDesktopPositionedTable(table),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          right: 14,
          bottom: 14,
          child: FloatingActionButton.small(
            heroTag: null,
            tooltip: 'Ansicht zurücksetzen',
            onPressed: fitToTables,
            backgroundColor: const Color(0xFF242424),
            foregroundColor: const Color(0xFFD4AF37),
            child: const Icon(Icons.fit_screen),
          ),
        ),
      ],
    );
  }

  Widget _buildDesktopPositionedTable(DiningTable table) {
    final draft = widget.draftPositions[table.id];

    final left = draft?.dx ?? table.positionX;
    final top = draft?.dy ?? table.positionY;

    return Positioned(
      left: left,
      top: top,
      width: table.width,
      height: table.height,
      child: DiningTableWidget(
        table: table,
        selected: table.id == widget.selectedTableId,
        editMode: widget.editMode,
        visualScale: 1,
        onTap: () => widget.onTableSelected(table),
        onDragUpdate: (delta) {
          widget.onTableDragUpdate(table, delta);
        },
        onDragEnd: () {
          widget.onTableDragEnd(table);
        },
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  const _GridPainter({required this.emphasized});

  final bool emphasized;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = emphasized ? const Color(0xFF323232) : const Color(0xFF232323)
      ..strokeWidth = 1;

    const spacing = 40.0;

    for (double x = 0; x <= size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    for (double y = 0; y <= size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter oldDelegate) {
    return oldDelegate.emphasized != emphasized;
  }
}
