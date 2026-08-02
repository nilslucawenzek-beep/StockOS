import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class EmployeesPage extends StatefulWidget {
  const EmployeesPage({super.key});

  @override
  State<EmployeesPage> createState() => _EmployeesPageState();
}

class _EmployeesPageState extends State<EmployeesPage> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _employees = [];
  List<Map<String, dynamic>> _roles = [];
  List<Map<String, dynamic>> _stores = [];

  bool _loading = true;
  bool _isAdmin = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _loadPageData();
  }

  @override
  void dispose() {
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();

    super.dispose();
  }

  void _onSearchChanged() {
    final nextQuery = _searchController.text.trim().toLowerCase();

    if (nextQuery == _searchQuery) return;

    setState(() {
      _searchQuery = nextQuery;
    });
  }

  Future<void> _loadPageData() async {
    try {
      final currentUser = _supabase.auth.currentUser;

      if (currentUser == null) {
        throw const AuthException('Kein Benutzer angemeldet.');
      }

      final results = await Future.wait<dynamic>([
        _supabase
            .from('profiles')
            .select('role')
            .eq('id', currentUser.id)
            .single(),
        _supabase
            .from('profiles')
            .select('id, email, full_name, role, default_store_id, created_at')
            .order('created_at'),
        _supabase
            .from('app_roles')
            .select('id, name, description')
            .order('name'),
        _supabase
            .from('stores')
            .select('id, name, is_active')
            .eq('is_active', true)
            .order('name'),
      ]);

      if (!mounted) return;

      setState(() {
        final currentProfile = Map<String, dynamic>.from(results[0] as Map);

        _isAdmin = currentProfile['role'] == 'admin';
        _employees = List<Map<String, dynamic>>.from(results[1] as List);
        _roles = List<Map<String, dynamic>>.from(results[2] as List);
        _stores = List<Map<String, dynamic>>.from(results[3] as List);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loading = false;
      });

      _showMessage(
        'Mitarbeiterdaten konnten nicht geladen werden: $error',
        isError: true,
      );
    }
  }

  List<Map<String, dynamic>> get _filteredEmployees {
    if (_searchQuery.isEmpty) {
      return _employees;
    }

    return _employees
        .where((employee) {
          final fullName = (employee['full_name'] as String? ?? '')
              .toLowerCase();
          final email = (employee['email'] as String? ?? '').toLowerCase();
          final role = _roleLabel(
            employee['role'] as String? ?? 'employee',
          ).toLowerCase();
          final store = _storeLabel(
            employee['default_store_id'] as String?,
          ).toLowerCase();

          return fullName.contains(_searchQuery) ||
              email.contains(_searchQuery) ||
              role.contains(_searchQuery) ||
              store.contains(_searchQuery);
        })
        .toList(growable: false);
  }

  String _roleLabel(String roleId) {
    for (final role in _roles) {
      if (role['id'] == roleId) {
        return role['name'] as String? ?? roleId;
      }
    }

    return switch (roleId) {
      'admin' => 'Admin',
      'store_manager' => 'Store Manager',
      'employee' => 'Mitarbeiter',
      _ => roleId,
    };
  }

  String _storeLabel(String? storeId) {
    if (storeId == null || storeId.isEmpty) {
      return 'Alle Stores';
    }

    for (final store in _stores) {
      if (store['id'] == storeId) {
        return store['name'] as String? ?? 'Unbekannter Store';
      }
    }

    return 'Unbekannter Store';
  }

  bool _isGlobalRole(String roleId) {
    return roleId == 'admin';
  }

  String? _defaultRoleId() {
    if (_roles.any((role) => role['id'] == 'employee')) {
      return 'employee';
    }

    return _roles.isEmpty ? null : _roles.first['id'] as String?;
  }

  String? _defaultStoreId() {
    return _stores.isEmpty ? null : _stores.first['id'] as String?;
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

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final employees = _filteredEmployees;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: !_isAdmin
          ? null
          : FloatingActionButton.extended(
              backgroundColor: const Color(0xFFD4AF37),
              foregroundColor: Colors.black,
              onPressed: _roles.isEmpty ? null : _showAddEmployeeDialog,
              icon: const Icon(Icons.person_add),
              label: const Text('Mitarbeiter'),
            ),
      body: RefreshIndicator(
        onRefresh: _loadPageData,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 100),
          children: [
            _EmployeesHeader(
              controller: _searchController,
              employeeCount: _employees.length,
            ),
            const SizedBox(height: 20),
            if (_roles.isEmpty)
              _InfoCard(
                icon: Icons.warning_amber_rounded,
                message:
                    'Es wurden keine Rollen gefunden. Prüfe die Tabelle app_roles.',
                isError: true,
              ),
            if (_roles.isNotEmpty && _stores.isEmpty)
              const _InfoCard(
                icon: Icons.store_mall_directory_outlined,
                message:
                    'Es wurden keine aktiven Stores gefunden. Store-Rollen können derzeit nicht vergeben werden.',
                isError: true,
              ),
            if (_employees.isEmpty)
              const _EmptyEmployeesState()
            else if (employees.isEmpty)
              const _InfoCard(
                icon: Icons.search_off,
                message: 'Keine Mitarbeiter passen zu deiner Suche.',
              )
            else
              ...employees.map(
                (employee) => Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _EmployeeCard(
                    employee: employee,
                    roleLabel: _roleLabel(
                      employee['role'] as String? ?? 'employee',
                    ),
                    storeLabel: _storeLabel(
                      employee['default_store_id'] as String?,
                    ),
                    canManage: _isAdmin,
                    onEdit: () {
                      _showEditEmployeeDialog(employee);
                    },
                    onDelete: () {
                      _deleteEmployee(employee);
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddEmployeeDialog() async {
    if (!_isAdmin) {
      _showMessage(
        'Nur Administratoren dürfen '
        'Mitarbeiter anlegen.',
        isError: true,
      );
      return;
    }

    final defaultRoleId = _defaultRoleId();

    if (defaultRoleId == null) {
      _showMessage('Es ist keine Rolle verfügbar.', isError: true);
      return;
    }

    final result = await showDialog<_EmployeeFormResult>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return _EmployeeFormDialog(
          title: 'Neuen Mitarbeiter anlegen',
          submitLabel: 'Mitarbeiter anlegen',
          roles: _roles,
          stores: _stores,
          initialRoleId: defaultRoleId,
          initialStoreId: _defaultStoreId(),
          showPasswordField: true,
          isGlobalRole: _isGlobalRole,
        );
      },
    );

    if (result == null || !mounted) return;

    await _createEmployee(result);
  }

  Future<void> _createEmployee(_EmployeeFormResult result) async {
    try {
      final response = await _supabase.functions.invoke(
        'create-employee',
        body: {
          'email': result.email,
          'password': result.password,
          'full_name': result.fullName,
          'role_id': result.roleId,
          'store_id': result.storeId,
        },
      );

      if (response.status < 200 || response.status >= 300) {
        final data = response.data;

        throw Exception(
          data is Map && data['error'] != null
              ? data['error'].toString()
              : 'Mitarbeiter konnte nicht angelegt werden.',
        );
      }

      _showMessage('Mitarbeiter wurde erfolgreich angelegt.');

      await _loadPageData();
    } on FunctionException catch (error) {
      _showMessage(
        _functionErrorMessage(
          error,
          'Mitarbeiter konnte nicht angelegt werden.',
        ),
        isError: true,
      );
    } catch (error) {
      _showMessage('Fehler: $error', isError: true);
    }
  }

  Future<void> _showEditEmployeeDialog(Map<String, dynamic> employee) async {
    if (!_isAdmin) {
      _showMessage(
        'Nur Administratoren dürfen '
        'Mitarbeiter bearbeiten.',
        isError: true,
      );
      return;
    }

    final employeeId = employee['id'] as String? ?? '';

    if (employeeId.isEmpty) {
      _showMessage('Die Mitarbeiter-ID fehlt.', isError: true);
      return;
    }

    final roleId = employee['role'] as String? ?? _defaultRoleId();

    if (roleId == null) {
      _showMessage('Es ist keine Rolle verfügbar.', isError: true);
      return;
    }

    final result = await showDialog<_EmployeeFormResult>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return _EmployeeFormDialog(
          title: 'Mitarbeiter bearbeiten',
          submitLabel: 'Speichern',
          roles: _roles,
          stores: _stores,
          initialFullName: employee['full_name'] as String? ?? '',
          initialEmail: employee['email'] as String? ?? '',
          initialRoleId: roleId,
          initialStoreId: employee['default_store_id'] as String?,
          showPasswordField: false,
          isGlobalRole: _isGlobalRole,
        );
      },
    );

    if (result == null || !mounted) return;

    await _updateEmployee(employeeId: employeeId, result: result);
  }

  Future<void> _updateEmployee({
    required String employeeId,
    required _EmployeeFormResult result,
  }) async {
    try {
      final response = await _supabase.functions.invoke(
        'update-employee',
        body: {
          'employee_id': employeeId,
          'email': result.email,
          'full_name': result.fullName,
          'role_id': result.roleId,
          'store_id': result.storeId,
        },
      );

      if (response.status < 200 || response.status >= 300) {
        final data = response.data;

        throw Exception(
          data is Map && data['error'] != null
              ? data['error'].toString()
              : 'Mitarbeiter konnte nicht aktualisiert werden.',
        );
      }

      _showMessage('Mitarbeiter wurde erfolgreich aktualisiert.');

      await _loadPageData();
    } on FunctionException catch (error) {
      _showMessage(
        _functionErrorMessage(
          error,
          'Mitarbeiter konnte nicht aktualisiert werden.',
        ),
        isError: true,
      );
    } catch (error) {
      _showMessage('Fehler: $error', isError: true);
    }
  }

  Future<void> _deleteEmployee(Map<String, dynamic> employee) async {
    if (!_isAdmin) {
      _showMessage(
        'Nur Administratoren dürfen '
        'Mitarbeiter löschen.',
        isError: true,
      );
      return;
    }

    final employeeId = employee['id'] as String? ?? '';
    final email = employee['email'] as String? ?? '';
    final fullName = employee['full_name'] as String? ?? '';

    if (employeeId.isEmpty) {
      _showMessage('Die Mitarbeiter-ID fehlt.', isError: true);
      return;
    }

    final displayName = fullName.isNotEmpty ? fullName : email;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Mitarbeiter löschen?'),
          content: Text(
            '$displayName wird dauerhaft gelöscht.\n\n'
            'Der Benutzer kann sich danach nicht mehr anmelden.',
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

    try {
      final response = await _supabase.functions.invoke(
        'delete-employee',
        body: {'employee_id': employeeId},
      );

      if (response.status < 200 || response.status >= 300) {
        final data = response.data;

        throw Exception(
          data is Map && data['error'] != null
              ? data['error'].toString()
              : 'Mitarbeiter konnte nicht gelöscht werden.',
        );
      }

      _showMessage('$displayName wurde gelöscht.');

      await _loadPageData();
    } on FunctionException catch (error) {
      _showMessage(
        _functionErrorMessage(
          error,
          'Mitarbeiter konnte nicht gelöscht werden.',
        ),
        isError: true,
      );
    } catch (error) {
      _showMessage('Fehler: $error', isError: true);
    }
  }
}

class _EmployeesHeader extends StatelessWidget {
  const _EmployeesHeader({
    required this.controller,
    required this.employeeCount,
  });

  final TextEditingController controller;
  final int employeeCount;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 650;

        final title = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Mitarbeiterverwaltung',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              '$employeeCount Benutzer',
              style: const TextStyle(color: Colors.white60),
            ),
          ],
        );

        final search = SizedBox(
          width: isCompact ? double.infinity : 360,
          child: TextField(
            controller: controller,
            decoration: InputDecoration(
              hintText: 'Name, E-Mail, Rolle oder Store suchen',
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

        if (isCompact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [title, const SizedBox(height: 18), search],
          );
        }

        return Row(children: [title, const Spacer(), search]);
      },
    );
  }
}

class _EmployeeCard extends StatelessWidget {
  const _EmployeeCard({
    required this.employee,
    required this.roleLabel,
    required this.storeLabel,
    required this.canManage,
    required this.onEdit,
    required this.onDelete,
  });

  final Map<String, dynamic> employee;
  final String roleLabel;
  final String storeLabel;
  final bool canManage;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final fullName = employee['full_name'] as String? ?? '';
    final email = employee['email'] as String? ?? '';
    final roleId = employee['role'] as String? ?? 'employee';
    final isCompact = MediaQuery.sizeOf(context).width < 600;

    final actions = !canManage
        ? const SizedBox.shrink()
        : isCompact
        ? PopupMenuButton<String>(
            tooltip: 'Aktionen',
            onSelected: (value) {
              if (value == 'edit') {
                onEdit();
              } else if (value == 'delete') {
                onDelete();
              }
            },
            itemBuilder: (context) {
              return const [
                PopupMenuItem(
                  value: 'edit',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.edit_outlined),
                    title: Text('Bearbeiten'),
                  ),
                ),
                PopupMenuItem(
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
                tooltip: 'Mitarbeiter bearbeiten',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Mitarbeiter löschen',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              ),
            ],
          );

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: const Color(0xFFD4AF37).withValues(alpha: 0.14),
              foregroundColor: const Color(0xFFD4AF37),
              child: Text(
                _initials(fullName, email),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fullName.isNotEmpty ? fullName : email,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (fullName.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(email, style: const TextStyle(color: Colors.white60)),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _EmployeeChip(
                        icon: Icons.admin_panel_settings_outlined,
                        label: roleLabel,
                        emphasized: roleId == 'admin',
                      ),
                      _EmployeeChip(
                        icon: Icons.store_outlined,
                        label: storeLabel,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            actions,
          ],
        ),
      ),
    );
  }

  static String _initials(String fullName, String email) {
    final source = fullName.trim().isNotEmpty ? fullName.trim() : email.trim();

    final parts = source
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) return '?';

    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }

    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}

class _EmployeeChip extends StatelessWidget {
  const _EmployeeChip({
    required this.icon,
    required this.label,
    this.emphasized = false,
  });

  final IconData icon;
  final String label;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(
        icon,
        size: 17,
        color: emphasized ? const Color(0xFFD4AF37) : Colors.white70,
      ),
      label: Text(label),
      side: BorderSide(
        color: emphasized ? const Color(0xFFD4AF37) : const Color(0xFF3A3A3A),
      ),
      backgroundColor: emphasized
          ? const Color(0xFFD4AF37).withValues(alpha: 0.08)
          : const Color(0xFF242424),
    );
  }
}

class _EmployeeFormDialog extends StatefulWidget {
  const _EmployeeFormDialog({
    required this.title,
    required this.submitLabel,
    required this.roles,
    required this.stores,
    required this.initialRoleId,
    required this.showPasswordField,
    required this.isGlobalRole,
    this.initialFullName = '',
    this.initialEmail = '',
    this.initialStoreId,
  });

  final String title;
  final String submitLabel;
  final List<Map<String, dynamic>> roles;
  final List<Map<String, dynamic>> stores;
  final String initialFullName;
  final String initialEmail;
  final String initialRoleId;
  final String? initialStoreId;
  final bool showPasswordField;
  final bool Function(String roleId) isGlobalRole;

  @override
  State<_EmployeeFormDialog> createState() => _EmployeeFormDialogState();
}

class _EmployeeFormDialogState extends State<_EmployeeFormDialog> {
  late final TextEditingController _fullNameController;
  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;

  late String _selectedRoleId;
  String? _selectedStoreId;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();

    _fullNameController = TextEditingController(text: widget.initialFullName);
    _emailController = TextEditingController(text: widget.initialEmail);
    _passwordController = TextEditingController();

    _selectedRoleId = widget.initialRoleId;
    _selectedStoreId = widget.initialStoreId;

    if (!widget.isGlobalRole(_selectedRoleId) &&
        _selectedStoreId == null &&
        widget.stores.isNotEmpty) {
      _selectedStoreId = widget.stores.first['id'] as String?;
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  bool get _storeRequired => !widget.isGlobalRole(_selectedRoleId);

  Future<void> _submit() async {
    final fullName = _fullNameController.text.trim();
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text;

    if (fullName.isEmpty || email.isEmpty) {
      _showDialogMessage('Bitte Name und E-Mail vollständig eingeben.');
      return;
    }

    if (!email.contains('@')) {
      _showDialogMessage('Bitte eine gültige E-Mail-Adresse eingeben.');
      return;
    }

    if (widget.showPasswordField && password.length < 8) {
      _showDialogMessage('Das Passwort muss mindestens 8 Zeichen haben.');
      return;
    }

    if (_storeRequired &&
        (_selectedStoreId == null || _selectedStoreId!.isEmpty)) {
      _showDialogMessage('Bitte einen Store auswählen.');
      return;
    }

    setState(() {
      _isSaving = true;
    });

    Navigator.of(context).pop(
      _EmployeeFormResult(
        fullName: fullName,
        email: email,
        password: widget.showPasswordField ? password : null,
        roleId: _selectedRoleId,
        storeId: _storeRequired ? _selectedStoreId : null,
      ),
    );
  }

  void _showDialogMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _fullNameController,
                enabled: !_isSaving,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Vollständiger Name',
                  prefixIcon: Icon(Icons.person_outline),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _emailController,
                enabled: !_isSaving,
                keyboardType: TextInputType.emailAddress,
                textInputAction: widget.showPasswordField
                    ? TextInputAction.next
                    : TextInputAction.done,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'E-Mail',
                  prefixIcon: Icon(Icons.email_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              if (widget.showPasswordField) ...[
                const SizedBox(height: 16),
                TextField(
                  controller: _passwordController,
                  enabled: !_isSaving,
                  obscureText: true,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: 'Startpasswort',
                    helperText: 'Mindestens 8 Zeichen',
                    prefixIcon: Icon(Icons.lock_outline),
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _selectedRoleId,
                decoration: const InputDecoration(
                  labelText: 'Rolle',
                  prefixIcon: Icon(Icons.admin_panel_settings_outlined),
                  border: OutlineInputBorder(),
                ),
                items: widget.roles
                    .map((role) {
                      final id = role['id'] as String;
                      final name = role['name'] as String? ?? id;

                      return DropdownMenuItem(value: id, child: Text(name));
                    })
                    .toList(growable: false),
                onChanged: _isSaving
                    ? null
                    : (value) {
                        if (value == null) return;

                        setState(() {
                          _selectedRoleId = value;

                          if (widget.isGlobalRole(value)) {
                            _selectedStoreId = null;
                          } else if (_selectedStoreId == null &&
                              widget.stores.isNotEmpty) {
                            _selectedStoreId =
                                widget.stores.first['id'] as String?;
                          }
                        });
                      },
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _storeRequired ? _selectedStoreId : null,
                decoration: InputDecoration(
                  labelText: _storeRequired ? 'Store' : 'Store',
                  helperText: _storeRequired
                      ? 'Die Rolle gilt nur für diesen Store.'
                      : 'Globale Rollen gelten für alle Stores.',
                  prefixIcon: const Icon(Icons.store_outlined),
                  border: const OutlineInputBorder(),
                ),
                items: widget.stores
                    .map((store) {
                      final id = store['id'] as String;
                      final name = store['name'] as String? ?? id;

                      return DropdownMenuItem(value: id, child: Text(name));
                    })
                    .toList(growable: false),
                onChanged: !_storeRequired || _isSaving
                    ? null
                    : (value) {
                        setState(() {
                          _selectedStoreId = value;
                        });
                      },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving
              ? null
              : () {
                  Navigator.of(context).pop();
                },
          child: const Text('Abbrechen'),
        ),
        FilledButton.icon(
          onPressed: _isSaving ? null : _submit,
          icon: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save_outlined),
          label: Text(widget.submitLabel),
        ),
      ],
    );
  }
}

class _EmployeeFormResult {
  const _EmployeeFormResult({
    required this.fullName,
    required this.email,
    required this.roleId,
    required this.storeId,
    this.password,
  });

  final String fullName;
  final String email;
  final String? password;
  final String roleId;
  final String? storeId;
}

class _EmptyEmployeesState extends StatelessWidget {
  const _EmptyEmployeesState();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 80),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.people_outline, size: 72, color: Color(0xFFD4AF37)),
            SizedBox(height: 20),
            Text(
              'Noch keine Mitarbeiter vorhanden.',
              style: TextStyle(fontSize: 20),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.message,
    this.isError = false,
  });

  final IconData icon;
  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: isError
          ? Colors.red.shade900.withValues(alpha: 0.25)
          : const Color(0xFF1D1D1D),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Icon(
              icon,
              color: isError ? Colors.redAccent : const Color(0xFFD4AF37),
            ),
            const SizedBox(width: 14),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }
}
