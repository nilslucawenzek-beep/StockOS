import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'workstations_page.dart';

class WorkstationStoreSelectorPage extends StatefulWidget {
  const WorkstationStoreSelectorPage({super.key});

  @override
  State<WorkstationStoreSelectorPage> createState() =>
      _WorkstationStoreSelectorPageState();
}

class _WorkstationStoreSelectorPageState
    extends State<WorkstationStoreSelectorPage> {
  final SupabaseClient _client = Supabase.instance.client;

  List<_WorkstationStore> _stores = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadStores();
  }

  Future<void> _loadStores() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final rows = await _client
          .from('stores')
          .select('id, name')
          .eq('is_active', true)
          .order('name');

      if (!mounted) return;

      setState(() {
        _stores = rows
            .map(
              (row) => _WorkstationStore(
                id: row['id'] as String,
                name: row['name'] as String? ?? 'Store',
              ),
            )
            .toList(growable: false);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _openStore(_WorkstationStore store) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            WorkstationsPage(storeId: store.id, storeName: store.name),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 64,
                color: Colors.redAccent,
              ),
              const SizedBox(height: 16),
              Text(
                'Stores konnten nicht geladen werden:\n'
                '$_error',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _loadStores,
                icon: const Icon(Icons.refresh),
                label: const Text('Erneut versuchen'),
              ),
            ],
          ),
        ),
      );
    }

    if (_stores.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.storefront_outlined,
                size: 72,
                color: Color(0xFFD4AF37),
              ),
              SizedBox(height: 18),
              Text(
                'Kein aktiver Store verfügbar.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20),
              ),
            ],
          ),
        ),
      );
    }

    if (_stores.length == 1) {
      final store = _stores.first;

      return WorkstationsPage(storeId: store.id, storeName: store.name);
    }

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text(
          'Store auswählen',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text(
          'Wähle den Store, dessen Arbeitsplätze '
          'du öffnen möchtest.',
          style: TextStyle(color: Colors.white60),
        ),
        const SizedBox(height: 24),
        ..._stores.map(
          (store) => Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 12,
              ),
              leading: const CircleAvatar(
                backgroundColor: Color(0x22D4AF37),
                foregroundColor: Color(0xFFD4AF37),
                child: Icon(Icons.storefront_outlined),
              ),
              title: Text(
                store.name,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: const Text('Arbeitsplätze dieses Stores öffnen'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openStore(store),
            ),
          ),
        ),
      ],
    );
  }
}

class _WorkstationStore {
  const _WorkstationStore({required this.id, required this.name});

  final String id;
  final String name;
}
