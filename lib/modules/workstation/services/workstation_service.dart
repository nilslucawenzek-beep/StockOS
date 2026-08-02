import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/table_overview.dart';
import '../models/workstation_item.dart';
import '../models/workstation_queue.dart';
import '../models/workstation_summary.dart';
import '../repositories/workstation_repository.dart';

class WorkstationService {
  WorkstationService({WorkstationRepository? repository})
    : _repository = repository ?? WorkstationRepository();

  final WorkstationRepository _repository;

  Future<WorkstationQueue> loadQueue({
    required String stationId,
    required String stationName,
  }) async {
    final rows = await _repository.loadQueueRows(stationId);

    final items = rows.map(WorkstationItem.fromMap).toList(growable: false);

    return WorkstationQueue.fromItems(
      stationId: stationId,
      stationName: stationName,
      items: items,
    );
  }

  Future<List<WorkstationSummary>> loadSummary(String storeId) async {
    final rows = await _repository.loadSummaryRows(storeId);

    return rows.map(WorkstationSummary.fromMap).toList(growable: false);
  }

  Future<List<TableOverview>> loadTableOverview(String storeId) async {
    final rows = await _repository.loadTableRows(storeId);

    return rows.map(TableOverview.fromMap).toList(growable: false);
  }

  Future<void> startItem(String itemId) {
    return _repository.updateStatus(itemId, 'preparing');
  }

  Future<void> finishItem(String itemId) {
    return _repository.updateStatus(itemId, 'ready');
  }

  Future<void> reopenItem(String itemId) {
    return _repository.updateStatus(itemId, 'pending');
  }

  List<RealtimeChannel> watchStation({
    required String stationId,
    required void Function() onChanged,
  }) {
    return _repository.watchStation(stationId: stationId, onChanged: onChanged);
  }

  List<RealtimeChannel> watchSummary({
    required String storeId,
    required void Function() onChanged,
  }) {
    return _repository.watchSummary(storeId: storeId, onChanged: onChanged);
  }

  Future<void> removeChannels(Iterable<RealtimeChannel> channels) {
    return _repository.removeChannels(channels);
  }
}
