import '../../core/network/api_client.dart';
import '../../core/network/api_error.dart';
import '../../core/network/paginated.dart';
import '../models/parent_account.dart';

/// School administration that the principal and secretary did in the Saudi
/// app and the nurse does in Jordan: school details, parent accounts and the
/// invitation codes parents use to join.
class SchoolAdminRepository {
  SchoolAdminRepository(this._api);

  final ApiClient _api;

  Future<SchoolInfo> school() async => SchoolInfo.fromJson(dataOf(await _api.dio.get('/school')));

  Future<SchoolInfo> updateSchool(Map<String, dynamic> changes) async =>
      SchoolInfo.fromJson(dataOf(await _api.dio.patch('/school', data: changes)));

  Future<Paginated<ParentAccount>> parents({String? query}) async {
    final res = await _api.dio.get('/parents', queryParameters: {if (query != null && query.isNotEmpty) 'q': query});
    return Paginated.fromJson(res.data as Map<String, dynamic>, ParentAccount.fromJson);
  }

  Future<void> deactivateParent(int id) => _api.dio.post('/parents/$id/deactivate');

  /// Gives a parent who forgot their password a one-time password to hand over.
  Future<String> resetParentPassword(int id) async {
    final res = await _api.dio.post('/parents/$id/reset-password');
    return (res.data as Map<String, dynamic>)['temporary_password'] as String;
  }

  Future<Paginated<ParentInvitation>> invitations({String? status}) async {
    final res = await _api.dio.get('/parent-invitations', queryParameters: {'status': ?status});
    return Paginated.fromJson(res.data as Map<String, dynamic>, ParentInvitation.fromJson);
  }

  /// [relationship]: father | mother | guardian | other.
  Future<ParentInvitation> invite({
    required int studentId,
    required String name,
    String? phone,
    String? email,
    String? relationship,
  }) async {
    final res = await _api.dio.post('/parent-invitations', data: {
      'student_id': studentId,
      'name': name,
      'phone': ?phone,
      'email': ?email,
      'relationship': ?relationship,
    });
    return ParentInvitation.fromJson(dataOf(res));
  }

  Future<void> revokeInvitation(int id) => _api.dio.delete('/parent-invitations/$id');

  static String messageFor(Object e) => apiErrorMessage(e);
}
