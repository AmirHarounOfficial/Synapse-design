/// A dose the parent gave at home, reported so the nurse does not repeat it.
class HomeDoseReport {
  const HomeDoseReport({
    required this.id,
    required this.studentId,
    this.studentName,
    this.medicationId,
    required this.medicationName,
    this.dosage,
    this.givenAt,
    this.notes,
    this.reportedBy,
    this.acknowledgedBy,
    this.acknowledgedAt,
    this.createdAt,
  });

  final int id;
  final int studentId;
  final String? studentName;
  final int? medicationId;
  final String medicationName;
  final String? dosage;
  final DateTime? givenAt;
  final String? notes;
  final int? reportedBy;
  final int? acknowledgedBy;
  final DateTime? acknowledgedAt;
  final DateTime? createdAt;

  bool get isAcknowledged => acknowledgedAt != null;

  static DateTime? _d(Object? v) => v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toLocal() : null;

  factory HomeDoseReport.fromJson(Map<String, dynamic> j) => HomeDoseReport(
        id: (j['id'] as num).toInt(),
        studentId: (j['student_id'] as num).toInt(),
        studentName: j['student_name'] as String?,
        medicationId: (j['medication_id'] as num?)?.toInt(),
        medicationName: j['medication_name'] as String? ?? '',
        dosage: j['dosage'] as String?,
        givenAt: _d(j['given_at']),
        notes: j['notes'] as String?,
        reportedBy: (j['reported_by'] as num?)?.toInt(),
        acknowledgedBy: (j['acknowledged_by'] as num?)?.toInt(),
        acknowledgedAt: _d(j['acknowledged_at']),
        createdAt: _d(j['created_at']),
      );
}
