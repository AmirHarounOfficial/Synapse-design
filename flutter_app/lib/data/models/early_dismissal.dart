/// A student sent home early by the nurse, matching the `early-dismissals` API.
class EarlyDismissal {
  const EarlyDismissal({
    required this.id,
    required this.studentId,
    this.studentName,
    this.studentNameAr,
    required this.reason,
    this.dismissAt,
    required this.pickupMethod,
    this.busRouteId,
    this.busRouteName,
    required this.status,
    this.parentAcknowledgedAt,
    this.driverAcknowledgedAt,
    this.completedAt,
    this.createdAt,
  });

  final int id;
  final int studentId;
  final String? studentName;
  final String? studentNameAr;
  final String reason;
  final DateTime? dismissAt;

  /// parent | authorized_person | bus
  final String pickupMethod;
  final int? busRouteId;
  final String? busRouteName;

  /// pending | acknowledged | completed | cancelled
  final String status;
  final DateTime? parentAcknowledgedAt;
  final DateTime? driverAcknowledgedAt;
  final DateTime? completedAt;
  final DateTime? createdAt;

  bool get isOpen => status == 'pending' || status == 'acknowledged';

  static DateTime? _d(Object? v) => v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toLocal() : null;

  factory EarlyDismissal.fromJson(Map<String, dynamic> j) => EarlyDismissal(
        id: (j['id'] as num).toInt(),
        studentId: (j['student_id'] as num).toInt(),
        studentName: j['student_name'] as String?,
        studentNameAr: j['student_name_ar'] as String?,
        reason: j['reason'] as String? ?? '',
        dismissAt: _d(j['dismiss_at']),
        pickupMethod: j['pickup_method'] as String? ?? 'parent',
        busRouteId: (j['bus_route_id'] as num?)?.toInt(),
        busRouteName: j['bus_route_name'] as String?,
        status: j['status'] as String? ?? 'pending',
        parentAcknowledgedAt: _d(j['parent_acknowledged_at']),
        driverAcknowledgedAt: _d(j['driver_acknowledged_at']),
        completedAt: _d(j['completed_at']),
        createdAt: _d(j['created_at']),
      );
}
