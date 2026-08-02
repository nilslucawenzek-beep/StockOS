import 'package:flutter/material.dart';

import '../models/access_context.dart';

class LoungeSidebar extends StatelessWidget {
  const LoungeSidebar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.access,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final AccessContext? access;

  @override
  Widget build(BuildContext context) {
    final destinations = access == null
        ? _allDestinations()
        : _buildDestinations(access!);

    final visibleSelectedIndex = destinations.indexWhere(
      (destination) => destination.pageIndex == selectedIndex,
    );

    return NavigationRail(
      backgroundColor: const Color(0xFF181818),
      extended: true,
      minExtendedWidth: 220,
      selectedIndex: visibleSelectedIndex >= 0 ? visibleSelectedIndex : 0,
      onDestinationSelected: (index) {
        onDestinationSelected(destinations[index].pageIndex);
      },
      leading: const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.local_bar_rounded, color: Color(0xFFD4AF37), size: 34),
            SizedBox(width: 12),
            Text(
              'LoungeOS',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
      selectedIconTheme: const IconThemeData(color: Color(0xFFD4AF37)),
      selectedLabelTextStyle: const TextStyle(
        color: Color(0xFFD4AF37),
        fontWeight: FontWeight.bold,
      ),
      unselectedIconTheme: const IconThemeData(color: Colors.white70),
      unselectedLabelTextStyle: const TextStyle(color: Colors.white70),
      destinations: destinations
          .map(
            (destination) => NavigationRailDestination(
              icon: Icon(destination.icon),
              selectedIcon: Icon(destination.selectedIcon),
              label: Text(destination.label),
            ),
          )
          .toList(growable: false),
    );
  }

  List<_SidebarDestination> _allDestinations() {
    return const [
      _SidebarDestination(
        pageIndex: 0,
        label: 'Dashboard',
        icon: Icons.dashboard_outlined,
        selectedIcon: Icons.dashboard,
      ),
      _SidebarDestination(
        pageIndex: 1,
        label: 'Bestellungen',
        icon: Icons.receipt_long_outlined,
        selectedIcon: Icons.receipt_long,
      ),
      _SidebarDestination(
        pageIndex: 2,
        label: 'Tische',
        icon: Icons.table_restaurant_outlined,
        selectedIcon: Icons.table_restaurant,
      ),
      _SidebarDestination(
        pageIndex: 3,
        label: 'Produkte',
        icon: Icons.restaurant_menu_outlined,
        selectedIcon: Icons.restaurant_menu,
      ),
      _SidebarDestination(
        pageIndex: 4,
        label: 'Arbeitsplätze',
        icon: Icons.room_service_outlined,
        selectedIcon: Icons.room_service,
      ),
      _SidebarDestination(
        pageIndex: 5,
        label: 'Lager',
        icon: Icons.inventory_2_outlined,
        selectedIcon: Icons.inventory_2,
      ),
      _SidebarDestination(
        pageIndex: 6,
        label: 'Mitarbeiter',
        icon: Icons.people_outline,
        selectedIcon: Icons.people,
      ),
      _SidebarDestination(
        pageIndex: 7,
        label: 'Einstellungen',
        icon: Icons.settings_outlined,
        selectedIcon: Icons.settings,
      ),
    ];
  }

  List<_SidebarDestination> _buildDestinations(AccessContext access) {
    final destinations = <_SidebarDestination>[
      const _SidebarDestination(
        pageIndex: 0,
        label: 'Dashboard',
        icon: Icons.dashboard_outlined,
        selectedIcon: Icons.dashboard,
      ),
    ];

    if (access.can('orders.read')) {
      destinations.addAll(const [
        _SidebarDestination(
          pageIndex: 1,
          label: 'Bestellungen',
          icon: Icons.receipt_long_outlined,
          selectedIcon: Icons.receipt_long,
        ),
        _SidebarDestination(
          pageIndex: 4,
          label: 'Arbeitsplätze',
          icon: Icons.room_service_outlined,
          selectedIcon: Icons.room_service,
        ),
      ]);
    }

    if (access.can('tables.read')) {
      destinations.add(
        const _SidebarDestination(
          pageIndex: 2,
          label: 'Tische',
          icon: Icons.table_restaurant_outlined,
          selectedIcon: Icons.table_restaurant,
        ),
      );
    }

    if (access.can('products.read')) {
      destinations.add(
        const _SidebarDestination(
          pageIndex: 3,
          label: 'Produkte',
          icon: Icons.restaurant_menu_outlined,
          selectedIcon: Icons.restaurant_menu,
        ),
      );
    }

    if (access.can('inventory.read')) {
      destinations.add(
        const _SidebarDestination(
          pageIndex: 5,
          label: 'Lager',
          icon: Icons.inventory_2_outlined,
          selectedIcon: Icons.inventory_2,
        ),
      );
    }

    if (access.can('employees.read')) {
      destinations.add(
        const _SidebarDestination(
          pageIndex: 6,
          label: 'Mitarbeiter',
          icon: Icons.people_outline,
          selectedIcon: Icons.people,
        ),
      );
    }

    if (access.can('settings.read')) {
      destinations.add(
        const _SidebarDestination(
          pageIndex: 7,
          label: 'Einstellungen',
          icon: Icons.settings_outlined,
          selectedIcon: Icons.settings,
        ),
      );
    }

    destinations.sort(
      (left, right) => left.pageIndex.compareTo(right.pageIndex),
    );

    return destinations;
  }
}

class _SidebarDestination {
  const _SidebarDestination({
    required this.pageIndex,
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final int pageIndex;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
