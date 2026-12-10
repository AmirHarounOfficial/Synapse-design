import '../../core/network/api_client.dart';
import '../../core/network/api_error.dart';
import '../../core/network/paginated.dart';
import '../models/activity_restriction.dart';
import '../models/early_dismissal.dart';
import '../models/home_dose_report.dart';

/// Hand-offs between the nurse, the parents and the bus drivers that the
/// Saudi app split across other roles: doses given at home, sending a child
/// home early, and health limits on activities.
class CareRepository {
  CareRepository(this._api);

  final ApiClient _api;

  // ---- Doses given at home (parent reports, nurse acknowledges) ----

  Future<Paginated<HomeDoseReport>> homeDoseReports({int? studentId, bool? acknowledged, String? date}) async {
    final res = await _api.dio.get('/home-dose-reports', queryParameters: {
      'student_id': ?studentId,
      if (acknowledged != null) 'acknowledged': acknowledged ? 1 : 0,
      'date': ?date,
    });
    return Paginated.fromJson(res.data as Map<String, dynamic>, HomeDoseReport.fromJson);
  }

  Future<HomeDoseReport> reportHomeDose({
    required int studentId,
    int? medicationId,
    String? medicationName,
    String? dosage,
    required DateTime givenAt,
    String? notes,
  }) async {
    final res = await _api.dio.post('/home-dose-reports', data: {
      'student_id': studentId,
      'medication_id': ?medicationId,
      'medication_name': ?medicationName,
      'dosage': ?dosage,
      'given_at': givenAt.toUtc().toIso8601String(),
      'notes': ?notes,
    });
    return HomeDoseReport.fromJson(dataOf(res));
  }

  Future<HomeDoseReport> acknowledgeHomeDose(int id) async =>
      HomeDoseReport.fromJson(dataOf(await _api.dio.post('/home-dose-reports/$id/acknowledge')));

  // ---- Early dismissals (nurse sends home; parent / driver acknowledge) ----

  Future<Paginated<EarlyDismissal>> earlyDismissals({String? status, int? studentId, String? date}) async {
    final res = await _api.dio.get('/early-dismissals', queryParameters: {
      if (status != null && status != 'all') 'status': status,
      'student_id': ?studentId,
      'date': ?date,
    });
    return Paginated.fromJson(res.data as Map<String, dynamic>, EarlyDismissal.fromJson);
  }

  /// [pickupMethod]: parent | authorized_person | bus ([busRouteId] required for bus).
  Future<EarlyDismissal> dismissEarly({
    required int studentId,
    required String reason,
    required DateTime dismissAt,
    required String pickupMethod,
    int? busRouteId,
  }) async {
    final res = await _api.dio.post('/early-dismissals', data: {
      'student_id': studentId,
      'reason': reason,
      'dismiss_at': dismissAt.toUtc().toIso8601String(),
      'pickup_method': pickupMethod,
      'bus_route_id': ?busRouteId,
    });
    return EarlyDismissal.fromJson(dataOf(res));
  }

  Future<EarlyDismissal> acknowledgeDismissal(int id) async =>
      EarlyDismissal.fromJson(dataOf(await _api.dio.post('/early-dismissals/$id/acknowledge')));

  Future<EarlyDismissal> completeDismissal(int id) async =>
      EarlyDismissal.fromJson(dataOf(await _api.dio.post('/early-dismissals/$id/complete')));

  Future<EarlyDismissal> cancelDismissal(int id) async =>
      EarlyDismissal.fromJson(dataOf(await _api.dio.post('/early-dismissals/$id/cancel')));

  // ---- Activity restrictions (nurse sets, parent acknowledges) ----

  Future<Paginated<ActivityRestriction>> restrictions({int? studentId, bool? active}) async {
    final res = await _api.dio.get('/activity-restrictions', queryParameters: {
      'student_id': ?studentId,
      if (active != null) 'active': active ? 1 : 0,
    });
    return Paginated.fromJson(res.data as Map<String, dynamic>, ActivityRestriction.fromJson);
  }

  /// [type]: sport | outdoor | diet | other.
  Future<ActivityRestriction> createRestriction({
    required int studentId,
    required String type,
    required String reason,
    String? startsOn,
    String? endsOn,
  }) async {
    final res = await _api.dio.post('/activity-restrictions', data: {
      'student_id': studentId,
      'type': type,
      'reason': reason,
      'starts_on': ?startsOn,
      'ends_on': ?endsOn,
    });
    return ActivityRestriction.fromJson(dataOf(res));
  }

  Future<ActivityRestriction> updateRestriction(int id, Map<String, dynamic> changes) async =>
      ActivityRestriction.fromJson(dataOf(await _api.dio.patch('/activity-restrictions/$id', data: changes)));

  Future<ActivityRestriction> acknowledgeRestriction(int id) async =>
      ActivityRestriction.fromJson(dataOf(await _api.dio.post('/activity-restrictions/$id/acknowledge')));

  static String messageFor(Object e) => apiErrorMessage(e);
}
