import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/table_overview.dart';
import '../models/workstation_item.dart';
import '../models/workstation_queue.dart';
import '../models/workstation_summary.dart';
import '../services/workstation_service.dart';

class WorkstationPage extends StatefulWidget {
  const WorkstationPage({
    required this.storeId,
    required this.storeName,
    required this.station,
    super.key,
  });

  final String storeId;
  final String storeName;
  final WorkstationSummary station;

  @override
  State<WorkstationPage> createState() => _WorkstationPageState();
}

class _WorkstationPageState extends State<WorkstationPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final WorkstationService _service = WorkstationService();

  late final TabController _tabController;

  WorkstationQueue? _queue;
  List<TableOverview> _tables = [];

  final List<RealtimeChannel> _channels = [];
  Timer? _clockTimer;
  Timer? _reloadDebounce;

  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();

    _tabController = TabController(length: 4, vsync: this);

    WidgetsBinding.instance.addObserver(this);
    _load();

    _channels.addAll(
      _service.watchStation(
        stationId: widget.station.stationId,
        onChanged: _scheduleRealtimeReload,
      ),
    );

    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _reloadDebounce?.cancel();
    _clockTimer?.cancel();
    _tabController.dispose();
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

  void _scheduleRealtimeReload() {
    _reloadDebounce?.cancel();
    _reloadDebounce = Timer(
      const Duration(milliseconds: 250),
      () => _load(silent: true),
    );
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final results = await Future.wait<dynamic>([
        _service.loadQueue(
          stationId: widget.station.stationId,
          stationName: widget.station.stationName,
        ),
        _service.loadTableOverview(widget.storeId),
      ]);

      if (!mounted) return;

      setState(() {
        _queue = results[0] as WorkstationQueue;
        _tables = results[1] as List<TableOverview>;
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

  Future<void> _changeStatus(WorkstationItem item, String targetStatus) async {
    if (_saving) return;

    setState(() {
      _saving = true;
    });

    try {
      switch (targetStatus) {
        case 'pending':
          await _service.reopenItem(item.id);
        case 'preparing':
          await _service.startItem(item.id);
        case 'ready':
          await _service.finishItem(item.id);
      }

      await _load(silent: true);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Status konnte nicht geändert '
            'werden: $error',
          ),
          backgroundColor: Colors.red.shade800,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final stationColor = _colorFromHex(widget.station.colorHex);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: stationColor.withValues(alpha: 0.16),
              foregroundColor: stationColor,
              child: Icon(_iconForStation(widget.station.iconName)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.station.stationName),
                  Text(
                    widget.storeName,
                    style: const TextStyle(fontSize: 12, color: Colors.white60),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          const _LiveIndicator(),
          IconButton(
            tooltip: 'Aktualisieren',
            onPressed: _loading || _saving ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: [
            _StatusTab(text: 'Offen', count: _queue?.pending.length ?? 0),
            _StatusTab(text: 'In Arbeit', count: _queue?.preparing.length ?? 0),
            _StatusTab(text: 'Fertig', count: _queue?.ready.length ?? 0),
            _StatusTab(text: 'Tische', count: _tables.length),
          ],
        ),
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

    final queue = _queue;

    if (queue == null) {
      return const SizedBox.shrink();
    }

    return TabBarView(
      controller: _tabController,
      children: [
        _QueueList(
          items: queue.pending,
          emptyText: 'Keine offenen Positionen.',
          actionLabel: 'Start',
          actionIcon: Icons.play_arrow,
          saving: _saving,
          onAction: (item) => _changeStatus(item, 'preparing'),
        ),
        _QueueList(
          items: queue.preparing,
          emptyText: 'Keine Positionen in Arbeit.',
          actionLabel: 'Fertig',
          actionIcon: Icons.check,
          saving: _saving,
          onAction: (item) => _changeStatus(item, 'ready'),
        ),
        _QueueList(
          items: queue.ready,
          emptyText: 'Keine fertigen Positionen.',
          actionLabel: 'Zurück',
          actionIcon: Icons.undo,
          saving: _saving,
          onAction: (item) => _changeStatus(item, 'preparing'),
        ),
        _TableOverviewList(tables: _tables),
      ],
    );
  }
}

class _StatusTab extends StatelessWidget {
  const _StatusTab({required this.text, required this.count});

  final String text;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Tab(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text),
          const SizedBox(width: 7),
          Container(
            constraints: const BoxConstraints(minWidth: 24),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Text(
              count.toString(),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

class _QueueList extends StatelessWidget {
  const _QueueList({
    required this.items,
    required this.emptyText,
    required this.actionLabel,
    required this.actionIcon,
    required this.saving,
    required this.onAction,
  });

  final List<WorkstationItem> items;
  final String emptyText;
  final String actionLabel;
  final IconData actionIcon;
  final bool saving;
  final ValueChanged<WorkstationItem> onAction;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return _EmptyState(text: emptyText);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 1200
            ? 4
            : width >= 800
            ? 3
            : width >= 520
            ? 2
            : 1;

        return GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
            childAspectRatio: width < 520 ? 1.55 : 1.15,
          ),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];

            return _QueueCard(
              item: item,
              actionLabel: actionLabel,
              actionIcon: actionIcon,
              actionEnabled: !saving,
              onAction: () => onAction(item),
            );
          },
        );
      },
    );
  }
}

class _QueueCard extends StatelessWidget {
  const _QueueCard({
    required this.item,
    required this.actionLabel,
    required this.actionIcon,
    required this.actionEnabled,
    required this.onAction,
  });

  final WorkstationItem item;
  final String actionLabel;
  final IconData actionIcon;
  final bool actionEnabled;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final urgency = _urgencyFor(item.waitingTime);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: urgency.color, width: 4)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.tableName,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  _WaitingBadge(
                    waitingTime: item.waitingTime,
                    urgency: urgency,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _formatQuantity(item.quantity),
                    style: const TextStyle(
                      color: Color(0xFFD4AF37),
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item.productName,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              if (item.options.isNotEmpty) ...[
                const SizedBox(height: 10),
                ...item.options.map(
                  (option) => Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Row(
                      children: [
                        const Icon(Icons.add, size: 16, color: Colors.white60),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            option.name,
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (item.note != null && item.note!.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.notes,
                        size: 18,
                        color: Color(0xFFD4AF37),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(item.note!)),
                    ],
                  ),
                ),
              ],
              const Spacer(),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: actionEnabled ? onAction : null,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                ),
                icon: Icon(actionIcon),
                label: Text(actionLabel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WaitingBadge extends StatelessWidget {
  const _WaitingBadge({required this.waitingTime, required this.urgency});

  final Duration waitingTime;
  final _Urgency urgency;

  @override
  Widget build(BuildContext context) {
    final minutes = waitingTime.inMinutes.clamp(0, 999);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: urgency.color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.schedule, size: 15, color: urgency.color),
          const SizedBox(width: 5),
          Text(
            '$minutes Min.',
            style: TextStyle(
              color: urgency.color,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _TableOverviewList extends StatelessWidget {
  const _TableOverviewList({required this.tables});

  final List<TableOverview> tables;

  @override
  Widget build(BuildContext context) {
    if (tables.isEmpty) {
      return const _EmptyState(text: 'Keine offenen Tische.');
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: tables.length,
      itemBuilder: (context, index) {
        final table = tables[index];

        return Card(
          margin: const EdgeInsets.only(bottom: 14),
          child: ExpansionTile(
            initiallyExpanded: tables.length <= 4,
            leading: const CircleAvatar(
              backgroundColor: Color(0x22D4AF37),
              foregroundColor: Color(0xFFD4AF37),
              child: Icon(Icons.table_restaurant_outlined),
            ),
            title: Text(
              table.tableName,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text('${table.items.length} Positionen'),
            trailing: Text(
              '${table.total.toStringAsFixed(2)} €',
              style: const TextStyle(
                color: Color(0xFFD4AF37),
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            children: [
              const Divider(height: 1),
              ...table.items.map(
                (item) => ListTile(
                  leading: Text(
                    _formatQuantity(item.quantity),
                    style: const TextStyle(
                      color: Color(0xFFD4AF37),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  title: Text(item.name),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (item.options.isNotEmpty)
                        Text(item.options.join(', ')),
                      if (item.note != null && item.note!.trim().isNotEmpty)
                        Text(
                          item.note!,
                          style: const TextStyle(fontStyle: FontStyle.italic),
                        ),
                    ],
                  ),
                  trailing: Text(
                    '${(item.quantity * item.unitPrice).toStringAsFixed(2)} €',
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.inbox_outlined,
              size: 68,
              color: Color(0xFFD4AF37),
            ),
            const SizedBox(height: 16),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, color: Colors.white70),
            ),
          ],
        ),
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
              'Arbeitsplatz konnte nicht geladen '
              'werden:\n$message',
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

class _Urgency {
  const _Urgency(this.color);

  final Color color;
}

_Urgency _urgencyFor(Duration duration) {
  if (duration.inMinutes >= 10) {
    return const _Urgency(Colors.redAccent);
  }

  if (duration.inMinutes >= 5) {
    return const _Urgency(Colors.orangeAccent);
  }

  return const _Urgency(Colors.greenAccent);
}

String _formatQuantity(double quantity) {
  if (quantity == quantity.roundToDouble()) {
    return '${quantity.toInt()}×';
  }

  return '${quantity.toStringAsFixed(1)}×';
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
