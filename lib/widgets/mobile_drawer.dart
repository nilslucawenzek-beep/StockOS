import 'package:flutter/material.dart';

import '../models/access_context.dart';

class LoungeMobileDrawer extends StatelessWidget {
  const LoungeMobileDrawer({
    required this.selectedPageIndex,
    required this.email,
    required this.access,
    required this.onSelected,
    super.key,
  });

  final int selectedPageIndex;
  final String email;
  final AccessContext access;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final destinations = _buildDestinations();

    return Drawer(
      backgroundColor: const Color(0xFF181818),
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 20),
            const Icon(
              Icons.local_bar_rounded,
              color: Color(0xFFD4AF37),
              size: 48,
            ),
            const SizedBox(height: 12),
            const Text(
              'LoungeOS',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ),
            const SizedBox(height: 24),
            const Divider(),
            Expanded(
              child: ListView.builder(
                itemCount: destinations.length,
                itemBuilder: (context, index) {
                  final destination = destinations[index];

                  return ListTile(
                    selected: destination.pageIndex == selectedPageIndex,
                    selectedColor: const Color(0xFFD4AF37),
                    selectedTileColor: const Color(
                      0xFFD4AF37,
                    ).withValues(alpha: 0.08),
                    leading: Icon(destination.icon),
                    title: Text(destination.label),
                    onTap: () {
                      onSelected(destination.pageIndex);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<_MobileDestination> _buildDestinations() {
    final destinations = <_MobileDestination>[
      const _MobileDestination(
        pageIndex: 0,
        label: 'Dashboard',
        icon: Icons.dashboard_outlined,
      ),
    ];

    if (access.can('orders.read')) {
      destinations.addAll(const [
        _MobileDestination(
          pageIndex: 1,
          label: 'Bestellungen',
          icon: Icons.receipt_long_outlined,
        ),
        _MobileDestination(
          pageIndex: 4,
          label: 'Arbeitsplätze',
          icon: Icons.room_service_outlined,
        ),
      ]);
    }

    if (access.can('tables.read')) {
      destinations.add(
        const _MobileDestination(
          pageIndex: 2,
          label: 'Tische',
          icon: Icons.table_restaurant_outlined,
        ),
      );
    }

    if (access.can('products.read')) {
      destinations.add(
        const _MobileDestination(
          pageIndex: 3,
          label: 'Produkte',
          icon: Icons.restaurant_menu_outlined,
        ),
      );
    }

    if (access.can('inventory.read')) {
      destinations.add(
        const _MobileDestination(
          pageIndex: 5,
          label: 'Lager',
          icon: Icons.inventory_2_outlined,
        ),
      );
    }

    if (access.can('employees.read')) {
      destinations.add(
        const _MobileDestination(
          pageIndex: 6,
          label: 'Mitarbeiter',
          icon: Icons.people_outline,
        ),
      );
    }

    if (access.can('settings.read')) {
      destinations.add(
        const _MobileDestination(
          pageIndex: 7,
          label: 'Einstellungen',
          icon: Icons.settings_outlined,
        ),
      );
    }

    destinations.sort(
      (left, right) => left.pageIndex.compareTo(right.pageIndex),
    );

    return destinations;
  }
}

class _MobileDestination {
  const _MobileDestination({
    required this.pageIndex,
    required this.label,
    required this.icon,
  });

  final int pageIndex;
  final String label;
  final IconData icon;
}
