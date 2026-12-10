import '../../core/network/api_client.dart';
import '../../core/network/api_error.dart';
import '../../core/network/paginated.dart';
import '../models/student.dart';

/// Students. The nurse sees and manages the whole school; a parent sees their
/// own children; a driver sees the riders of their routes (without health
/// details).
class StudentRepository {
  StudentRepository(this._api);

  final ApiClient _api;

  Future<Paginated<Student>> list({String? query, String? grade, int page = 1, bool forInventory = false}) async {
    final res = await _api.dio.get('/students', queryParameters: {
      if (query != null && query.isNotEmpty) 'q': query,
      if (grade != null && grade.isNotEmpty && grade != 'all') 'grade': grade,
      'page': page,
      if (forInventory) 'for_inventory': true,
    });
    return Paginated.fromJson(res.data as Map<String, dynamic>, Student.fromJson);
  }

  Future<Student> show(int id) async => Student.fromJson(dataOf(await _api.dio.get('/students/$id')));

  // ---- Nurse ----

  Future<Student> create(Map<String, dynamic> fields) async =>
      Student.fromJson(dataOf(await _api.dio.post('/students', data: fields)));

  Future<Student> update(int id, Map<String, dynamic> changes) async =>
      Student.fromJson(dataOf(await _api.dio.patch('/students/$id', data: changes)));

  Future<void> delete(int id) => _api.dio.delete('/students/$id');

  /// Bulk import. Returns the server's summary (`created`, `errors`).
  Future<Map<String, dynamic>> import(List<Map<String, dynamic>> rows) async {
    final res = await _api.dio.post('/students/import', data: {'students': rows});
    return Map<String, dynamic>.from(res.data as Map);
  }

  /// End-of-year promotion to the next grade.
  Future<Map<String, dynamic>> promote({String? fromGrade}) async {
    final res = await _api.dio.post('/students/promote', data: {'from_grade': ?fromGrade});
    return Map<String, dynamic>.from(res.data as Map);
  }

  /// [severity]: mild | moderate | severe | life_threatening.
  Future<StudentAllergen> addAllergen(int studentId, {required String allergen, String? allergenAr, required String severity, String? notes}) async {
    final res = await _api.dio.post('/students/$studentId/allergens', data: {
      'allergen': allergen,
      'allergen_ar': ?allergenAr,
      'severity': severity,
      'notes': ?notes,
    });
    return StudentAllergen.fromJson(dataOf(res));
  }

  Future<void> removeAllergen(int allergenId) => _api.dio.delete('/allergens/$allergenId');

  Future<void> removeGuardian(int studentId, int userId) => _api.dio.delete('/students/$studentId/guardians/$userId');

  static String messageFor(Object e) => apiErrorMessage(e);
}
