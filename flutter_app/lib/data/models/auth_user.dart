import 'package:equatable/equatable.dart';

/// A child of a parent account, as returned in `user.children`.
class ChildSummary extends Equatable {
  const ChildSummary({required this.id, required this.name, this.nameAr, this.grade, this.section, this.photoUrl, this.relationship});

  final int id;
  final String name;
  final String? nameAr;
  final String? grade;
  final String? section;
  final String? photoUrl;
  final String? relationship;

  factory ChildSummary.fromJson(Map<String, dynamic> json) => ChildSummary(
        id: json['id'] as int,
        name: json['name'] as String? ?? '',
        nameAr: json['name_ar'] as String?,
        grade: json['grade']?.toString(),
        section: json['section'] as String?,
        photoUrl: json['photo_url'] as String?,
        relationship: json['relationship'] as String?,
      );

  @override
  List<Object?> get props => [id];
}

/// Authenticated user returned by `/api/auth/login` and `/api/auth/me`.
///
/// SchooKeep Jordan has three roles: `nurse`, `parent` and `bus_driver`.
class AuthUser extends Equatable {
  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.nameAr,
    this.phone,
    this.schoolId,
    this.schoolName,
    this.schoolNameAr,
    this.title,
    this.avatarUrl,
    this.locale,
    this.children = const [],
    this.privacyAcceptedAt,
    this.privacyVersion,
  });

  final int id;
  final String name;
  final String? nameAr;
  final String email;
  final String role;
  final String? phone;
  final int? schoolId;
  final String? schoolName;
  final String? schoolNameAr;
  final String? title;
  final String? avatarUrl;
  final String? locale;
  final List<ChildSummary> children;
  final DateTime? privacyAcceptedAt;
  final String? privacyVersion;

  bool get isNurse => role == 'nurse';
  bool get isParent => role == 'parent';
  bool get isDriver => role == 'bus_driver';

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final school = json['school'] as Map<String, dynamic>?;
    return AuthUser(
      id: json['id'] as int,
      name: json['name'] as String? ?? '',
      nameAr: json['name_ar'] as String?,
      email: json['email'] as String? ?? '',
      role: json['role'] as String? ?? '',
      phone: json['phone'] as String?,
      schoolId: json['school_id'] as int?,
      schoolName: school?['name'] as String?,
      schoolNameAr: school?['name_ar'] as String?,
      title: json['title'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      locale: json['locale'] as String?,
      children: (json['children'] as List? ?? const [])
          .map((c) => ChildSummary.fromJson(c as Map<String, dynamic>))
          .toList(),
      privacyAcceptedAt: DateTime.tryParse(json['privacy_accepted_at'] as String? ?? ''),
      privacyVersion: json['privacy_version'] as String?,
    );
  }

  /// The first screen of this user's role.
  String get homeRoute => switch (role) {
        'nurse' => '/nurse/dashboard',
        'parent' => '/parent/app/home',
        'bus_driver' => '/bus/route',
        _ => '/login',
      };

  /// Path prefix of the screens this role may open.
  String get routePrefix => switch (role) {
        'nurse' => '/nurse',
        'parent' => '/parent',
        'bus_driver' => '/bus',
        _ => '/login',
      };

  @override
  List<Object?> get props => [id, email, role, schoolId, children];
}
