import 'package:flutter/material.dart';

import '../../models/store_area.dart';

class AreaSelector extends StatelessWidget {
  const AreaSelector({
    required this.areas,
    required this.selectedAreaId,
    required this.onSelected,
    super.key,
  });

  final List<StoreArea> areas;
  final String? selectedAreaId;
  final ValueChanged<StoreArea> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: areas.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final area = areas[index];

          return ChoiceChip(
            selected: area.id == selectedAreaId,
            avatar: Icon(
              area.name.toLowerCase().contains('außen')
                  ? Icons.deck_outlined
                  : Icons.chair_outlined,
              size: 18,
            ),
            label: Text(area.name),
            onSelected: (_) => onSelected(area),
          );
        },
      ),
    );
  }
}
