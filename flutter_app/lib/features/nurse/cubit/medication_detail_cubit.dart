import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/data_state.dart';
import '../../../data/models/medication.dart';
import '../../../data/models/student.dart';
import '../../../data/repositories/medication_repository.dart';
import '../../../data/repositories/student_repository.dart';

class MedicationDetail {
  const MedicationDetail({required this.medication, this.student});

  final Medication medication;
  final Student? student;

  /// Name of the guardian who approved, when the student's guardians are known.
  String? get approvedByParentName {
    final id = medication.parentAuthorizedBy;
    if (id == null) return null;
    for (final g in student?.guardians ?? const <Guardian>[]) {
      if (g.id == id) return g.name;
    }
    return null;
  }
}

/// One medication with the nurse's actions. Every action returns null on
/// success or the server's message.
class MedicationDetailCubit extends Cubit<DataState<MedicationDetail>> {
  MedicationDetailCubit(this._repo, this._students, this._id) : super(const DataLoading()) {
    load();
  }

  final MedicationRepository _repo;
  final StudentRepository _students;
  final int _id;

  Future<void> load() async {
    emit(const DataLoading());
    try {
      final m = await _repo.show(_id);
      Student? s;
      try {
        s = await _students.show(m.studentId);
      } catch (_) {
        s = null; // The medication still shows without the student card.
      }
      emit(DataLoaded(MedicationDetail(medication: m, student: s)));
    } catch (e) {
      emit(DataError(MedicationRepository.messageFor(e)));
    }
  }

  Future<String?> _run(Future<Medication> Function() action) async {
    final current = state;
    try {
      await action();
      // Re-read so doses, administrations and the prescription are included.
      final m = await _repo.show(_id);
      final student = current is DataLoaded<MedicationDetail> ? current.data.student : null;
      emit(DataLoaded(MedicationDetail(medication: m, student: student)));
      return null;
    } catch (e) {
      return MedicationRepository.messageFor(e);
    }
  }

  Future<String?> approve() => _run(() => _repo.approve(_id));
  Future<String?> decline(String reason) => _run(() => _repo.decline(_id, reason));
  Future<String?> suspend(String reason) => _run(() => _repo.suspend(_id, reason));
  Future<String?> resume() => _run(() => _repo.resume(_id));

  Future<String?> notifyLowSupply() async {
    try {
      await _repo.notifyLowSupply(_id);
      return null;
    } catch (e) {
      return MedicationRepository.messageFor(e);
    }
  }
}
