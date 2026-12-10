import '../../../data/models/student.dart';
import '../../../data/repositories/student_repository.dart';

/// Loads every student of the school (all pages) keyed by id, so lists that
/// only carry a `student_id` (medications, doses, pickups) can show names.
Future<Map<int, Student>> loadStudentDirectory(StudentRepository repo) async {
  final byId = <int, Student>{};
  var page = 1;
  while (true) {
    final res = await repo.list(page: page);
    for (final s in res.items) {
      byId[s.id] = s;
    }
    if (!res.hasMore || page >= 40) break;
    page++;
  }
  return byId;
}
