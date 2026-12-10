import '../../core/network/api_client.dart';
import '../../core/network/api_error.dart';
import '../../core/network/paginated.dart';
import '../models/bus_boarding_event.dart';
import '../models/bus_route.dart';

/// Bus routes. Drivers see and run only their own routes; parents see the
/// routes their children ride; the nurse sets up routes and riders.
class BusRepository {
  BusRepository(this._api);

  final ApiClient _api;

  Future<Paginated<BusRoute>> list({String? period, String? status}) async {
    final res = await _api.dio.get('/bus-routes', queryParameters: {
      if (period != null && period.isNotEmpty) 'period': period,
      if (status != null && status.isNotEmpty) 'status': status,
    });
    return Paginated.fromJson(res.data as Map<String, dynamic>, BusRoute.fromJson);
  }

  Future<BusRoute> show(int id) async => BusRoute.fromJson(dataOf(await _api.dio.get('/bus-routes/$id')));

  /// The route with the events of another day ([date] as `yyyy-MM-dd`).
  Future<BusRoute> showOn(int id, String date) async =>
      BusRoute.fromJson(dataOf(await _api.dio.get('/bus-routes/$id', queryParameters: {'date': date})));

  // ---- Driver ----

  Future<BusRoute> start(int id) async => BusRoute.fromJson(dataOf(await _api.dio.post('/bus-routes/$id/start')));

  /// The server warns the nurse if a child is still recorded on board.
  Future<BusRoute> finish(int id) async => BusRoute.fromJson(dataOf(await _api.dio.post('/bus-routes/$id/finish')));

  /// [type]: boarding | deboarding; [status]: boarded | deboarded | absent.
  Future<BusBoardingEvent> recordEvent({
    required int routeId,
    required int studentId,
    required String type,
    required String status,
    String? stopName,
  }) async {
    final res = await _api.dio.post('/bus-routes/$routeId/events', data: {
      'student_id': studentId,
      'type': type,
      'status': status,
      'stop_name': ?stopName,
    });
    return BusBoardingEvent.fromJson(dataOf(res));
  }

  // ---- Nurse ----

  Future<BusRoute> create({required String name, String? busNumber, String period = 'morning', int? driverId}) async {
    final res = await _api.dio.post('/bus-routes', data: {
      'name': name,
      'bus_number': ?busNumber,
      'period': period,
      'driver_id': ?driverId,
    });
    return BusRoute.fromJson(dataOf(res));
  }

  Future<BusRoute> update(int id, Map<String, dynamic> changes) async =>
      BusRoute.fromJson(dataOf(await _api.dio.patch('/bus-routes/$id', data: changes)));

  Future<void> delete(int id) => _api.dio.delete('/bus-routes/$id');

  /// Replaces the riders. Items: `{'student_id': 1, 'stop_name': 'Khalda', 'stop_order': 0}`.
  Future<BusRoute> setStudents(int id, List<Map<String, dynamic>> students) async =>
      BusRoute.fromJson(dataOf(await _api.dio.put('/bus-routes/$id/students', data: {'students': students})));

  static String messageFor(Object e) => apiErrorMessage(e);
}
