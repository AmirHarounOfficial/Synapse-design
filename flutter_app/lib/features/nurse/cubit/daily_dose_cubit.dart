import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/data_state.dart';
import '../../../data/models/dose_administration.dart';
import '../../../data/models/home_dose_report.dart';
import '../../../data/models/medication.dart';
import '../../../data/models/student.dart';
import '../../../data/repositories/care_repository.dart';
import '../../../data/repositories/medication_repository.dart';
import '../../../data/repositories/student_repository.dart';
import '../widgets/nurse_ui.dart';
import 'student_directory.dart';

/// One scheduled dose today (or an as-needed medication when [time] is null).
class ScheduledDose {
  const ScheduledDose({required this.medication, this.time, this.label, this.logged});

  final Medication medication;
  final String? time; // HH:mm
  final String? label;

  /// The dose already recorded for this slot today, if any.
  final DoseAdministration? logged;

  DateTime? get scheduledAt {
    final t = time;
    if (t == null) return null;
    final p = t.split(':');
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, int.tryParse(p[0]) ?? 0, p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0);
  }
}

class DailyDoseData {
  const DailyDoseData({
    required this.scheduled,
    required this.asNeeded,
    required this.homeReports,
    required this.administrations,
    required this.students,
  });

  final List<ScheduledDose> scheduled;
  final List<Medication> asNeeded;
  final List<HomeDoseReport> homeReports;
  final List<DoseAdministration> administrations;
  final Map<int, Student> students;

  /// Today's home-dose reports from the parent for this medication (or, when
  /// the parent did not pick the school medication, the same name and child).
  List<HomeDoseReport> homeDosesFor(Medication m) => homeReports
      .where((r) =>
          r.studentId == m.studentId &&
          (r.medicationId == m.id || (r.medicationId == null && r.medicationName.toLowerCase() == m.name.toLowerCase())))
      .toList();
}

const _weekdays = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

/// Today's dose plan: only medications that can be given ([Medication.canBeGiven]),
/// what was logged already, and the doses parents reported as given at home.
class DailyDoseCubit extends Cubit<DataState<DailyDoseData>> {
  DailyDoseCubit(this._meds, this._care, this._students) : super(const DataLoading()) {
    load();
  }

  final MedicationRepository _meds;
  final CareRepository _care;
  final StudentRepository _students;

  Future<void> load() async {
    emit(const DataLoading());
    try {
      final today = nurseToday();
      final meds = (await _meds.list()).items.where((m) => m.canBeGiven).toList();
      final logged = (await _meds.doseAdministrations(date: today)).items;
      final home = (await _care.homeDoseReports(date: today)).items;
      final students = await loadStudentDirectory(_students);

      final (:scheduled, :asNeeded) = todaysDosePlan(meds, logged);
      emit(DataLoaded(DailyDoseData(
        scheduled: scheduled,
        asNeeded: asNeeded,
        homeReports: home,
        administrations: logged,
        students: students,
      )));
    } catch (e) {
      emit(DataError(MedicationRepository.messageFor(e)));
    }
  }

  /// Records a dose; returns null on success or the server's message.
  Future<String?> logDose(Medication m, String status, {DateTime? scheduledFor, String? notes}) async {
    try {
      await _meds.logDose(
        medicationId: m.id,
        studentId: m.studentId,
        status: status,
        scheduledFor: scheduledFor?.toIso8601String(),
        notes: notes,
      );
      await load();
      return null;
    } catch (e) {
      return MedicationRepository.messageFor(e);
    }
  }

  Future<String?> acknowledge(HomeDoseReport r) async {
    try {
      await _care.acknowledgeHomeDose(r.id);
      await load();
      return null;
    } catch (e) {
      return CareRepository.messageFor(e);
    }
  }
}

/// Today's dose slots for medications that can be given, each joined to the
/// dose already logged for it; medications without fixed times are "as needed".
({List<ScheduledDose> scheduled, List<Medication> asNeeded}) todaysDosePlan(
  List<Medication> meds,
  List<DoseAdministration> logged,
) {
  final day = _weekdays[DateTime.now().weekday - 1];
  final scheduled = <ScheduledDose>[];
  final asNeeded = <Medication>[];
  for (final m in meds.where((m) => m.canBeGiven)) {
    if (m.doses.isEmpty) {
      asNeeded.add(m);
      continue;
    }
    for (final d in m.doses) {
      if (d.scheduledTime == null || (d.daysOfWeek.isNotEmpty && !d.daysOfWeek.contains(day))) continue;
      DoseAdministration? match;
      for (final a in logged) {
        if (a.medicationId == m.id && nurseTime(nurseParse(a.scheduledFor)) == d.scheduledTime) {
          match = a;
          break;
        }
      }
      scheduled.add(ScheduledDose(medication: m, time: d.scheduledTime, label: d.label, logged: match));
    }
  }
  scheduled.sort((a, b) => (a.time ?? '').compareTo(b.time ?? ''));
  return (scheduled: scheduled, asNeeded: asNeeded);
}
