/// A parent account of the school (nurse view), with the children linked to it.
class ParentAccount {
  const ParentAccount({required this.id, required this.name, this.email, this.phone, this.isActive = true, this.children = const []});

  final int id;
  final String name;
  final String? email;
  final String? phone;
  final bool isActive;
  final List<({int id, String name, String? grade, String? relationship})> children;

  factory ParentAccount.fromJson(Map<String, dynamic> j) => ParentAccount(
        id: (j['id'] as num).toInt(),
        name: j['name'] as String? ?? '',
        email: j['email'] as String?,
        phone: j['phone'] as String?,
        isActive: j['is_active'] as bool? ?? true,
        children: (j['children'] as List? ?? const [])
            .cast<Map<String, dynamic>>()
            .map((c) => (
                  id: (c['id'] as num).toInt(),
                  name: c['name'] as String? ?? '',
                  grade: c['grade']?.toString(),
                  relationship: c['relationship'] as String?,
                ))
            .toList(),
      );
}

/// An invitation code the nurse gives a parent to join for one child.
class ParentInvitation {
  const ParentInvitation({
    required this.id,
    required this.code,
    required this.studentId,
    this.studentName,
    required this.name,
    this.phone,
    this.email,
    this.relationship,
    this.acceptedAt,
    this.expiresAt,
    required this.status,
  });

  final int id;
  final String code;
  final int studentId;
  final String? studentName;
  final String name;
  final String? phone;
  final String? email;
  final String? relationship;
  final DateTime? acceptedAt;
  final DateTime? expiresAt;

  /// pending | accepted | expired
  final String status;

  factory ParentInvitation.fromJson(Map<String, dynamic> j) => ParentInvitation(
        id: (j['id'] as num).toInt(),
        code: j['code'] as String? ?? '',
        studentId: (j['student_id'] as num).toInt(),
        studentName: j['student_name'] as String?,
        name: j['name'] as String? ?? '',
        phone: j['phone'] as String?,
        email: j['email'] as String?,
        relationship: j['relationship'] as String?,
        acceptedAt: DateTime.tryParse(j['accepted_at'] as String? ?? '')?.toLocal(),
        expiresAt: DateTime.tryParse(j['expires_at'] as String? ?? '')?.toLocal(),
        status: j['status'] as String? ?? 'pending',
      );
}

/// Someone the signed-in user may write a message to.
class MessageRecipient {
  const MessageRecipient({required this.id, required this.name, required this.role, this.childNames = const []});

  final int id;
  final String name;
  final String role;
  final List<String> childNames;

  factory MessageRecipient.fromJson(Map<String, dynamic> j) => MessageRecipient(
        id: (j['id'] as num).toInt(),
        name: j['name'] as String? ?? '',
        role: j['role'] as String? ?? '',
        childNames: (j['children'] as List? ?? const []).map((c) => (c as Map)['name'] as String? ?? '').toList(),
      );
}

/// The user's school.
class SchoolInfo {
  const SchoolInfo({required this.id, required this.name, this.nameAr, this.region, this.address, this.phone, this.logoUrl, this.curriculum, this.ramadanMode = false});

  final int id;
  final String name;
  final String? nameAr;
  final String? region;
  final String? address;
  final String? phone;
  final String? logoUrl;
  final String? curriculum;
  final bool ramadanMode;

  factory SchoolInfo.fromJson(Map<String, dynamic> j) => SchoolInfo(
        id: (j['id'] as num).toInt(),
        name: j['name'] as String? ?? '',
        nameAr: j['name_ar'] as String?,
        region: j['region'] as String?,
        address: j['address'] as String?,
        phone: j['phone'] as String?,
        logoUrl: j['logo_url'] as String?,
        curriculum: j['curriculum'] as String?,
        ramadanMode: j['ramadan_mode'] as bool? ?? false,
      );
}
