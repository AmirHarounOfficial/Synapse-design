/// A health-based limit on a student's activity, set by the nurse.
class ActivityRestriction {
  const ActivityRestriction({
    required this.id,
    required this.studentId,
    this.studentName,
    this.studentNameAr,
    required this.type,
    required this.reason,
    this.startsOn,
    this.endsOn,
    this.active = true,
    this.parentAcknowledgedAt,
    this.createdAt,
  });

  final int id;
  final int studentId;
  final String? studentName;
  final String? studentNameAr;

  /// sport | outdoor | diet | other
  final String type;
  final String reason;
  final String? startsOn; // yyyy-MM-dd
  final String? endsOn; // yyyy-MM-dd
  final bool active;
  final DateTime? parentAcknowledgedAt;
  final DateTime? createdAt;

  factory ActivityRestriction.fromJson(Map<String, dynamic> j) => ActivityRestriction(
        id: (j['id'] as num).toInt(),
        studentId: (j['student_id'] as num).toInt(),
        studentName: j['student_name'] as String?,
        studentNameAr: j['student_name_ar'] as String?,
        type: j['type'] as String? ?? 'other',
        reason: j['reason'] as String? ?? '',
        startsOn: j['starts_on'] as String?,
        endsOn: j['ends_on'] as String?,
        active: j['active'] as bool? ?? true,
        parentAcknowledgedAt: DateTime.tryParse(j['parent_acknowledged_at'] as String? ?? '')?.toLocal(),
        createdAt: DateTime.tryParse(j['created_at'] as String? ?? '')?.toLocal(),
      );
}
