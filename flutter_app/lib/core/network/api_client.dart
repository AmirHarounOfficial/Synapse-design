import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth/session.dart';

/// Thin Dio wrapper for the SchooKeep Jordan API.
class ApiClient {
  ApiClient(this._prefs) {
    _dio = Dio(
      BaseOptions(
        baseUrl: _baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        headers: {'Accept': 'application/json'},
      ),
    );
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = _prefs.getString(_tokenKey);
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          // Log only the method and path in debug builds; never bodies (they hold passwords and health data).
          if (kDebugMode) debugPrint('API ${options.method} ${options.uri.path}');
          handler.next(options);
        },
        onResponse: (response, handler) => handler.next(response),
        onError: (e, handler) {
          if (kDebugMode) debugPrint('API error ${e.response?.statusCode} ${e.requestOptions.uri.path}');
          if (e.response?.statusCode == 401) {
            _prefs.remove(_tokenKey);
            Session.signOut();
          }
          handler.next(e);
        },
      ),
    );
  }

  static const String _tokenKey = 'schookeep_token';
  static const String _baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    // The Jordan server. Release builds must pass --dart-define=API_BASE_URL=…;
    // the default is a local development server, never the Saudi production API.
    defaultValue: 'http://127.0.0.1:8000/api',
  );

  final SharedPreferences _prefs;
  late final Dio _dio;

  Dio get dio => _dio;

  String? get token => _prefs.getString(_tokenKey);
  bool get hasToken => (token ?? '').isNotEmpty;

  Future<void> setToken(String token) => _prefs.setString(_tokenKey, token);
  Future<void> clearToken() => _prefs.remove(_tokenKey);
}
