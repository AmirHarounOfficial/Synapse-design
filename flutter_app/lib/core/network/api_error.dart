import 'package:dio/dio.dart';

import '../localization/app_language.dart';

/// Turns a failed API call into a short message for the screen.
///
/// The server's own `message` (for example "The parent has not approved this
/// medication yet.") is preferred, because the server knows why it refused.
String apiErrorMessage(Object e) {
  if (e is DioException) {
    if (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return AppLanguage.pick(en: 'Cannot reach the server. Check the connection and try again.', ar: 'تعذّر الوصول إلى الخادم. تحقّق من الاتصال وحاول مرة أخرى.');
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
    if (code == 401) return AppLanguage.pick(en: 'Your session expired. Please sign in again.', ar: 'انتهت الجلسة. يرجى تسجيل الدخول مرة أخرى.');
    if (code == 403) return AppLanguage.pick(en: 'You don\'t have access to this.', ar: 'ليست لديك صلاحية للوصول إلى هذا.');
    if (code == 404) return AppLanguage.pick(en: 'This could not be found.', ar: 'لم يتم العثور على هذا.');
    if (code == 409) return AppLanguage.pick(en: 'This was already handled.', ar: 'تمت معالجة هذا مسبقاً.');
  }
  return AppLanguage.pick(en: 'Something went wrong. Please try again.', ar: 'حدث خطأ ما. يرجى المحاولة مرة أخرى.');
}

/// The `data` object of a single-resource response.
Map<String, dynamic> dataOf(Response<dynamic> res) => (res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;
