import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../core/network/data_state.dart';
import '../../../data/models/bus_route.dart';
import '../../../data/models/pickup.dart';
import '../../../data/models/student.dart';
import '../../../data/repositories/bus_repository.dart';
import '../../../data/repositories/pickup_repository.dart';

/// Where a rider is today on the selected route.
enum RiderStatus { waiting, onBoard, droppedOff, absent }

/// The driver's day: their routes, the selected route with riders and
/// today's events, and today's hand-overs at the stops on that route.
class BusDay {
  const BusDay({required this.routes, required this.current, this.pickups = const []});

  /// Only the signed-in driver's routes (the server scopes the list).
  final List<BusRoute> routes;

  /// The selected route in full (riders and today's events); null if the
  /// driver has no route yet.
  final BusRoute? current;

  /// Today's hand-overs on [current] (released, denied, no-show).
  final List<Pickup> pickups;

  /// Riders ordered by stop, then by name.
  List<Student> get riders {
    final list = [...?current?.students];
    list.sort((a, b) {
      final byStop = (a.stopOrder ?? 9999).compareTo(b.stopOrder ?? 9999);
      if (byStop != 0) return byStop;
      return a.name.compareTo(b.name);
    });
    return list;
  }

  RiderStatus statusOf(int studentId) {
    final last = current?.lastEventFor(studentId);
    if (last == null) return RiderStatus.waiting;
    return switch (last.status) {
      'boarded' => RiderStatus.onBoard,
      'deboarded' => RiderStatus.droppedOff,
      'absent' => RiderStatus.absent,
      _ => RiderStatus.waiting,
    };
  }

  /// The most recent hand-over record for a rider today, if any.
  Pickup? lastPickupFor(int studentId) {
    final mine = pickups.where((p) => p.studentId == studentId).toList();
    if (mine.isEmpty) return null;
    mine.sort((a, b) => (b.createdAt ?? '').compareTo(a.createdAt ?? ''));
    return mine.first;
  }

  List<Student> get stillOnBoard => riders.where((s) => statusOf(s.id) == RiderStatus.onBoard).toList();

  int count(RiderStatus status) => riders.where((s) => statusOf(s.id) == status).length;
}

/// Shared by all bus tabs (provided once in the bus shell route).
class BusDayCubit extends Cubit<DataState<BusDay>> {
  BusDayCubit(this._buses, this._pickups) : super(const DataLoading()) {
    load();
  }

  final BusRepository _buses;
  final PickupRepository _pickups;
  int? _selectedId;

  static String today() => DateFormat('yyyy-MM-dd').format(DateTime.now());

  /// Picks the route to show first: one in progress, else the one for this
  /// part of the day that is not finished, else any unfinished, else the first.
  static BusRoute? pickCurrent(List<BusRoute> routes, {DateTime? now}) {
    if (routes.isEmpty) return null;
    for (final r in routes) {
      if (r.inProgress) return r;
    }
    final period = (now ?? DateTime.now()).hour < 12 ? 'morning' : 'afternoon';
    for (final r in routes) {
      if (r.period == period && !r.completed) return r;
    }
    for (final r in routes) {
      if (!r.completed) return r;
    }
    for (final r in routes) {
      if (r.period == period) return r;
    }
    return routes.first;
  }

  /// [silent] keeps the current screen while refreshing after an action.
  Future<void> load({bool silent = false}) async {
    if (!silent || state is! DataLoaded<BusDay>) emit(const DataLoading());
    try {
      final routes = (await _buses.list()).items;
      final summary = routes.where((r) => r.id == _selectedId).firstOrNull ?? pickCurrent(routes);
      if (summary == null) {
        if (!isClosed) emit(DataLoaded(BusDay(routes: routes, current: null)));
        return;
      }
      _selectedId = summary.id;
      final (full, page) = await (
        _buses.show(summary.id),
        _pickups.list(date: today(), location: 'bus_stop'),
      ).wait;
      if (!isClosed) {
        emit(DataLoaded(BusDay(
          routes: routes,
          current: full,
          pickups: page.items.where((p) => p.busRouteId == full.id).toList(),
        )));
      }
    } catch (e) {
      if (!isClosed) emit(DataError(BusRepository.messageFor(e)));
    }
  }

  Future<void> select(int routeId) async {
    if (_selectedId == routeId) return;
    _selectedId = routeId;
    await load();
  }

  /// Runs [action]; on success refreshes and returns null, else the server's message.
  Future<String?> _run(Future<void> Function() action, String Function(Object) messageFor) async {
    try {
      await action();
      await load(silent: true);
      return null;
    } catch (e) {
      return messageFor(e);
    }
  }

  Future<String?> start(int routeId) => _run(() => _buses.start(routeId), BusRepository.messageFor);

  Future<String?> finish(int routeId) => _run(() => _buses.finish(routeId), BusRepository.messageFor);

  /// [status]: boarded | absent (boarding) or deboarded (arrival at school).
  Future<String?> recordEvent({required int routeId, required Student student, required String status, String? stopName}) =>
      _run(
        () => _buses.recordEvent(
          routeId: routeId,
          studentId: student.id,
          type: status == 'deboarded' ? 'deboarding' : 'boarding',
          status: status,
          stopName: stopName,
        ),
        BusRepository.messageFor,
      );

  /// Morning arrival: every child still on board gets off at school.
  Future<String?> allOffAtSchool({required int routeId, required List<Student> students, String? stopName}) =>
      _run(() async {
        for (final s in students) {
          await _buses.recordEvent(routeId: routeId, studentId: s.id, type: 'deboarding', status: 'deboarded', stopName: stopName);
        }
      }, BusRepository.messageFor);

  Future<String?> noShow({required int routeId, required Student student}) => _run(
        () => _pickups.noShow(studentId: student.id, busRouteId: routeId, stopName: student.stopName),
        PickupRepository.messageFor,
      );
}
