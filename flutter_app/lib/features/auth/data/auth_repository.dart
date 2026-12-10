import 'package:dio/dio.dart';
import '../../../core/auth/session.dart';
import '../../../core/localization/app_language.dart';

import '../../../core/network/api_client.dart';
import '../../../data/models/auth_user.dart';

/// Auth API calls + token lifecycle. Throws [AuthException] with a friendly
/// message on failure (so screens can show it inline).
class AuthRepository {
  AuthRepository(this._api);

  final ApiClient _api;

  bool get isLoggedIn => _api.hasToken;

  Future<AuthUser> login(String email, String password) async {
    try {
      final res = await _api.dio.post('/auth/login', data: {
        'email': email,
        'password': password,
      });
      final token = res.data['token'] as String;
      await _api.setToken(token);
      final user = AuthUser.fromJson(res.data['user'] as Map<String, dynamic>);
      return await syncLocale(user);
    } on DioException catch (e) {
      throw AuthException(_messageFor(e));
    }
  }

  Future<AuthUser> me() async {
    final res = await _api.dio.get('/auth/me');
    final user = AuthUser.fromJson(res.data['user'] as Map<String, dynamic>);
    Session.signIn(user);
    return syncLocale(user);
  }

  Future<void> logout() async {
    try {
      await _api.dio.post('/auth/logout');
    } on DioException {
      // Ignore network errors on logout; clear the token regardless.
    }
    await _api.clearToken();
    Session.signOut();
  }

  /// The server writes notifications in the language saved on the account, so
  /// keep it the same as the app's language. Failures are ignored: the next
  /// sign-in or language change tries again.
  Future<AuthUser> syncLocale([AuthUser? user]) async {
    final current = user ?? Session.user;
    if (current == null || current.locale == AppLanguage.code) return current ?? user!;
    try {
      return await updateMe(locale: AppLanguage.code);
    } on Object {
      return current;
    }
  }

  /// Public: what an invitation code is for (school, child's first name).
  Future<Map<String, dynamic>> verifyInvitation(String code) async {
    try {
      final res = await _api.dio.post('/auth/invitations/verify', data: {'code': code});
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw AuthException(_messageFor(e));
    }
  }

  /// Public: creates the parent account with the code (or adds the child to an
  /// existing parent account) and signs the parent in.
  Future<AuthUser> acceptInvitation({
    required String code,
    required String name,
    required String email,
    required String password,
    String? phone,
    String? locale,
  }) async {
    try {
      final res = await _api.dio.post('/auth/invitations/accept', data: {
        'code': code,
        'name': name,
        'email': email,
        'password': password,
        'phone': ?phone,
        'locale': ?locale,
      });
      await _api.setToken(res.data['token'] as String);
      final user = AuthUser.fromJson(res.data['user'] as Map<String, dynamic>);
      Session.signIn(user);
      return user;
    } on DioException catch (e) {
      throw AuthException(_messageFor(e));
    }
  }

  Future<AuthUser> updateMe({String? name, String? phone, String? locale}) async {
    final res = await _api.dio.patch('/auth/me', data: {'name': ?name, 'phone': ?phone, 'locale': ?locale});
    final user = AuthUser.fromJson(res.data['user'] as Map<String, dynamic>);
    Session.signIn(user);
    return user;
  }

  /// Version of the privacy notice shown in the app; change it when the text changes.
  static const String privacyVersion = 'jo-2026-12';

  /// Records on the server that the user accepted the privacy notice.
  Future<AuthUser> acceptPrivacy() async {
    try {
      final res = await _api.dio.post('/auth/privacy', data: {'version': privacyVersion});
      final user = AuthUser.fromJson(res.data['user'] as Map<String, dynamic>);
      Session.signIn(user);
      return user;
    } on DioException catch (e) {
      throw AuthException(_messageFor(e));
    }
  }

  Future<void> changePassword(String current, String next) async {
    try {
      await _api.dio.post('/auth/password', data: {
        'current_password': current,
        'password': next,
        'password_confirmation': next,
      });
    } on DioException catch (e) {
      throw AuthException(_messageFor(e));
    }
  }

  String _messageFor(DioException e) {
    final status = e.response?.statusCode;
    if (status == 422 || status == 401) {
      final errors = e.response?.data is Map ? e.response!.data['errors'] : null;
      if (errors is Map && errors.isNotEmpty) {
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) return first.first.toString();
      }
      final message = e.response?.data is Map ? e.response!.data['message'] : null;
      return message is String && message.isNotEmpty ? message : 'Invalid email or password';
    }
    if (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout) {
      return 'Cannot reach the server. Is the backend running?';
    }
    return 'Something went wrong. Please try again.';
  }
}

class AuthException implements Exception {
  AuthException(this.message);
  final String message;
  @override
  String toString() => message;
}
