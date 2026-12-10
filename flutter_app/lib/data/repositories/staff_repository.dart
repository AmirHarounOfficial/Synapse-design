import '../../core/network/api_client.dart';
import '../../core/network/api_error.dart';
import '../../core/network/paginated.dart';
import '../models/staff.dart';

/// Staff directory API (GET/POST/PUT /staff).
class StaffRepository {
  StaffRepository(this._api);

  final ApiClient _api;

  /// GET /staff?role=  (paginated)
  Future<Paginated<Staff>> list({String? role}) async {
    final qp = <String, dynamic>{};
    if (role != null && role.isNotEmpty) qp['role'] = role;
    final res = await _api.dio.get('/staff', queryParameters: qp);
    return Paginated.fromJson(res.data as Map<String, dynamic>, Staff.fromJson);
  }

  /// GET /staff/{id}
  Future<Staff> show(int id) async {
    final res = await _api.dio.get('/staff/$id');
    return Staff.fromJson((res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>);
  }

  /// POST /staff
  Future<Staff> create({
    required String name,
    required String email,
    required String role,
    String? phone,
    String? title,
  }) async {
    final res = await _api.dio.post('/staff', data: {
      'name': name,
      'email': email,
      'role': role,
      if (phone != null && phone.isNotEmpty) 'phone': phone,
      if (title != null && title.isNotEmpty) 'title': title,
    });
    lastTemporaryPassword = (res.data as Map<String, dynamic>)['temporary_password'] as String?;
    return Staff.fromJson((res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>);
  }

  /// PUT /staff/{id}
  Future<Staff> update(
    int id, {
    String? name,
    String? role,
    String? phone,
    String? title,
    bool? isActive,
  }) async {
    final res = await _api.dio.put('/staff/$id', data: {
      'name': ?name,
      'role': ?role,
      'phone': ?phone,
      'title': ?title,
      'is_active': ?isActive,
    });
    return Staff.fromJson((res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>);
  }

  /// The temporary password the server returned for a new account or a reset;
  /// shown once to the nurse to hand over.
  String? lastTemporaryPassword;

  /// POST /staff/{id}/reset-password
  Future<Staff> resetPassword(int id) async {
    final res = await _api.dio.post('/staff/$id/reset-password');
    lastTemporaryPassword = (res.data as Map<String, dynamic>)['temporary_password'] as String?;
    return Staff.fromJson(dataOf(res));
  }

  /// POST /staff/{id}/deactivate
  Future<Staff> deactivate(int id) async {
    final res = await _api.dio.post('/staff/$id/deactivate');
    return Staff.fromJson((res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>);
  }

  static String messageFor(Object e) => apiErrorMessage(e);
}
