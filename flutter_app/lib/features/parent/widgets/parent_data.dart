import '../../../core/di/service_locator.dart';
import '../../../data/models/bus_route.dart';
import '../../../data/repositories/bus_repository.dart';

/// The bus routes [childId] rides, with today's riders and events.
///
/// `GET /bus-routes` already returns only the routes the parent's children
/// ride; the detail call says which child rides which route.
Future<List<BusRoute>> routesForChild(int childId) async {
  final repo = sl<BusRepository>();
  final page = await repo.list();
  final details = await Future.wait(page.items.map((r) => repo.show(r.id)));
  return details.where((r) => r.students.any((s) => s.id == childId)).toList()
    ..sort((a, b) => (a.period ?? '').compareTo(b.period ?? '') * -1);
}
