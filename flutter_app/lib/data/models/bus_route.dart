import 'bus_boarding_event.dart';
import 'student.dart';

/// A bus route, matching `BusRouteResource`. The detail call includes the
/// riders (with their stops) and the day's boarding events.
class BusRoute {
  const BusRoute({
    required this.id,
    this.schoolId,
    required this.name,
    this.driverId,
    this.driverName,
    this.driverPhone,
    this.busNumber,
    this.period,
    this.status,
    this.studentsCount,
    this.students = const [],
    this.events = const [],
  });

  final int id;
  final int? schoolId;
  final String name;
  final int? driverId;
  final String? driverName;
  final String? driverPhone;
  final String? busNumber;
  final String? period; // morning | afternoon

  /// scheduled | in_progress | completed
  final String? status;
  final int? studentsCount;
  final List<Student> students;
  final List<BusBoardingEvent> events;

  bool get inProgress => status == 'in_progress';
  bool get completed => status == 'completed';

  /// The latest event of a student on this route today, if any.
  BusBoardingEvent? lastEventFor(int studentId) {
    final mine = events.where((e) => e.studentId == studentId).toList();
    if (mine.isEmpty) return null;
    mine.sort((a, b) => (b.occurredAt ?? '').compareTo(a.occurredAt ?? ''));
    return mine.first;
  }

  factory BusRoute.fromJson(Map<String, dynamic> j) => BusRoute(
        id: (j['id'] as num).toInt(),
        schoolId: (j['school_id'] as num?)?.toInt(),
        name: j['name'] as String? ?? '',
        driverId: (j['driver_id'] as num?)?.toInt(),
        driverName: j['driver_name'] as String?,
        driverPhone: j['driver_phone'] as String?,
        busNumber: j['bus_number'] as String?,
        period: j['period'] as String?,
        status: j['status'] as String?,
        studentsCount: (j['students_count'] as num?)?.toInt(),
        students: (j['students'] as List? ?? const []).cast<Map<String, dynamic>>().map(Student.fromJson).toList(),
        events: (j['events'] as List? ?? const []).cast<Map<String, dynamic>>().map(BusBoardingEvent.fromJson).toList(),
      );
}
