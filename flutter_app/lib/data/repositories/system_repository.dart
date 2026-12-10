import '../../core/network/api_client.dart';
import '../../core/network/api_error.dart';
import '../../core/network/paginated.dart';
import '../models/audit_log.dart';
import '../models/weather_advisory.dart';

/// System-level API: weather advisories (read: all; write: principal) and audit
/// logs (principal/admin only). See `routes/clusters/wellbeing_system.php`.
class SystemRepository {
  SystemRepository(this._api);

  final ApiClient _api;

  // ── Weather advisories ────────────────────────────────────────────────────

  /// GET /weather-advisories?active=  (paginated, newest first)
  Future<Paginated<WeatherAdvisory>> advisories({bool? active}) async {
    final res = await _api.dio.get('/weather-advisories', queryParameters: {if (active != null) 'active': active ? 1 : 0});
    return Paginated.fromJson(res.data as Map<String, dynamic>, WeatherAdvisory.fromJson);
  }

  /// Convenience: the most recent active advisory, or null if none.
  Future<WeatherAdvisory?> activeAdvisory() async {
    final page = await advisories(active: true);
    return page.items.isEmpty ? null : page.items.first;
  }

  /// POST /weather-advisories
  Future<WeatherAdvisory> createAdvisory({
    required String kind,
    String? severity,
    required String message,
    String? messageAr,
    bool active = true,
    DateTime? startsAt,
    DateTime? endsAt,
  }) async {
    final res = await _api.dio.post('/weather-advisories', data: {
      'kind': kind,
      if (severity != null && severity.isNotEmpty) 'severity': severity,
      'message': message,
      if (messageAr != null && messageAr.isNotEmpty) 'message_ar': messageAr,
      'active': active,
      if (startsAt != null) 'starts_at': startsAt.toIso8601String(),
      if (endsAt != null) 'ends_at': endsAt.toIso8601String(),
    });
    return WeatherAdvisory.fromJson((res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>);
  }

  Future<void> deleteAdvisory(int id) => _api.dio.delete('/weather-advisories/$id');

  /// PATCH /weather-advisories/{id} — used to lift (deactivate) an advisory.
  Future<WeatherAdvisory> setAdvisoryActive(int id, bool active) async {
    final res = await _api.dio.patch('/weather-advisories/$id', data: {'active': active});
    return WeatherAdvisory.fromJson((res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>);
  }

  // ── Audit logs ────────────────────────────────────────────────────────────

  /// GET /audit-logs?action=  (paginated, newest first)
  Future<Paginated<AuditLog>> auditLogs({String? action, int page = 1}) async {
    final res = await _api.dio.get('/audit-logs', queryParameters: {'page': page, if (action != null && action.isNotEmpty && action != 'all') 'action': action});
    return Paginated.fromJson(res.data as Map<String, dynamic>, AuditLog.fromJson);
  }

  static String messageFor(Object e) => apiErrorMessage(e);
}
