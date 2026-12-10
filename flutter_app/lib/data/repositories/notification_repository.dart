import '../../core/network/api_client.dart';
import '../../core/network/api_error.dart';
import '../../core/network/paginated.dart';
import '../models/app_notification.dart';

/// In-app notifications API. Owner-scoped on the backend — `GET /notifications`
/// returns the authenticated user's notifications (see
/// `routes/clusters/wellbeing_system.php`).
class NotificationRepository {
  NotificationRepository(this._api);

  final ApiClient _api;

  /// GET /notifications  (paginated, newest first)
  Future<Paginated<AppNotification>> list() async {
    final res = await _api.dio.get('/notifications');
    return Paginated.fromJson(res.data as Map<String, dynamic>, AppNotification.fromJson);
  }

  /// POST /notifications/{id}/read
  Future<AppNotification> markRead(int id) async {
    final res = await _api.dio.post('/notifications/$id/read');
    return AppNotification.fromJson((res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>);
  }
  Future<void> markAllRead() => _api.dio.post('/notifications/read-all');

  Future<int> unreadCount() async {
    final res = await _api.dio.get('/notifications/unread-count');
    return ((res.data as Map<String, dynamic>)['count'] as num?)?.toInt() ?? 0;
  }

  static String messageFor(Object e) => apiErrorMessage(e);
}
