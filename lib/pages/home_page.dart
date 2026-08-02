import 'package:flutter/material.dart';

import '../models/access_context.dart';
import '../models/user_profile.dart';
import '../modules/workstation/pages/workstation_store_selector_page.dart';
import '../services/access_control_service.dart';
import '../services/auth_service.dart';
import '../services/profile_service.dart';
import '../widgets/mobile_drawer.dart';
import '../widgets/sidebar.dart';
import 'employees_page.dart';
import 'login_page.dart';
import 'products_page.dart';
import 'settings_page.dart';
import 'tables_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final AuthService _authService = AuthService();
  final ProfileService _profileService = ProfileService();
  final AccessControlService _accessControlService = AccessControlService();

  UserProfile? _profile;
  AccessContext? _access;
  bool _isLoading = true;
  bool _isLoggingOut = false;
  String? _loadError;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadSessionContext();
  }

  Future<void> _loadSessionContext() async {
    try {
      final results = await Future.wait<Object>([
        _profileService.getCurrentProfile(),
        _accessControlService.loadCurrentAccessContext(),
      ]);

      if (!mounted) return;

      final profile = results[0] as UserProfile;
      final access = results[1] as AccessContext;
      final visible = _visiblePageIndexes(access);

      setState(() {
        _profile = profile;
        _access = access;
        _selectedIndex = visible.isEmpty ? 0 : visible.first;
        _isLoading = false;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loadError = error.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _logout() async {
    if (_isLoggingOut) return;

    setState(() {
      _isLoggingOut = true;
    });

    try {
      await _authService.signOut();

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginPage()),
        (route) => false,
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Abmeldung fehlgeschlagen: $error'),
          backgroundColor: Colors.red.shade800,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoggingOut = false;
        });
      }
    }
  }

  void _selectPage(int pageIndex) {
    final access = _access;

    if (access == null) return;

    final isVisible = _visiblePageIndexes(access).contains(pageIndex);

    if (!isVisible) return;

    setState(() {
      _selectedIndex = pageIndex;
    });
  }

  List<int> _visiblePageIndexes(AccessContext access) {
    final indexes = <int>[0];

    if (access.can('orders.read')) {
      indexes
        ..add(1)
        ..add(4);
    }

    if (access.can('tables.read')) {
      indexes.add(2);
    }

    if (access.can('products.read')) {
      indexes.add(3);
    }

    if (access.can('inventory.read')) {
      indexes.add(5);
    }

    if (access.can('employees.read')) {
      indexes.add(6);
    }

    if (access.can('settings.read')) {
      indexes.add(7);
    }

    indexes.sort();
    return indexes;
  }

  String _pageTitleFor(int index) {
    switch (index) {
      case 0:
        return 'Dashboard';
      case 1:
        return 'Bestellungen';
      case 2:
        return 'Tische';
      case 3:
        return 'Produkte';
      case 4:
        return 'Arbeitsplätze';
      case 5:
        return 'Lager';
      case 6:
        return 'Mitarbeiter';
      case 7:
        return 'Einstellungen';
      default:
        return 'LoungeOS';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final profile = _profile;
    final access = _access;

    if (_loadError != null || profile == null || access == null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Profil oder Berechtigungen konnten '
                  'nicht geladen werden:\n$_loadError',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () {
                    setState(() {
                      _isLoading = true;
                    });
                    _loadSessionContext();
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Erneut versuchen'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final email = profile.email;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;

        return Scaffold(
          appBar: isDesktop
              ? null
              : AppBar(
                  title: Text(_pageTitleFor(_selectedIndex)),
                  actions: [
                    _LogoutButton(isLoading: _isLoggingOut, onPressed: _logout),
                  ],
                ),
          drawer: isDesktop
              ? null
              : LoungeMobileDrawer(
                  selectedPageIndex: _selectedIndex,
                  email: email,
                  access: access,
                  onSelected: (pageIndex) {
                    Navigator.of(context).pop();
                    _selectPage(pageIndex);
                  },
                ),
          body: Row(
            children: [
              if (isDesktop)
                LoungeSidebar(
                  selectedIndex: _selectedIndex,
                  access: access,
                  onDestinationSelected: _selectPage,
                ),
              Expanded(
                child: Column(
                  children: [
                    if (isDesktop)
                      _DesktopHeader(
                        pageTitle: _pageTitleFor(_selectedIndex),
                        email: email,
                        isLoggingOut: _isLoggingOut,
                        onLogout: _logout,
                      ),
                    Expanded(child: _buildSelectedPage(profile, access)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSelectedPage(UserProfile profile, AccessContext access) {
    switch (_selectedIndex) {
      case 0:
        return access.can('reports.read')
            ? _DashboardContent(email: profile.email)
            : _EmployeeStartPage(profile: profile);

      case 1:
        return access.can('orders.read')
            ? const _PlaceholderPage(
                icon: Icons.receipt_long,
                title: 'Bestellungen',
                description:
                    'Hier erscheinen später offene '
                    'und abgeschlossene Bestellungen.',
              )
            : const _AccessDeniedPage();

      case 2:
        return access.can('tables.read')
            ? TablesPage(canWrite: access.can('tables.write'))
            : const _AccessDeniedPage();

      case 3:
        return access.can('products.read')
            ? ProductsPage(canWrite: access.can('products.write'))
            : const _AccessDeniedPage();

      case 4:
        return access.can('orders.read')
            ? const WorkstationStoreSelectorPage()
            : const _AccessDeniedPage();

      case 5:
        return access.can('inventory.read')
            ? _InventoryPlaceholder(canWrite: access.can('inventory.write'))
            : const _AccessDeniedPage();

      case 6:
        return access.can('employees.read')
            ? const EmployeesPage()
            : const _AccessDeniedPage();

      case 7:
        return access.can('settings.read')
            ? SettingsPage(access: access)
            : const _AccessDeniedPage();

      default:
        return const _AccessDeniedPage();
    }
  }
}

class _InventoryPlaceholder extends StatelessWidget {
  const _InventoryPlaceholder({required this.canWrite});

  final bool canWrite;

  @override
  Widget build(BuildContext context) {
    return _PlaceholderPage(
      icon: Icons.inventory_2,
      title: 'Lager',
      description: canWrite
          ? 'Du kannst Bestände, Lieferungen '
                'und Mindestmengen verwalten.'
          : 'Du kannst Bestände ansehen, '
                'aber nicht verändern.',
    );
  }
}

class _EmployeeStartPage extends StatelessWidget {
  const _EmployeeStartPage({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final displayName = profile.fullName.isNotEmpty
        ? profile.fullName
        : profile.email;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Willkommen, $displayName',
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Hier findest du deine persönlichen '
            'Arbeitsbereiche.',
            style: TextStyle(color: Colors.white60),
          ),
          const SizedBox(height: 32),
          const Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              _EmployeeActionCard(
                icon: Icons.add_shopping_cart,
                title: 'Neue Bestellung',
                description:
                    'Bestellung für einen Tisch '
                    'aufnehmen',
              ),
              _EmployeeActionCard(
                icon: Icons.access_time,
                title: 'Meine Stunden',
                description: 'Eigene Arbeitszeiten einsehen',
              ),
              _EmployeeActionCard(
                icon: Icons.calendar_month,
                title: 'Meine Schichten',
                description:
                    'Verfügbarkeit und Schichten '
                    'eintragen',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmployeeActionCard extends StatelessWidget {
  const _EmployeeActionCard({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 300,
      child: Card(
        color: const Color(0xFF1D1D1D),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: const Color(0xFFD4AF37), size: 34),
              const SizedBox(height: 18),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(description, style: const TextStyle(color: Colors.white60)),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccessDeniedPage extends StatelessWidget {
  const _AccessDeniedPage();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_outline, size: 72, color: Color(0xFFD4AF37)),
            SizedBox(height: 20),
            Text(
              'Kein Zugriff',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 12),
            Text(
              'Dieser Bereich ist nur für '
              'berechtigte Benutzer verfügbar.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _DesktopHeader extends StatelessWidget {
  const _DesktopHeader({
    required this.pageTitle,
    required this.email,
    required this.isLoggingOut,
    required this.onLogout,
  });

  final String pageTitle;
  final String email;
  final bool isLoggingOut;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 76,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      decoration: const BoxDecoration(
        color: Color(0xFF161616),
        border: Border(bottom: BorderSide(color: Color(0xFF2A2A2A))),
      ),
      child: Row(
        children: [
          Text(
            pageTitle,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const Spacer(),
          const CircleAvatar(
            backgroundColor: Color(0xFFD4AF37),
            foregroundColor: Colors.black,
            child: Icon(Icons.person),
          ),
          const SizedBox(width: 12),
          Text(email, style: const TextStyle(color: Colors.white70)),
          const SizedBox(width: 12),
          _LogoutButton(isLoading: isLoggingOut, onPressed: onLogout),
        ],
      ),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({required this.email});

  final String email;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;

    final columns = width >= 1300
        ? 4
        : width >= 760
        ? 2
        : 1;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Align(
        alignment: Alignment.topLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Willkommen zurück!',
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              email,
              style: const TextStyle(color: Colors.white60, fontSize: 15),
            ),
            const SizedBox(height: 32),
            GridView.count(
              crossAxisCount: columns,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 18,
              crossAxisSpacing: 18,
              childAspectRatio: columns == 1 ? 2.7 : 1.7,
              children: const [
                _DashboardCard(
                  title: 'Offene Bestellungen',
                  value: '17',
                  icon: Icons.receipt_long,
                  description: '5 davon in Bearbeitung',
                ),
                _DashboardCard(
                  title: 'Offene Getränke',
                  value: '6',
                  icon: Icons.local_bar,
                  description: 'Warten auf Fertigstellung',
                ),
                _DashboardCard(
                  title: 'Offene Shishas',
                  value: '4',
                  icon: Icons.smoking_rooms,
                  description: '2 davon in Bearbeitung',
                ),
                _DashboardCard(
                  title: 'Niedrige Bestände',
                  value: '3',
                  icon: Icons.inventory_2,
                  description: 'Produkte müssen geprüft werden',
                ),
              ],
            ),
            const SizedBox(height: 34),
            const Text(
              'Schnellzugriff',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 18),
            const Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                _QuickAction(
                  icon: Icons.add_shopping_cart,
                  label: 'Neue Bestellung',
                ),
                _QuickAction(
                  icon: Icons.add_box_outlined,
                  label: 'Lieferung eintragen',
                ),
                _QuickAction(icon: Icons.access_time, label: 'Arbeitszeiten'),
                _QuickAction(
                  icon: Icons.calendar_month,
                  label: 'Schichtplanung',
                ),
              ],
            ),
            const SizedBox(height: 34),
            const _ActivityPanel(),
          ],
        ),
      ),
    );
  }
}

class _DashboardCard extends StatelessWidget {
  const _DashboardCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.description,
  });

  final String title;
  final String value;
  final IconData icon;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFF1D1D1D),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFF303030)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: const Color(0xFFD4AF37), size: 28),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$label wird später verbunden.')),
        );
      },
      icon: Icon(icon),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        side: const BorderSide(color: Color(0xFFD4AF37)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      ),
    );
  }
}

class _ActivityPanel extends StatelessWidget {
  const _ActivityPanel();

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFF1D1D1D),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFF303030)),
      ),
      child: const Padding(
        padding: EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Letzte Aktivitäten',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 18),
            _ActivityRow(
              icon: Icons.receipt_long,
              title: 'Bestellung für Tisch 12 aufgenommen',
              time: 'vor 2 Minuten',
            ),
            Divider(height: 28),
            _ActivityRow(
              icon: Icons.local_bar,
              title: 'Getränke für Tisch 4 fertiggestellt',
              time: 'vor 6 Minuten',
            ),
            Divider(height: 28),
            _ActivityRow(
              icon: Icons.inventory_2,
              title: 'Red-Bull-Bestand wurde geändert',
              time: 'vor 18 Minuten',
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({
    required this.icon,
    required this.title,
    required this.time,
  });

  final IconData icon;
  final String title;
  final String time;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFFD4AF37)),
        const SizedBox(width: 14),
        Expanded(child: Text(title)),
        const SizedBox(width: 12),
        Text(time, style: const TextStyle(color: Colors.white54, fontSize: 12)),
      ],
    );
  }
}

class _PlaceholderPage extends StatelessWidget {
  const _PlaceholderPage({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 72, color: const Color(0xFFD4AF37)),
            const SizedBox(height: 20),
            Text(
              title,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white60),
            ),
          ],
        ),
      ),
    );
  }
}

class _LogoutButton extends StatelessWidget {
  const _LogoutButton({required this.isLoading, required this.onPressed});

  final bool isLoading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Abmelden',
      onPressed: isLoading ? null : onPressed,
      icon: isLoading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.logout),
    );
  }
}
