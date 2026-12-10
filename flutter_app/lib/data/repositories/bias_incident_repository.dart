import '../../core/network/api_client.dart';
import '../../core/network/api_error.dart';
import '../../core/network/paginated.dart';
import '../models/bias_incident.dart';

/// Concern reports (bullying, discrimination, harassment).
///
/// Anyone can report; reporters see only their own reports and their status;
/// the nurse follows up (the counsellor's work in the Saudi app). The
/// reporter's name and role come from the account on the server.
class BiasIncidentRepository {
  BiasIncidentRepository(this._api);

  final ApiClient _api;

  Future<List<BiasIncident>> list({String? status, String? severity, String? reporterRole, int? studentId, String? search}) async {
    final res = await _api.dio.get('/bias-incidents', queryParameters: {
      if (status != null && status.isNotEmpty && status != 'all') 'status': status,
      'severity': ?severity,
      'reporter_role': ?reporterRole,
      'student_id': ?studentId,
      if (search != null && search.isNotEmpty) 'search': search,
    });
    return Paginated.fromJson(res.data as Map<String, dynamic>, BiasIncident.fromJson).items;
  }

  Future<BiasIncident> show(int id) async => BiasIncident.fromJson(dataOf(await _api.dio.get('/bias-incidents/$id')));

  /// [location]: classroom | hallway | playground | bus | bus_stop | online | outside_school | other.
  /// [severity]: low | medium | high | critical.
  Future<BiasIncident> create({
    required int studentId,
    required String location,
    String? busRouteNumber,
    required String category,
    required String severity,
    required String description,
    String? immediateActionTaken,
    String? witnesses,
  }) async {
    final res = await _api.dio.post('/bias-incidents', data: {
      'student_id': studentId,
      'location': location,
      'bus_route_number': ?busRouteNumber,
      'category': category,
      'severity': severity,
      'description': description,
      'immediate_action_taken': ?immediateActionTaken,
      'witnesses': ?witnesses,
    });
    return BiasIncident.fromJson(dataOf(res));
  }

  /// Nurse. [status]: submitted | under_review | action_plan_active | resolved.
  Future<BiasIncident> updateStatus(int id, {String? status, String? severity, String? counselorNotes, String? resolutionPlan}) async {
    final res = await _api.dio.patch('/bias-incidents/$id/status', data: {
      'status': ?status,
      'severity': ?severity,
      'counselor_notes': ?counselorNotes,
      'resolution_plan': ?resolutionPlan,
    });
    return BiasIncident.fromJson(dataOf(res));
  }

  static String messageFor(Object e) => apiErrorMessage(e);
}
