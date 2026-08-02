import 'workstation_item.dart';

class WorkstationQueue {
  const WorkstationQueue({
    required this.stationId,
    required this.stationName,
    required this.pending,
    required this.preparing,
    required this.ready,
  });

  final String stationId;
  final String stationName;
  final List<WorkstationItem> pending;
  final List<WorkstationItem> preparing;
  final List<WorkstationItem> ready;

  factory WorkstationQueue.fromItems({
    required String stationId,
    required String stationName,
    required List<WorkstationItem> items,
  }) {
    return WorkstationQueue(
      stationId: stationId,
      stationName: stationName,
      pending: items.where((item) => item.status == 'pending').toList(),
      preparing: items.where((item) => item.status == 'preparing').toList(),
      ready: items.where((item) => item.status == 'ready').toList(),
    );
  }
}
