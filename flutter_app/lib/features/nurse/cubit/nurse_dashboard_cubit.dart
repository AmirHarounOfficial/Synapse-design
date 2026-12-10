import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/data_state.dart';
import '../../../data/models/weather_advisory.dart';
import '../../../data/repositories/analytics_repository.dart';
import '../../../data/repositories/bias_incident_repository.dart';
import '../../../data/repositories/care_repository.dart';
import '../../../data/repositories/medication_repository.dart';
import '../../../data/repositories/notification_repository.dart';
import '../../../data/repositories/system_repository.dart';
import '../widgets/nurse_ui.dart';
import 'daily_dose_cubit.dart';

/// Counts for the nurse Home screen. A null count means that source could
/// not be loaded (the tile then shows "—" instead of failing the screen).
class NurseDashboardData {
  const NurseDashboardData({
    required this.awaitingNurse,
    required this.awaitingParent,
    required this.dosesDue,
    required this.dosesLeftToday,
    required this.homeDosesToAcknowledge,
    required this.openEarlyDismissals,
    required this.clinicVisitsToday,
    required this.openConcerns,
    required this.lowSupply,
    required this.pendingDocuments,
    required this.openConsents,
    required this.unreadNotifications,
    this.advisory,
  });

  final int awaitingNurse;
  final int awaitingParent;

  /// Scheduled doses whose time has passed and that are not logged yet.
  final int dosesDue;
  final int dosesLeftToday;
  final int? homeDosesToAcknowledge;
  final int? openEarlyDismissals;
  final int? clinicVisitsToday;
  final int? openConcerns;
  final int lowSupply;
  final int? pendingDocuments;
  final int? openConsents;
  final int? unreadNotifications;
  final WeatherAdvisory? advisory;
}

class NurseDashboardCubit extends Cubit<DataState<NurseDashboardData>> {
  NurseDashboardCubit(this._meds, this._care, this._analytics, this._concerns, this._system, this._notifications)
      : super(const DataLoading()) {
    load();
  }

  final MedicationRepository _meds;
  final CareRepository _care;
  final AnalyticsRepository _analytics;
  final BiasIncidentRepository _concerns;
  final SystemRepository _system;
  final NotificationRepository _notifications;

  static Future<T?> _optional<T>(Future<T> f) async {
    try {
      return await f;
    } catch (_) {
      return null;
    }
  }

  static int? _int(Map<String, dynamic>? m, String key) => (m?[key] as num?)?.toInt();

  Future<void> load() async {
    emit(const DataLoading());
    try {
      final today = nurseToday();
      // Medications and today's doses are required; the rest is best effort.
      final meds = (await _meds.list()).items;
      final logged = (await _meds.doseAdministrations(date: today)).items;
      final overviewF = _optional(_analytics.overview());
      final homeF = _optional(_care.homeDoseReports(date: today, acknowledged: false));
      final dismissalsF = _optional(_care.earlyDismissals(date: today));
      final concernsF = _optional(_concerns.list());
      final advisoryF = _optional(_system.activeAdvisory());
      final unreadF = _optional(_notifications.unreadCount());
      final overview = await overviewF;
      final home = await homeF;
      final dismissals = await dismissalsF;
      final concerns = await concernsF;

      final plan = todaysDosePlan(meds, logged);
      final now = DateTime.now();
      final open = plan.scheduled.where((s) => s.logged == null).toList();

      emit(DataLoaded(NurseDashboardData(
        awaitingNurse: meds.where((m) => m.awaitsNurse).length,
        awaitingParent: meds.where((m) => m.awaitsParent).length,
        dosesDue: open.where((s) => s.scheduledAt?.isBefore(now) ?? false).length,
        dosesLeftToday: open.length,
        homeDosesToAcknowledge: home?.items.length,
        openEarlyDismissals: dismissals?.items.where((d) => d.isOpen).length,
        clinicVisitsToday: _int(overview, 'clinic_visits_today'),
        openConcerns: concerns?.where((c) => c.status != 'resolved').length,
        lowSupply: meds.where((m) => m.isLowSupply && !m.isDeclined).length,
        pendingDocuments: _int(overview, 'pending_documents'),
        openConsents: _int(overview, 'open_emergency_consents'),
        unreadNotifications: await unreadF,
        advisory: await advisoryF,
      )));
    } catch (e) {
      emit(DataError(MedicationRepository.messageFor(e)));
    }
  }
}
