import 'authorized_person.dart';
import 'student.dart';

/// Handing a child over, matching `PickupResource`: at the school gate (by the
/// nurse) or at a bus stop (by the driver).
class Pickup {
  const Pickup({
    required this.id,
    required this.studentId,
    this.authorizedPersonId,
    this.handledBy,
    this.handlerName,
    this.method,
    required this.status,
    this.location,
    this.busRouteId,
    this.stopName,
    this.releasedAt,
    this.createdAt,
    this.notes,
    this.student,
    this.authorizedPerson,
  });

  final int id;
  final int studentId;
  final int? authorizedPersonId;
  final int? handledBy;
  final String? handlerName;
  final String? method; // qr | manual

  /// pending | verified | released | denied | no_show
  final String status;

  /// gate | bus_stop
  final String? location;
  final int? busRouteId;
  final String? stopName;
  final String? releasedAt;
  final String? createdAt;
  final String? notes;
  final Student? student;
  final AuthorizedPerson? authorizedPerson;

  bool get isReleased => status == 'released';
  bool get isVerified => status == 'verified';
  bool get isPending => status == 'pending';
  bool get isDenied => status == 'denied';
  bool get isNoShow => status == 'no_show';
  bool get isQr => method == 'qr';
  bool get atBusStop => location == 'bus_stop';

  factory Pickup.fromJson(Map<String, dynamic> j) {
    final studentJson = j['student'];
    final student = studentJson is Map<String, dynamic> && studentJson.isNotEmpty ? Student.fromJson(studentJson) : null;
    final personJson = j['authorized_person'];
    final person = personJson is Map<String, dynamic> && personJson.isNotEmpty
        ? AuthorizedPerson.fromJson(personJson, studentId: (j['student_id'] as num?)?.toInt(), studentName: student?.name)
        : null;
    return Pickup(
      id: (j['id'] as num).toInt(),
      studentId: (j['student_id'] as num?)?.toInt() ?? 0,
      authorizedPersonId: (j['authorized_person_id'] as num?)?.toInt(),
      handledBy: (j['handled_by'] as num?)?.toInt(),
      handlerName: j['handler_name'] as String?,
      method: j['method'] as String?,
      status: j['status'] as String? ?? 'pending',
      location: j['location'] as String?,
      busRouteId: (j['bus_route_id'] as num?)?.toInt(),
      stopName: j['stop_name'] as String?,
      releasedAt: j['released_at'] as String?,
      createdAt: j['created_at'] as String?,
      notes: j['notes'] as String?,
      student: student,
      authorizedPerson: person,
    );
  }
}
