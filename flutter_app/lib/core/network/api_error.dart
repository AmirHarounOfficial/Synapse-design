import 'package:dio/dio.dart';

/// Turns a failed API call into a short message for the screen.
///
/// The server's own `message` (for example "The parent has not approved this
/// medication yet.") is preferred, because the server knows why it refused.
String apiErrorMessage(Object e) {
  if (e is DioException) {
    if (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return 'Cannot reach the server. Check the connection and try again.';
    }
    final code = e.response?.statusCode;
    final data = e.response?.data;
    if (code == 422 && data is Map) {
      final errors = data['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) return first.first.toString();
      }
    }
    if (data is Map && data['message'] is String && (data['message'] as String).isNotEmpty && code != 500) {
      return data['message'] as String;
    }
    if (code == 401) return 'Your session expired. Please sign in again.';
    if (code == 403) return 'You don\'t have access to this.';
    if (code == 404) return 'This could not be found.';
    if (code == 409) return 'This was already handled.';
  }
  return 'Something went wrong. Please try again.';
}

/// The `data` object of a single-resource response.
Map<String, dynamic> dataOf(Response<dynamic> res) => (res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;
