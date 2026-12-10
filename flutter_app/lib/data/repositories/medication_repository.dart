import '../../core/network/api_client.dart';
import '../../core/network/api_error.dart';
import '../../core/network/paginated.dart';
import '../models/dose_administration.dart';
import '../models/medication.dart';

/// Medications.
///
/// Who does what (the server checks the same rules):
/// - parent: adds a medication for their child, approves it ([authorize]) with
///   the prescription, pauses ([suspend]) or restarts ([resume]) it, declines
///   one the nurse added;
/// - nurse: adds, edits, approves after checking the prescription, declines,
///   pauses, logs doses, warns the parent about low supply.
class MedicationRepository {
  MedicationRepository(this._api);

  final ApiClient _api;

  Future<Paginated<Medication>> list({String? status, int? studentId, String? awaiting, int page = 1}) async {
    final res = await _api.dio.get('/medications', queryParameters: {
      'page': page,
      if (status != null && status.isNotEmpty && status != 'all') 'status': status,
      'student_id': ?studentId,
      'awaiting': ?awaiting,
    });
    return Paginated.fromJson(res.data as Map<String, dynamic>, Medication.fromJson);
  }

  Future<List<Medication>> forStudent(int studentId) async {
    final res = await _api.dio.get('/students/$studentId/medications');
    return ((res.data as Map<String, dynamic>)['data'] as List).cast<Map<String, dynamic>>().map(Medication.fromJson).toList();
  }

  Future<Medication> show(int id) async => Medication.fromJson(dataOf(await _api.dio.get('/medications/$id')));

  /// [doses] items: `{'scheduled_time': 'HH:mm', 'label': 'Morning'}`.
  Future<Medication> create({
    required int studentId,
    required String name,
    required String dosage,
    String? nameAr,
    String? route,
    String? instructions,
    String? prescribedBy,
    int? supplyCount,
    int? lowSupplyThreshold,
    String? startDate,
    String? endDate,
    int? prescriptionDocumentId,
    List<Map<String, dynamic>>? doses,
  }) async {
    final res = await _api.dio.post('/medications', data: {
      'student_id': studentId,
      'name': name,
      'dosage': dosage,
      'name_ar': ?nameAr,
      'route': ?route,
      'instructions': ?instructions,
      'prescribed_by': ?prescribedBy,
      'supply_count': ?supplyCount,
      'low_supply_threshold': ?lowSupplyThreshold,
      'start_date': ?startDate,
      'end_date': ?endDate,
      'prescription_document_id': ?prescriptionDocumentId,
      'doses': ?doses,
    });
    return Medication.fromJson(dataOf(res));
  }

  /// Nurse. Changing the treatment sends it back to the parent for approval.
  Future<Medication> update(int id, Map<String, dynamic> changes) async =>
      Medication.fromJson(dataOf(await _api.dio.patch('/medications/$id', data: changes)));

  /// Parent approves the medication (optionally attaching the prescription).
  Future<Medication> authorize(int id, {int? prescriptionDocumentId}) async => Medication.fromJson(
      dataOf(await _api.dio.post('/medications/$id/authorize', data: {'prescription_document_id': ?prescriptionDocumentId})));

  /// Nurse approves after checking the parent's approval and the prescription.
  Future<Medication> approve(int id) async => Medication.fromJson(dataOf(await _api.dio.post('/medications/$id/approve')));

  Future<Medication> decline(int id, String reason) async =>
      Medication.fromJson(dataOf(await _api.dio.post('/medications/$id/decline', data: {'reason': reason})));

  Future<Medication> suspend(int id, String reason) async =>
      Medication.fromJson(dataOf(await _api.dio.post('/medications/$id/suspend', data: {'reason': reason})));

  Future<Medication> resume(int id) async => Medication.fromJson(dataOf(await _api.dio.post('/medications/$id/resume')));

  /// Nurse: tells the parents the supply at school is running low.
  Future<void> notifyLowSupply(int id) => _api.dio.post('/medications/$id/notify-low-supply');

  Future<Paginated<DoseAdministration>> doseAdministrations({String? date, int? studentId, int page = 1}) async {
    final res = await _api.dio.get('/dose-administrations', queryParameters: {
      'page': page,
      if (date != null && date.isNotEmpty) 'date': date,
      'student_id': ?studentId,
    });
    return Paginated.fromJson(res.data as Map<String, dynamic>, DoseAdministration.fromJson);
  }

  /// Nurse logs a dose: given | missed | refused | conflict.
  Future<DoseAdministration> logDose({
    required int medicationId,
    required int studentId,
    required String status,
    String? scheduledFor,
    String? notes,
  }) async {
    final res = await _api.dio.post('/dose-administrations', data: {
      'medication_id': medicationId,
      'student_id': studentId,
      'status': status,
      'scheduled_for': ?scheduledFor,
      'notes': ?notes,
    });
    return DoseAdministration.fromJson(dataOf(res));
  }

  static String messageFor(Object e) => apiErrorMessage(e);
}
