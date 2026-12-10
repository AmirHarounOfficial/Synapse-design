/// A person a parent allows to collect their child, matching
/// `AuthorizedPersonResource`. Only the parent receives the [qrToken]; the
/// nurse (gate) or bus driver (stop) scans it.
class AuthorizedPerson {
  const AuthorizedPerson({
    required this.id,
    required this.name,
    this.relationship,
    this.phone,
    this.nationalId,
    this.photoUrl,
    this.qrToken,
    this.isActive = true,
    this.studentId,
    this.studentName,
  });

  final int id;
  final String name;
  final String? relationship;
  final String? phone;
  final String? nationalId;
  final String? photoUrl;
  final String? qrToken;
  final bool isActive;
  final int? studentId;
  final String? studentName;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }

  factory AuthorizedPerson.fromJson(Map<String, dynamic> j, {int? studentId, String? studentName}) => AuthorizedPerson(
        id: (j['id'] as num).toInt(),
        name: j['name'] as String? ?? '',
        relationship: j['relationship'] as String?,
        phone: j['phone'] as String?,
        nationalId: j['national_id'] as String?,
        photoUrl: j['photo_url'] as String?,
        qrToken: j['qr_token'] as String?,
        isActive: j['is_active'] as bool? ?? true,
        studentId: (j['student_id'] as num?)?.toInt() ?? studentId,
        studentName: studentName,
      );
}
