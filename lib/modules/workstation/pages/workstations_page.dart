import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/workstation_summary.dart';
import '../services/workstation_service.dart';
import 'workstation_page.dart';

class WorkstationsPage extends StatefulWidget {
  const WorkstationsPage({
    required this.storeId,
    required this.storeName,
    super.key,
  });

  final String storeId;
  final String storeName;

  @override
  State<WorkstationsPage> createState() => _WorkstationsPageState();
}

class _WorkstationsPageState extends State<WorkstationsPage>
    with WidgetsBindingObserver {
  final WorkstationService _service = WorkstationService();

  List<WorkstationSummary> _stations = [];
  final List<RealtimeChannel> _channels = [];

  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _channels.addAll(
      _service.watchSummary(
        storeId: widget.storeId,
        onChanged: () => _load(silent: true),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _service.removeChannels(_channels);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load(silent: true);
    }
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final stations = await _service.loadSummary(widget.storeId);

      if (!mounted) return;

      setState(() {
        _stations = stations;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _openStation(WorkstationSummary station) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) {
          return WorkstationPage(
            storeId: widget.storeId,
            storeName: widget.storeName,
            station: station,
          );
        },
      ),
    );

    if (mounted) {
      await _load(silent: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Arbeitsplätze'),
            Text(
              widget.storeName,
              style: const TextStyle(fontSize: 12, color: Colors.white60),
            ),
          ],
        ),
        actions: [
          const _LiveIndicator(),
          IconButton(
            tooltip: 'Aktualisieren',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return _ErrorState(message: _error!, onRetry: _load);
    }

    if (_stations.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.room_service_outlined,
                size: 72,
                color: Color(0xFFD4AF37),
              ),
              SizedBox(height: 18),
              Text(
                'Keine aktiven Stationen',
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8),
              Text(
                'Lege im Produktbereich zuerst '
                'mindestens eine Station an.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60),
              ),
            ],
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 1100
            ? 4
            : width >= 720
            ? 3
            : width >= 480
            ? 2
            : 1;

        return GridView.builder(
          padding: const EdgeInsets.all(18),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
            childAspectRatio: width < 480 ? 2.15 : 1.25,
          ),
          itemCount: _stations.length,
          itemBuilder: (context, index) {
            final station = _stations[index];

            return _StationCard(
              station: station,
              onTap: () => _openStation(station),
            );
          },
        );
      },
    );
  }
}

class _StationCard extends StatelessWidget {
  const _StationCard({required this.station, required this.onTap});

  final WorkstationSummary station;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = _colorFromHex(station.colorHex);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: color.withValues(alpha: 0.16),
                    foregroundColor: color,
                    child: Icon(_iconForStation(station.iconName), size: 27),
                  ),
                  const Spacer(),
                  if (station.pendingCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Text(
                        '${station.pendingCount} offen',
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
              const Spacer(),
              Text(
                station.stationName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _CountChip(label: 'Offen', count: station.pendingCount),
                  _CountChip(label: 'In Arbeit', count: station.preparingCount),
                  _CountChip(label: 'Fertig', count: station.readyCount),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '$label: $count',
        style: const TextStyle(color: Colors.white70, fontSize: 12),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.redAccent),
            const SizedBox(height: 16),
            Text(
              'Arbeitsplätze konnten nicht '
              'geladen werden:\n$message',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Erneut versuchen'),
            ),
          ],
        ),
      ),
    );
  }
}

IconData _iconForStation(String name) {
  return switch (name) {
    'bar' => Icons.local_bar_outlined,
    'shisha' => Icons.air,
    'kitchen' => Icons.restaurant_outlined,
    'dessert' => Icons.cake_outlined,
    'coffee' => Icons.coffee_outlined,
    'service' => Icons.room_service_outlined,
    _ => Icons.storefront_outlined,
  };
}

Color _colorFromHex(String value) {
  final normalized = value.replaceAll('#', '').padLeft(8, 'F');

  return Color(int.parse(normalized, radix: 16));
}

class _LiveIndicator extends StatelessWidget {
  const _LiveIndicator();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 8),
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.circle, size: 9, color: Colors.greenAccent),
            SizedBox(width: 6),
            Text('Live', style: TextStyle(color: Colors.white70, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
