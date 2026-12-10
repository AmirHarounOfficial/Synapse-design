import 'authorized_person.dart';

/// An allergy recorded on a student.
class StudentAllergen {
  const StudentAllergen({this.id, required this.allergen, this.allergenAr, this.severity, this.notes});

  final int? id;
  final String allergen;
  final String? allergenAr;
  final String? severity; // mild | moderate | severe | life_threatening
  final String? notes;

  bool get isSevere => severity == 'severe' || severity == 'life_threatening';

  factory StudentAllergen.fromJson(Map<String, dynamic> j) => StudentAllergen(
        id: (j['id'] as num?)?.toInt(),
        allergen: j['allergen'] as String? ?? '',
        allergenAr: j['allergen_ar'] as String?,
        severity: j['severity'] as String?,
        notes: j['notes'] as String?,
      );
}

/// A parent linked to a student (only the nurse receives this list).
class Guardian {
  const Guardian({required this.id, required this.name, this.phone, this.email, this.relationship, this.isPrimary = false});

  final int id;
  final String name;
  final String? phone;
  final String? email;
  final String? relationship;
  final bool isPrimary;

  factory Guardian.fromJson(Map<String, dynamic> j) => Guardian(
        id: (j['id'] as num).toInt(),
        name: j['name'] as String? ?? '',
        phone: j['phone'] as String?,
        email: j['email'] as String?,
        relationship: j['relationship'] as String?,
        isPrimary: j['is_primary'] as bool? ?? false,
      );
}

/// A student, matching `StudentResource`. What is filled depends on the
/// caller: bus drivers do not receive health details or the national number.
class Student {
  const Student({
    required this.id,
    required this.schoolId,
    required this.name,
    this.nameAr,
    this.grade,
    this.section,
    this.nationalId,
    this.dateOfBirth,
    this.gender,
    this.photoUrl,
    this.bloodType,
    this.curriculum,
    this.medicalSummary,
    this.profileActive = true,
    this.allergens = const [],
    this.guardians = const [],
    this.authorizedPersons = const [],
    this.stopName,
    this.stopOrder,
  });

  final int id;
  final int schoolId;
  final String name;
  final String? nameAr;
  final String? grade;
  final String? section;
  final String? nationalId;
  final String? dateOfBirth;
  final String? gender;
  final String? photoUrl;
  final String? bloodType;
  final String? curriculum;
  final String? medicalSummary;
  final bool profileActive;
  final List<StudentAllergen> allergens;
  final List<Guardian> guardians;
  final List<AuthorizedPerson> authorizedPersons;

  /// Set when the student comes from a bus route (their stop on that route).
  final String? stopName;
  final int? stopOrder;

  bool get hasSevereAllergy => allergens.any((a) => a.isSevere);

  /// "4A" style class label.
  String get classLabel => [grade, section].whereType<String>().join();

  /// First-letter initials derived from the name (the API has no initials field).
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }

  factory Student.fromJson(Map<String, dynamic> j) => Student(
        id: (j['id'] as num).toInt(),
        schoolId: (j['school_id'] as num?)?.toInt() ?? 0,
        name: j['name'] as String? ?? '',
        nameAr: j['name_ar'] as String?,
        grade: j['grade']?.toString(),
        section: j['section'] as String?,
        nationalId: j['national_id'] as String?,
        dateOfBirth: j['date_of_birth'] as String?,
        gender: j['gender'] as String?,
        photoUrl: j['photo_url'] as String?,
        bloodType: j['blood_type'] as String?,
        curriculum: j['curriculum'] as String?,
        medicalSummary: j['medical_summary'] as String?,
        profileActive: j['profile_active'] as bool? ?? true,
        allergens: (j['allergens'] as List? ?? const []).cast<Map<String, dynamic>>().map(StudentAllergen.fromJson).toList(),
        guardians: (j['guardians'] as List? ?? const []).cast<Map<String, dynamic>>().map(Guardian.fromJson).toList(),
        authorizedPersons: (j['authorized_persons'] as List? ?? const [])
            .cast<Map<String, dynamic>>()
            .map((p) => AuthorizedPerson.fromJson(p))
            .toList(),
        stopName: j['stop_name'] as String?,
        stopOrder: (j['stop_order'] as num?)?.toInt(),
      );
}
