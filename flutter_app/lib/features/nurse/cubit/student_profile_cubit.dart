import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/data_state.dart';
import '../../../data/models/activity_restriction.dart';
import '../../../data/models/clinic_visit.dart';
import '../../../data/models/medication.dart';
import '../../../data/models/student.dart';
import '../../../data/repositories/care_repository.dart';
import '../../../data/repositories/clinic_repository.dart';
import '../../../data/repositories/medication_repository.dart';
import '../../../data/repositories/student_repository.dart';

class StudentProfile {
  const StudentProfile({
    required this.student,
    required this.medications,
    required this.restrictions,
    required this.visits,
  });

  final Student student;
  final List<Medication> medications;
  final List<ActivityRestriction> restrictions;
  final List<ClinicVisit> visits;
}

/// A student's health record for the nurse, with the record's write actions.
/// Every action returns null on success or the server's message.
class StudentProfileCubit extends Cubit<DataState<StudentProfile>> {
  StudentProfileCubit(this._students, this._meds, this._care, this._clinic, this.studentId) : super(const DataLoading()) {
    load();
  }

  final StudentRepository _students;
  final MedicationRepository _meds;
  final CareRepository _care;
  final ClinicRepository _clinic;
  final int studentId;

  Future<void> load({bool quiet = false}) async {
    if (!quiet) emit(const DataLoading());
    try {
      final student = await _students.show(studentId);
      final meds = await _meds.forStudent(studentId);
      final restrictions = (await _care.restrictions(studentId: studentId)).items;
      final visits = (await _clinic.listVisits(studentId: studentId)).items;
      emit(DataLoaded(StudentProfile(student: student, medications: meds, restrictions: restrictions, visits: visits)));
    } catch (e) {
      emit(DataError(StudentRepository.messageFor(e)));
    }
  }

  Future<String?> _run(Future<void> Function() action, String Function(Object) message) async {
    try {
      await action();
      await load(quiet: true);
      return null;
    } catch (e) {
      return message(e);
    }
  }

  Future<String?> addAllergen({required String allergen, String? allergenAr, required String severity, String? notes}) => _run(
      () => _students.addAllergen(studentId, allergen: allergen, allergenAr: allergenAr, severity: severity, notes: notes),
      StudentRepository.messageFor);

  Future<String?> removeAllergen(int id) => _run(() => _students.removeAllergen(id), StudentRepository.messageFor);

  Future<String?> removeGuardian(int userId) => _run(() => _students.removeGuardian(studentId, userId), StudentRepository.messageFor);

  Future<String?> addRestriction({required String type, required String reason, String? startsOn, String? endsOn}) => _run(
      () => _care.createRestriction(studentId: studentId, type: type, reason: reason, startsOn: startsOn, endsOn: endsOn),
      CareRepository.messageFor);

  Future<String?> endRestriction(int id) => _run(() => _care.updateRestriction(id, {'active': false}), CareRepository.messageFor);
}
