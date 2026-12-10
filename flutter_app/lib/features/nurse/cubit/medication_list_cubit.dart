import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/data_state.dart';
import '../../../data/models/medication.dart';
import '../../../data/models/student.dart';
import '../../../data/repositories/medication_repository.dart';
import '../../../data/repositories/student_repository.dart';
import 'student_directory.dart';

/// Medications grouped by where they are in the Jordan hand-off.
class MedicationGroups {
  const MedicationGroups({required this.all, required this.students});

  final List<Medication> all;
  final Map<int, Student> students;

  List<Medication> get awaitingParent => all.where((m) => m.awaitsParent).toList();
  List<Medication> get awaitingNurse => all.where((m) => m.awaitsNurse).toList();
  List<Medication> get active => all.where((m) => m.isApproved).toList();
  List<Medication> get suspended => all.where((m) => m.isSuspended).toList();
  List<Medication> get declined => all.where((m) => m.isDeclined).toList();

  /// Pending medications whose `awaiting` is neither parent nor nurse.
  List<Medication> get otherPending => all.where((m) => m.isPending && !m.awaitsParent && !m.awaitsNurse).toList();
}

/// Loads every medication (all pages) plus the student names.
class MedicationListCubit extends Cubit<DataState<MedicationGroups>> {
  MedicationListCubit(this._repo, this._students) : super(const DataLoading()) {
    load();
  }

  final MedicationRepository _repo;
  final StudentRepository _students;

  Future<void> load() async {
    emit(const DataLoading());
    try {
      final meds = await _repo.list();
      final students = await loadStudentDirectory(_students);
      emit(DataLoaded(MedicationGroups(all: meds.items, students: students)));
    } catch (e) {
      emit(DataError(MedicationRepository.messageFor(e)));
    }
  }
}
