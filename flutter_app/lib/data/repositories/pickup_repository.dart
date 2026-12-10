import 'package:dio/dio.dart';

import '../../core/network/api_client.dart';
import '../../core/localization/app_language.dart';
import '../../core/network/api_error.dart';
import '../../core/network/paginated.dart';
import '../models/authorized_person.dart';
import '../models/pickup.dart';

/// Handing children over: the nurse at the school gate, the bus driver at the
/// stop. Parents manage who may collect their child ([AuthorizedPerson]) and
/// see the QR codes; everyone sees the history their role allows.
class PickupRepository {
  PickupRepository(this._api);

  final ApiClient _api;

  Future<Paginated<Pickup>> list({String? status, int? studentId, String? location, String? date, int page = 1}) async {
    final res = await _api.dio.get('/pickups', queryParameters: {
      'page': page,
      if (status != null && status.isNotEmpty && status != 'all') 'status': status,
      'student_id': ?studentId,
      'location': ?location,
      'date': ?date,
    });
    return Paginated.fromJson(res.data as Map<String, dynamic>, Pickup.fromJson);
  }

  Future<Pickup> show(int id) async => Pickup.fromJson(dataOf(await _api.dio.get('/pickups/$id')));

  /// Scan a QR code. At a bus stop the driver passes [busRouteId] and [stopName].
  Future<Pickup> scan(String qrToken, {int? busRouteId, String? stopName}) async {
    final res = await _api.dio.post('/pickups/scan', data: {
      'qr_token': qrToken,
      'bus_route_id': ?busRouteId,
      'stop_name': ?stopName,
    });
    return Pickup.fromJson(dataOf(res));
  }

  /// Nurse: release at the gate without a QR code (the person's ID was checked).
  Future<Pickup> manual({
    required int studentId,
    int? authorizedPersonId,
    required String collectorName,
    String? relationship,
    String? notes,
  }) async {
    final res = await _api.dio.post('/pickups/manual', data: {
      'student_id': studentId,
      'authorized_person_id': ?authorizedPersonId,
      'collector_name': collectorName,
      'relationship': ?relationship,
      'notes': ?notes,
    });
    return Pickup.fromJson(dataOf(res));
  }

  Future<Pickup> release(int id) async => Pickup.fromJson(dataOf(await _api.dio.post('/pickups/$id/release')));

  Future<Pickup> deny(int id, String reason) async =>
      Pickup.fromJson(dataOf(await _api.dio.post('/pickups/$id/deny', data: {'reason': reason})));

  /// Driver: nobody came to the stop; the child stays on the bus and the
  /// nurse and parents are told.
  Future<Pickup> noShow({required int studentId, int? busRouteId, String? stopName}) async {
    final res = await _api.dio.post('/pickups/no-show', data: {
      'student_id': studentId,
      'bus_route_id': ?busRouteId,
      'stop_name': ?stopName,
    });
    return Pickup.fromJson(dataOf(res));
  }

  // ---- Authorised persons ----

  Future<List<AuthorizedPerson>> authorizedPersonsForStudent(int studentId) async {
    final res = await _api.dio.get('/students/$studentId/authorized-persons');
    return ((res.data as Map<String, dynamic>)['data'] as List)
        .cast<Map<String, dynamic>>()
        .map((j) => AuthorizedPerson.fromJson(j, studentId: studentId))
        .toList();
  }

  /// Parent. [phone] must be a Jordanian mobile (07X XXX XXXX).
  Future<AuthorizedPerson> addAuthorizedPerson({
    required int studentId,
    required String name,
    required String relationship,
    String? phone,
    String? nationalId,
  }) async {
    final res = await _api.dio.post('/students/$studentId/authorized-persons', data: {
      'name': name,
      'relationship': relationship,
      'phone': ?phone,
      'national_id': ?nationalId,
    });
    return AuthorizedPerson.fromJson(dataOf(res), studentId: studentId);
  }

  Future<AuthorizedPerson> updateAuthorizedPerson(int id, Map<String, dynamic> changes) async =>
      AuthorizedPerson.fromJson(dataOf(await _api.dio.patch('/authorized-persons/$id', data: changes)));

  Future<AuthorizedPerson> deactivateAuthorizedPerson(int id) async =>
      AuthorizedPerson.fromJson(dataOf(await _api.dio.post('/authorized-persons/$id/deactivate')));

  /// Parent: replace a QR code (for example if a phone was lost).
  Future<AuthorizedPerson> newCode(int id) async =>
      AuthorizedPerson.fromJson(dataOf(await _api.dio.post('/authorized-persons/$id/new-code')));

  static bool isNotRecognized(Object e) => e is DioException && e.response?.statusCode == 404;

  static String messageFor(Object e) =>
      isNotRecognized(e)
      ? AppLanguage.pick(en: 'QR code not recognised, or this person is no longer allowed.', ar: 'رمز QR غير معروف، أو لم يعد هذا الشخص مخوّلاً.')
      : apiErrorMessage(e);
}
