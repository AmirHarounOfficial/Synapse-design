import 'package:go_router/go_router.dart';

import '../../core/widgets/role_shell.dart';
import 'nurse_school_routes.dart';
import 'nurse_tabs.dart';
import 'view/clinic_visit_detail_screen.dart';
import 'view/clinic_visit_list_screen.dart';
import 'view/daily_dose_view_screen.dart';
import 'view/document_review_queue_screen.dart';
import 'view/document_viewer_screen.dart';
import 'view/early_dismissals_screen.dart';
import 'view/emergency_consent_request_screen.dart';
import 'view/emergency_escalation_screen.dart';
import 'view/gate/gate_manual_screen.dart';
import 'view/gate/gate_pickup_screen.dart';
import 'view/gate/gate_scan_screen.dart';
import 'view/gate/gate_screen.dart';
import 'view/low_supply_alert_screen.dart';
import 'view/medication_form_screen.dart';
import 'view/new_clinic_visit_screen.dart';
import 'view/nurse_dashboard_screen.dart';
import 'view/nurse_medication_detail_screen.dart';
import 'view/nurse_medications_screen.dart';
import 'view/nurse_notifications_screen.dart';
import 'view/nurse_pharmacy_inventory_screen.dart';
import 'view/nurse_reports_screen.dart';
import 'view/nurse_settings_screen.dart';
import 'view/student_health_profile_screen.dart';
import 'view/student_inventory_directory_screen.dart';
import 'view/student_search_screen.dart';

int? _q(GoRouterState s, String key) => int.tryParse(s.uri.queryParameters[key] ?? '');

/// All nurse routes, inside the role shell (bottom nav). The school-running
/// screens (`/nurse/school/...`) come from [nurseSchoolRoutes].
final List<RouteBase> nurseRoutes = [
  ShellRoute(
    builder: (c, s, child) => RoleShell(tabs: nurseTabs, child: child),
    routes: [
      GoRoute(path: '/nurse/dashboard', builder: (c, s) => const NurseDashboardScreen()),
      GoRoute(path: '/nurse/notifications', builder: (c, s) => const NurseNotificationsScreen()),
      GoRoute(path: '/nurse/settings', builder: (c, s) => const NurseSettingsScreen()),
      GoRoute(path: '/nurse/reports', builder: (c, s) => const NurseReportsScreen()),

      // Medications
      GoRoute(path: '/nurse/medications', builder: (c, s) => const NurseMedicationsScreen()),
      GoRoute(path: '/nurse/daily-doses', builder: (c, s) => const DailyDoseViewScreen()),
      GoRoute(path: '/nurse/medications/inventory', builder: (c, s) => const NursePharmacyInventoryScreen()),
      GoRoute(path: '/nurse/medications/student-inventory', builder: (c, s) => const StudentInventoryDirectoryScreen()),
      GoRoute(path: '/nurse/medications/low-supply', builder: (c, s) => const LowSupplyAlertScreen()),
      GoRoute(path: '/nurse/medications/add', builder: (c, s) => AddMedicationScreen(studentId: _q(s, 'student_id'))),
      // Older path of the add flow, kept so existing links still work.
      GoRoute(path: '/nurse/medications/add/step1', builder: (c, s) => AddMedicationScreen(studentId: _q(s, 'student_id'))),
      GoRoute(path: '/nurse/medications/:id', builder: (c, s) => NurseMedicationDetailScreen(id: s.pathParameters['id'] ?? '')),
      GoRoute(path: '/nurse/medications/:id/edit', builder: (c, s) => EditMedicationScreen(id: s.pathParameters['id'] ?? '')),

      // Students
      GoRoute(path: '/nurse/students', builder: (c, s) => const StudentSearchScreen()),
      GoRoute(
        path: '/nurse/students/:id/inventory',
        builder: (c, s) => NursePharmacyInventoryScreen(studentId: int.tryParse(s.pathParameters['id'] ?? '') ?? -1),
      ),
      GoRoute(path: '/nurse/students/:id', builder: (c, s) => StudentHealthProfileScreen(id: s.pathParameters['id'] ?? '')),
      GoRoute(path: '/nurse/early-dismissals', builder: (c, s) => const EarlyDismissalsScreen()),

      // Clinic
      GoRoute(path: '/nurse/clinic', builder: (c, s) => const ClinicVisitListScreen()),
      GoRoute(path: '/nurse/clinic/new-visit', builder: (c, s) => NewClinicVisitScreen(studentId: _q(s, 'student_id'))),
      GoRoute(path: '/nurse/clinic/visit/:id', builder: (c, s) => ClinicVisitDetailScreen(id: s.pathParameters['id'] ?? '')),
      GoRoute(
        path: '/nurse/clinic/emergency-consent',
        builder: (c, s) => EmergencyConsentRequestScreen(studentId: _q(s, 'student_id'), visitId: _q(s, 'visit_id')),
      ),
      GoRoute(path: '/nurse/clinic/emergency-escalation', builder: (c, s) => EmergencyEscalationScreen(visitId: _q(s, 'visit_id'))),

      // Documents (parent uploads, prescriptions included)
      GoRoute(path: '/nurse/documents/review', builder: (c, s) => const DocumentReviewQueueScreen()),
      GoRoute(path: '/nurse/documents/review/:id', builder: (c, s) => DocumentViewerScreen(id: s.pathParameters['id'] ?? '')),

      // School gate
      GoRoute(path: '/nurse/gate', builder: (c, s) => const GateScreen()),
      GoRoute(path: '/nurse/gate/scan', builder: (c, s) => const GateScanScreen()),
      GoRoute(path: '/nurse/gate/manual', builder: (c, s) => const GateManualScreen()),
      GoRoute(path: '/nurse/gate/pickup/:id', builder: (c, s) => GatePickupScreen(id: s.pathParameters['id'] ?? '')),

      ...nurseSchoolRoutes,
    ],
  ),
];
