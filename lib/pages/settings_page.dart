import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/access_context.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({required this.access, super.key});

  final AccessContext access;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  int _selectedSection = 0;

  @override
  Widget build(BuildContext context) {
    final sections = <_SettingsSection>[
      _SettingsSection(
        label: 'Stores',
        icon: Icons.storefront_outlined,
        page: _StoresSettingsTab(access: widget.access),
      ),
      _SettingsSection(
        label: 'Rollen',
        icon: Icons.admin_panel_settings_outlined,
        page: _RolesSettingsTab(access: widget.access),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 800;

        if (compact) {
          return Column(
            children: [
              Material(
                color: const Color(0xFF181818),
                child: SizedBox(
                  height: 58,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    scrollDirection: Axis.horizontal,
                    itemCount: sections.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final section = sections[index];
                      final selected = index == _selectedSection;

                      return ChoiceChip(
                        selected: selected,
                        avatar: Icon(section.icon, size: 18),
                        label: Text(section.label),
                        onSelected: (_) {
                          setState(() {
                            _selectedSection = index;
                          });
                        },
                      );
                    },
                  ),
                ),
              ),
              Expanded(child: sections[_selectedSection].page),
            ],
          );
        }

        return Row(
          children: [
            SizedBox(
              width: 240,
              child: Material(
                color: const Color(0xFF181818),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(12, 10, 12, 18),
                      child: Text(
                        'Einstellungen',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    for (var index = 0; index < sections.length; index++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: ListTile(
                          selected: index == _selectedSection,
                          selectedColor: const Color(0xFFD4AF37),
                          selectedTileColor: const Color(
                            0xFFD4AF37,
                          ).withValues(alpha: 0.08),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          leading: Icon(sections[index].icon),
                          title: Text(sections[index].label),
                          onTap: () {
                            setState(() {
                              _selectedSection = index;
                            });
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(child: sections[_selectedSection].page),
          ],
        );
      },
    );
  }
}

class _SettingsSection {
  const _SettingsSection({
    required this.label,
    required this.icon,
    required this.page,
  });

  final String label;
  final IconData icon;
  final Widget page;
}

// ---------------------------------------------------------------------------
// STORES
// ---------------------------------------------------------------------------

class _StoresSettingsTab extends StatefulWidget {
  const _StoresSettingsTab({required this.access});

  final AccessContext access;

  @override
  State<_StoresSettingsTab> createState() => _StoresSettingsTabState();
}

class _StoresSettingsTabState extends State<_StoresSettingsTab> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _stores = [];
  bool _loading = true;
  bool _actionRunning = false;
  String _searchQuery = '';

  bool get _canRead => widget.access.can('stores.read');

  bool get _canWrite => widget.access.can('stores.write');

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _loadStores();
  }

  @override
  void dispose() {
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final value = _searchController.text.trim().toLowerCase();

    if (value == _searchQuery) return;

    setState(() {
      _searchQuery = value;
    });
  }

  List<Map<String, dynamic>> get _filteredStores {
    if (_searchQuery.isEmpty) {
      return _stores;
    }

    return _stores
        .where((store) {
          final name = (store['name'] as String? ?? '').toLowerCase();
          final status = store['is_active'] == true ? 'aktiv' : 'inaktiv';

          return name.contains(_searchQuery) || status.contains(_searchQuery);
        })
        .toList(growable: false);
  }

  Future<void> _loadStores() async {
    if (!_canRead) {
      if (!mounted) return;

      setState(() {
        _stores = [];
        _loading = false;
      });
      return;
    }

    try {
      final response = await _supabase
          .from('stores')
          .select('id, name, is_active, created_at, updated_at')
          .order('name');

      if (!mounted) return;

      setState(() {
        _stores = List<Map<String, dynamic>>.from(response);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loading = false;
      });

      _showMessage(
        'Stores konnten nicht geladen werden: $error',
        isError: true,
      );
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

  String _functionErrorMessage(FunctionException error, String fallback) {
    final details = error.details;

    if (details is Map && details['error'] != null) {
      return details['error'].toString();
    }

    final reasonPhrase = error.reasonPhrase;
    if (reasonPhrase != null && reasonPhrase.trim().isNotEmpty) {
      return reasonPhrase;
    }

    return fallback;
  }

  Future<void> _showCreateStoreDialog() async {
    if (!_canWrite || _actionRunning) return;

    final name = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return const _StoreNameDialog(
          title: 'Neuen Store anlegen',
          submitLabel: 'Store anlegen',
        );
      },
    );

    if (name == null || !mounted) return;

    await _runStoreAction(
      action: 'create',
      body: {'name': name},
      successMessage: '$name wurde angelegt.',
    );
  }

  Future<void> _showEditStoreDialog(Map<String, dynamic> store) async {
    if (!_canWrite || _actionRunning) return;

    final storeId = store['id'] as String? ?? '';
    final currentName = store['name'] as String? ?? '';

    if (storeId.isEmpty) {
      _showMessage('Die Store-ID fehlt.', isError: true);
      return;
    }

    final newName = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return _StoreNameDialog(
          title: 'Store bearbeiten',
          submitLabel: 'Speichern',
          initialName: currentName,
        );
      },
    );

    if (newName == null || !mounted || newName == currentName) {
      return;
    }

    await _runStoreAction(
      action: 'update',
      body: {'store_id': storeId, 'name': newName},
      successMessage: '$currentName wurde aktualisiert.',
    );
  }

  Future<void> _toggleStoreStatus(Map<String, dynamic> store) async {
    if (!_canWrite || _actionRunning) return;

    final storeId = store['id'] as String? ?? '';
    final name = store['name'] as String? ?? 'Store';
    final isActive = store['is_active'] == true;
    final nextIsActive = !isActive;

    if (storeId.isEmpty) {
      _showMessage('Die Store-ID fehlt.', isError: true);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            nextIsActive ? 'Store aktivieren?' : 'Store deaktivieren?',
          ),
          content: Text(
            nextIsActive
                ? '$name wird wieder verfügbar.'
                : '$name wird als inaktiv markiert. '
                      'Bestehende Zuordnungen bleiben erhalten.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('Abbrechen'),
            ),
            FilledButton(
              style: nextIsActive
                  ? null
                  : FilledButton.styleFrom(
                      backgroundColor: Colors.orange.shade800,
                      foregroundColor: Colors.white,
                    ),
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              child: Text(nextIsActive ? 'Aktivieren' : 'Deaktivieren'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    await _runStoreAction(
      action: 'set-active',
      body: {'store_id': storeId, 'is_active': nextIsActive},
      successMessage: nextIsActive
          ? '$name wurde aktiviert.'
          : '$name wurde deaktiviert.',
    );
  }

  Future<void> _deleteStore(Map<String, dynamic> store) async {
    if (!_canWrite || _actionRunning) return;

    final storeId = store['id'] as String? ?? '';
    final name = store['name'] as String? ?? 'Store';

    if (storeId.isEmpty) {
      _showMessage('Die Store-ID fehlt.', isError: true);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Store endgültig löschen?'),
          content: Text(
            '$name wird dauerhaft gelöscht.\n\n'
            'Der Store darf keine zugeordneten '
            'Mitarbeiter mehr besitzen.',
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
              child: const Text('Endgültig löschen'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    await _runStoreAction(
      action: 'delete',
      body: {'store_id': storeId},
      successMessage: '$name wurde endgültig gelöscht.',
    );
  }

  Future<void> _runStoreAction({
    required String action,
    required Map<String, dynamic> body,
    required String successMessage,
  }) async {
    if (_actionRunning) return;

    setState(() {
      _actionRunning = true;
    });

    try {
      final response = await _supabase.functions.invoke(
        'manage-store',
        body: {'action': action, ...body},
      );

      if (response.status < 200 || response.status >= 300) {
        final data = response.data;

        throw Exception(
          data is Map && data['error'] != null
              ? data['error'].toString()
              : 'Store-Aktion konnte nicht '
                    'ausgeführt werden.',
        );
      }

      _showMessage(successMessage);
      await _loadStores();
    } on FunctionException catch (error) {
      _showMessage(
        _functionErrorMessage(
          error,
          'Store-Aktion konnte nicht '
          'ausgeführt werden.',
        ),
        isError: true,
      );
    } catch (error) {
      _showMessage('Fehler: $error', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _actionRunning = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (!_canRead) {
      return const _SettingsAccessDenied(
        message: 'Du hast keine Berechtigung, Stores anzuzeigen.',
      );
    }

    final stores = _filteredStores;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: _canWrite
          ? FloatingActionButton.extended(
              backgroundColor: const Color(0xFFD4AF37),
              foregroundColor: Colors.black,
              onPressed: _actionRunning ? null : _showCreateStoreDialog,
              icon: const Icon(Icons.add_business_outlined),
              label: const Text('Neuer Store'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _loadStores,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 100),
          children: [
            _SettingsHeader(
              title: 'Stores',
              subtitle:
                  '${_stores.length} Standorte · '
                  '${_canWrite ? 'Verwaltung' : 'Nur Lesen'}',
              controller: _searchController,
              searchHint: 'Store suchen',
            ),
            const SizedBox(height: 22),
            if (!_canWrite)
              const Padding(
                padding: EdgeInsets.only(bottom: 18),
                child: _InfoCard(
                  icon: Icons.visibility_outlined,
                  message:
                      'Du darfst Stores ansehen, '
                      'aber nicht verändern.',
                ),
              ),
            if (_stores.isEmpty)
              const _EmptyState(
                icon: Icons.storefront_outlined,
                message: 'Noch keine Stores vorhanden.',
              )
            else if (stores.isEmpty)
              const _InfoCard(
                icon: Icons.search_off,
                message: 'Keine Stores passen zu deiner Suche.',
              )
            else
              ...stores.map(
                (store) => Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _StoreCard(
                    store: store,
                    canWrite: _canWrite,
                    actionRunning: _actionRunning,
                    onEdit: () {
                      _showEditStoreDialog(store);
                    },
                    onToggleActive: () {
                      _toggleStoreStatus(store);
                    },
                    onDelete: () {
                      _deleteStore(store);
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// ROLES + PERMISSIONS
// ---------------------------------------------------------------------------

class _RolesSettingsTab extends StatefulWidget {
  const _RolesSettingsTab({required this.access});

  final AccessContext access;

  @override
  State<_RolesSettingsTab> createState() => _RolesSettingsTabState();
}

class _RolesSettingsTabState extends State<_RolesSettingsTab> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _roles = [];
  List<Map<String, dynamic>> _permissions = [];
  List<Map<String, dynamic>> _rolePermissions = [];

  bool _loading = true;
  bool _actionRunning = false;
  String _searchQuery = '';

  bool get _canRead => widget.access.can('settings.read');

  bool get _canWrite => widget.access.can('settings.write');

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _loadRoleData();
  }

  @override
  void dispose() {
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final value = _searchController.text.trim().toLowerCase();

    if (value == _searchQuery) return;

    setState(() {
      _searchQuery = value;
    });
  }

  List<Map<String, dynamic>> get _filteredRoles {
    if (_searchQuery.isEmpty) {
      return _roles;
    }

    return _roles
        .where((role) {
          final name = (role['name'] as String? ?? '').toLowerCase();
          final description = (role['description'] as String? ?? '')
              .toLowerCase();
          final id = (role['id'] as String? ?? '').toLowerCase();

          return name.contains(_searchQuery) ||
              description.contains(_searchQuery) ||
              id.contains(_searchQuery);
        })
        .toList(growable: false);
  }

  Future<void> _loadRoleData() async {
    if (!_canRead) {
      if (!mounted) return;

      setState(() {
        _roles = [];
        _permissions = [];
        _rolePermissions = [];
        _loading = false;
      });
      return;
    }

    try {
      final results = await Future.wait<dynamic>([
        _supabase
            .from('app_roles')
            .select('id, name, description, is_system, created_at')
            .order('name'),
        _supabase
            .from('app_permissions')
            .select('id, name, description')
            .order('id'),
        _supabase.from('role_permissions').select('role_id, permission_id'),
      ]);

      if (!mounted) return;

      setState(() {
        _roles = List<Map<String, dynamic>>.from(results[0] as List);
        _permissions = List<Map<String, dynamic>>.from(results[1] as List);
        _rolePermissions = List<Map<String, dynamic>>.from(results[2] as List);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loading = false;
      });

      _showMessage(
        'Rollen konnten nicht geladen werden: $error',
        isError: true,
      );
    }
  }

  Set<String> _permissionIdsForRole(String roleId) {
    return _rolePermissions
        .where((row) => row['role_id'] == roleId)
        .map((row) => row['permission_id'] as String? ?? '')
        .where((id) => id.isNotEmpty)
        .toSet();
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

  String _functionErrorMessage(FunctionException error, String fallback) {
    final details = error.details;

    if (details is Map && details['error'] != null) {
      return details['error'].toString();
    }

    final reasonPhrase = error.reasonPhrase;
    if (reasonPhrase != null && reasonPhrase.trim().isNotEmpty) {
      return reasonPhrase;
    }

    return fallback;
  }

  Future<void> _showCreateRoleDialog() async {
    if (!_canWrite || _actionRunning) return;

    final result = await showDialog<_RoleEditorResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return _RoleEditorDialog(
          title: 'Neue Rolle',
          submitLabel: 'Rolle anlegen',
          permissions: _permissions,
          initialPermissionIds: const {},
        );
      },
    );

    if (result == null || !mounted) return;

    await _runRoleAction(
      action: 'create',
      body: {
        'role_id': result.roleId,
        'name': result.name,
        'description': result.description,
        'permission_ids': result.permissionIds.toList(),
      },
      successMessage: '${result.name} wurde angelegt.',
    );
  }

  Future<void> _showEditRoleDialog(Map<String, dynamic> role) async {
    if (!_canWrite || _actionRunning) return;

    final roleId = role['id'] as String? ?? '';
    final isSystem = role['is_system'] == true;

    if (roleId.isEmpty) {
      _showMessage('Die Rollen-ID fehlt.', isError: true);
      return;
    }

    final result = await showDialog<_RoleEditorResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return _RoleEditorDialog(
          title: 'Rolle bearbeiten',
          submitLabel: 'Speichern',
          permissions: _permissions,
          initialRoleId: roleId,
          initialName: role['name'] as String? ?? roleId,
          initialDescription: role['description'] as String? ?? '',
          initialPermissionIds: _permissionIdsForRole(roleId),
          lockRoleId: true,
          systemRole: isSystem,
        );
      },
    );

    if (result == null || !mounted) return;

    await _runRoleAction(
      action: 'update',
      body: {
        'role_id': roleId,
        'name': result.name,
        'description': result.description,
        'permission_ids': result.permissionIds.toList(),
      },
      successMessage: '${result.name} wurde aktualisiert.',
    );
  }

  Future<void> _duplicateRole(Map<String, dynamic> role) async {
    if (!_canWrite || _actionRunning) return;

    final sourceRoleId = role['id'] as String? ?? '';
    final sourceName = role['name'] as String? ?? sourceRoleId;

    final result = await showDialog<_RoleEditorResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return _RoleEditorDialog(
          title: 'Rolle duplizieren',
          submitLabel: 'Kopie anlegen',
          permissions: _permissions,
          initialName: '$sourceName Kopie',
          initialPermissionIds: _permissionIdsForRole(sourceRoleId),
        );
      },
    );

    if (result == null || !mounted) return;

    await _runRoleAction(
      action: 'create',
      body: {
        'role_id': result.roleId,
        'name': result.name,
        'description': result.description,
        'permission_ids': result.permissionIds.toList(),
      },
      successMessage: '${result.name} wurde angelegt.',
    );
  }

  Future<void> _deleteRole(Map<String, dynamic> role) async {
    if (!_canWrite || _actionRunning) return;

    final roleId = role['id'] as String? ?? '';
    final name = role['name'] as String? ?? roleId;
    final isSystem = role['is_system'] == true;

    if (isSystem) {
      _showMessage('Systemrollen können nicht gelöscht werden.', isError: true);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Rolle löschen?'),
          content: Text(
            '$name wird dauerhaft gelöscht.\n\n'
            'Die Rolle darf keinem Benutzer mehr '
            'zugewiesen sein.',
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

    await _runRoleAction(
      action: 'delete',
      body: {'role_id': roleId},
      successMessage: '$name wurde gelöscht.',
    );
  }

  Future<void> _runRoleAction({
    required String action,
    required Map<String, dynamic> body,
    required String successMessage,
  }) async {
    if (_actionRunning) return;

    setState(() {
      _actionRunning = true;
    });

    try {
      final response = await _supabase.functions.invoke(
        'manage-role',
        body: {'action': action, ...body},
      );

      if (response.status < 200 || response.status >= 300) {
        final data = response.data;

        throw Exception(
          data is Map && data['error'] != null
              ? data['error'].toString()
              : 'Rollen-Aktion konnte nicht '
                    'ausgeführt werden.',
        );
      }

      _showMessage(successMessage);
      await _loadRoleData();
    } on FunctionException catch (error) {
      _showMessage(
        _functionErrorMessage(
          error,
          'Rollen-Aktion konnte nicht '
          'ausgeführt werden.',
        ),
        isError: true,
      );
    } catch (error) {
      _showMessage('Fehler: $error', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _actionRunning = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (!_canRead) {
      return const _SettingsAccessDenied(
        message: 'Du hast keine Berechtigung, Rollen anzuzeigen.',
      );
    }

    final roles = _filteredRoles;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: _canWrite
          ? FloatingActionButton.extended(
              backgroundColor: const Color(0xFFD4AF37),
              foregroundColor: Colors.black,
              onPressed: _actionRunning ? null : _showCreateRoleDialog,
              icon: const Icon(Icons.add),
              label: const Text('Neue Rolle'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _loadRoleData,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 100),
          children: [
            _SettingsHeader(
              title: 'Rollen & Berechtigungen',
              subtitle:
                  '${_roles.length} Rollen · '
                  '${_permissions.length} Berechtigungen',
              controller: _searchController,
              searchHint: 'Rolle suchen',
            ),
            const SizedBox(height: 22),
            if (!_canWrite)
              const Padding(
                padding: EdgeInsets.only(bottom: 18),
                child: _InfoCard(
                  icon: Icons.visibility_outlined,
                  message:
                      'Du darfst Rollen ansehen, '
                      'aber nicht verändern.',
                ),
              ),
            if (_roles.isEmpty)
              const _EmptyState(
                icon: Icons.admin_panel_settings_outlined,
                message: 'Noch keine Rollen vorhanden.',
              )
            else if (roles.isEmpty)
              const _InfoCard(
                icon: Icons.search_off,
                message: 'Keine Rollen passen zu deiner Suche.',
              )
            else
              ...roles.map((role) {
                final roleId = role['id'] as String? ?? '';
                final permissionCount = _permissionIdsForRole(roleId).length;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _RoleCard(
                    role: role,
                    permissionCount: permissionCount,
                    canWrite: _canWrite,
                    actionRunning: _actionRunning,
                    onEdit: () {
                      _showEditRoleDialog(role);
                    },
                    onDuplicate: () {
                      _duplicateRole(role);
                    },
                    onDelete: () {
                      _deleteRole(role);
                    },
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// SHARED WIDGETS
// ---------------------------------------------------------------------------

class _SettingsHeader extends StatelessWidget {
  const _SettingsHeader({
    required this.title,
    required this.subtitle,
    required this.controller,
    required this.searchHint,
  });

  final String title;
  final String subtitle;
  final TextEditingController controller;
  final String searchHint;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 680;

        final titleBlock = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 5),
            Text(subtitle, style: const TextStyle(color: Colors.white60)),
          ],
        );

        final search = SizedBox(
          width: compact ? double.infinity : 340,
          child: TextField(
            controller: controller,
            decoration: InputDecoration(
              hintText: searchHint,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: controller.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Suche löschen',
                      onPressed: controller.clear,
                      icon: const Icon(Icons.close),
                    ),
              border: const OutlineInputBorder(),
            ),
          ),
        );

        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [titleBlock, const SizedBox(height: 18), search],
          );
        }

        return Row(children: [titleBlock, const Spacer(), search]);
      },
    );
  }
}

class _StoreCard extends StatelessWidget {
  const _StoreCard({
    required this.store,
    required this.canWrite,
    required this.actionRunning,
    required this.onEdit,
    required this.onToggleActive,
    required this.onDelete,
  });

  final Map<String, dynamic> store;
  final bool canWrite;
  final bool actionRunning;
  final VoidCallback onEdit;
  final VoidCallback onToggleActive;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final name = store['name'] as String? ?? 'Unbenannter Store';
    final isActive = store['is_active'] == true;
    final compact = MediaQuery.sizeOf(context).width < 600;

    final actions = !canWrite
        ? null
        : compact
        ? PopupMenuButton<String>(
            enabled: !actionRunning,
            tooltip: 'Aktionen',
            onSelected: (value) {
              switch (value) {
                case 'edit':
                  onEdit();
                  break;
                case 'status':
                  onToggleActive();
                  break;
                case 'delete':
                  onDelete();
                  break;
              }
            },
            itemBuilder: (_) {
              return [
                const PopupMenuItem(
                  value: 'edit',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.edit_outlined),
                    title: Text('Bearbeiten'),
                  ),
                ),
                PopupMenuItem(
                  value: 'status',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      isActive
                          ? Icons.pause_circle_outline
                          : Icons.play_circle_outline,
                    ),
                    title: Text(isActive ? 'Deaktivieren' : 'Aktivieren'),
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.delete_forever_outlined,
                      color: Colors.redAccent,
                    ),
                    title: Text('Endgültig löschen'),
                  ),
                ),
              ];
            },
          )
        : Wrap(
            spacing: 4,
            children: [
              IconButton(
                tooltip: 'Store bearbeiten',
                onPressed: actionRunning ? null : onEdit,
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: isActive ? 'Store deaktivieren' : 'Store aktivieren',
                onPressed: actionRunning ? null : onToggleActive,
                icon: Icon(
                  isActive
                      ? Icons.pause_circle_outline
                      : Icons.play_circle_outline,
                  color: isActive ? Colors.orangeAccent : Colors.greenAccent,
                ),
              ),
              IconButton(
                tooltip: 'Store endgültig löschen',
                onPressed: actionRunning ? null : onDelete,
                icon: const Icon(
                  Icons.delete_forever_outlined,
                  color: Colors.redAccent,
                ),
              ),
            ],
          );

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 25,
              backgroundColor: const Color(0xFFD4AF37).withValues(alpha: 0.14),
              foregroundColor: const Color(0xFFD4AF37),
              child: const Icon(Icons.storefront_outlined),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Chip(
                    avatar: Icon(
                      isActive
                          ? Icons.check_circle_outline
                          : Icons.block_outlined,
                      size: 17,
                      color: isActive ? Colors.greenAccent : Colors.white54,
                    ),
                    label: Text(isActive ? 'Aktiv' : 'Inaktiv'),
                    backgroundColor: const Color(0xFF242424),
                    side: BorderSide(
                      color: isActive
                          ? Colors.green.shade700
                          : const Color(0xFF3A3A3A),
                    ),
                  ),
                ],
              ),
            ),
            if (actions != null) ...[const SizedBox(width: 12), actions],
          ],
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.role,
    required this.permissionCount,
    required this.canWrite,
    required this.actionRunning,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  final Map<String, dynamic> role;
  final int permissionCount;
  final bool canWrite;
  final bool actionRunning;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final roleId = role['id'] as String? ?? '';
    final name = role['name'] as String? ?? roleId;
    final description = role['description'] as String? ?? '';
    final isSystem = role['is_system'] == true;
    final compact = MediaQuery.sizeOf(context).width < 600;

    final actions = !canWrite
        ? null
        : compact
        ? PopupMenuButton<String>(
            enabled: !actionRunning,
            tooltip: 'Aktionen',
            onSelected: (value) {
              switch (value) {
                case 'edit':
                  onEdit();
                  break;
                case 'duplicate':
                  onDuplicate();
                  break;
                case 'delete':
                  onDelete();
                  break;
              }
            },
            itemBuilder: (_) {
              return [
                const PopupMenuItem(
                  value: 'edit',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.edit_outlined),
                    title: Text('Bearbeiten'),
                  ),
                ),
                const PopupMenuItem(
                  value: 'duplicate',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.copy_outlined),
                    title: Text('Duplizieren'),
                  ),
                ),
                if (!isSystem)
                  const PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.delete_outline,
                        color: Colors.redAccent,
                      ),
                      title: Text('Löschen'),
                    ),
                  ),
              ];
            },
          )
        : Wrap(
            spacing: 4,
            children: [
              IconButton(
                tooltip: 'Rolle bearbeiten',
                onPressed: actionRunning ? null : onEdit,
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Rolle duplizieren',
                onPressed: actionRunning ? null : onDuplicate,
                icon: const Icon(Icons.copy_outlined),
              ),
              if (!isSystem)
                IconButton(
                  tooltip: 'Rolle löschen',
                  onPressed: actionRunning ? null : onDelete,
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.redAccent,
                  ),
                ),
            ],
          );

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 25,
              backgroundColor: const Color(0xFFD4AF37).withValues(alpha: 0.14),
              foregroundColor: const Color(0xFFD4AF37),
              child: Icon(
                isSystem ? Icons.verified_user_outlined : Icons.badge_outlined,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: const TextStyle(color: Colors.white60),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Chip(
                        avatar: const Icon(Icons.key_outlined, size: 17),
                        label: Text(
                          '$permissionCount '
                          'Berechtigungen',
                        ),
                      ),
                      if (isSystem)
                        const Chip(
                          avatar: Icon(Icons.lock_outline, size: 17),
                          label: Text('Systemrolle'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (actions != null) ...[const SizedBox(width: 12), actions],
          ],
        ),
      ),
    );
  }
}

class _StoreNameDialog extends StatefulWidget {
  const _StoreNameDialog({
    required this.title,
    required this.submitLabel,
    this.initialName = '',
  });

  final String title;
  final String submitLabel;
  final String initialName;

  @override
  State<_StoreNameDialog> createState() => _StoreNameDialogState();
}

class _StoreNameDialogState extends State<_StoreNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();

    if (name.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Der Store-Name muss mindestens '
            '2 Zeichen haben.',
          ),
        ),
      );
      return;
    }

    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        child: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          decoration: const InputDecoration(
            labelText: 'Store-Name',
            prefixIcon: Icon(Icons.storefront_outlined),
            border: OutlineInputBorder(),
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

class _RoleEditorDialog extends StatefulWidget {
  const _RoleEditorDialog({
    required this.title,
    required this.submitLabel,
    required this.permissions,
    required this.initialPermissionIds,
    this.initialRoleId = '',
    this.initialName = '',
    this.initialDescription = '',
    this.lockRoleId = false,
    this.systemRole = false,
  });

  final String title;
  final String submitLabel;
  final List<Map<String, dynamic>> permissions;
  final Set<String> initialPermissionIds;
  final String initialRoleId;
  final String initialName;
  final String initialDescription;
  final bool lockRoleId;
  final bool systemRole;

  @override
  State<_RoleEditorDialog> createState() => _RoleEditorDialogState();
}

class _RoleEditorDialogState extends State<_RoleEditorDialog> {
  late final TextEditingController _idController;
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late Set<String> _selectedPermissionIds;

  @override
  void initState() {
    super.initState();

    _idController = TextEditingController(text: widget.initialRoleId);
    _nameController = TextEditingController(text: widget.initialName);
    _descriptionController = TextEditingController(
      text: widget.initialDescription,
    );
    _selectedPermissionIds = Set<String>.from(widget.initialPermissionIds);
  }

  @override
  void dispose() {
    _idController.dispose();
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Map<String, List<Map<String, dynamic>>> get _groupedPermissions {
    final groups = <String, List<Map<String, dynamic>>>{};

    for (final permission in widget.permissions) {
      final id = permission['id'] as String? ?? '';
      final module = id.contains('.') ? id.split('.').first : 'other';

      groups.putIfAbsent(module, () => []);
      groups[module]!.add(permission);
    }

    return groups;
  }

  String _moduleLabel(String module) {
    return switch (module) {
      'employees' => 'Mitarbeiter',
      'inventory' => 'Lager',
      'orders' => 'Bestellungen',
      'reports' => 'Kennzahlen',
      'settings' => 'Einstellungen',
      'shifts' => 'Schichten',
      'stores' => 'Stores',
      'tables' => 'Tische',
      _ => module,
    };
  }

  String _normalizeRoleId(String value) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }

  void _submit() {
    final roleId = _normalizeRoleId(_idController.text);
    final name = _nameController.text.trim();
    final description = _descriptionController.text.trim();

    if (roleId.length < 2) {
      _showMessage(
        'Die technische Rollen-ID muss mindestens '
        '2 Zeichen haben.',
      );
      return;
    }

    if (name.length < 2) {
      _showMessage(
        'Der Rollenname muss mindestens '
        '2 Zeichen haben.',
      );
      return;
    }

    Navigator.of(context).pop(
      _RoleEditorResult(
        roleId: roleId,
        name: name,
        description: description,
        permissionIds: _selectedPermissionIds,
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
    final groups = _groupedPermissions;

    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 620,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _idController,
                enabled: !widget.lockRoleId,
                decoration: InputDecoration(
                  labelText: 'Technische Rollen-ID',
                  helperText: widget.lockRoleId
                      ? 'Die Rollen-ID kann später '
                            'nicht geändert werden.'
                      : 'Zum Beispiel: bar_manager',
                  prefixIcon: const Icon(Icons.code_outlined),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Anzeigename',
                  prefixIcon: Icon(Icons.badge_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _descriptionController,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Beschreibung',
                  prefixIcon: Icon(Icons.notes_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Berechtigungen',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _selectedPermissionIds = widget.permissions
                            .map((permission) => permission['id'] as String)
                            .toSet();
                      });
                    },
                    child: const Text('Alle auswählen'),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _selectedPermissionIds.clear();
                      });
                    },
                    child: const Text('Alle entfernen'),
                  ),
                ],
              ),
              if (widget.systemRole)
                const Padding(
                  padding: EdgeInsets.only(top: 8, bottom: 12),
                  child: _InfoCard(
                    icon: Icons.lock_outline,
                    message:
                        'Dies ist eine geschützte '
                        'Systemrolle. Name und Rechte '
                        'können bearbeitet werden, '
                        'die Rolle kann aber nicht '
                        'gelöscht werden.',
                  ),
                ),
              for (final entry in groups.entries)
                _PermissionGroup(
                  title: _moduleLabel(entry.key),
                  permissions: entry.value,
                  selectedPermissionIds: _selectedPermissionIds,
                  onChanged: (permissionId, selected) {
                    setState(() {
                      if (selected) {
                        _selectedPermissionIds.add(permissionId);
                      } else {
                        _selectedPermissionIds.remove(permissionId);
                      }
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

class _PermissionGroup extends StatelessWidget {
  const _PermissionGroup({
    required this.title,
    required this.permissions,
    required this.selectedPermissionIds,
    required this.onChanged,
  });

  final String title;
  final List<Map<String, dynamic>> permissions;
  final Set<String> selectedPermissionIds;
  final void Function(String permissionId, bool selected) onChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            for (final permission in permissions)
              CheckboxListTile(
                value: selectedPermissionIds.contains(permission['id']),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  permission['name'] as String? ?? permission['id'] as String,
                ),
                subtitle: Text(
                  permission['description'] as String? ??
                      permission['id'] as String,
                ),
                onChanged: (value) {
                  onChanged(permission['id'] as String, value == true);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _RoleEditorResult {
  const _RoleEditorResult({
    required this.roleId,
    required this.name,
    required this.description,
    required this.permissionIds,
  });

  final String roleId;
  final String name;
  final String description;
  final Set<String> permissionIds;
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFF1D1D1D),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Icon(icon, color: const Color(0xFFD4AF37)),
            const SizedBox(width: 14),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 80),
      child: Center(
        child: Column(
          children: [
            Icon(icon, size: 72, color: const Color(0xFFD4AF37)),
            const SizedBox(height: 20),
            Text(message, style: const TextStyle(fontSize: 20)),
          ],
        ),
      ),
    );
  }
}

class _SettingsAccessDenied extends StatelessWidget {
  const _SettingsAccessDenied({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline, size: 72, color: Color(0xFFD4AF37)),
            const SizedBox(height: 20),
            const Text(
              'Kein Zugriff',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
