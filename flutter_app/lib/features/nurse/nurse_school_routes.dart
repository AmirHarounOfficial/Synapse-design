import 'package:go_router/go_router.dart';

import 'school/view/advisories_screen.dart';
import 'school/view/analytics_screen.dart';
import 'school/view/audit_log_screen.dart';
import 'school/view/bus_route_form_screen.dart';
import 'school/view/bus_route_riders_screen.dart';
import 'school/view/bus_routes_screen.dart';
import 'school/view/clinic_readiness_screen.dart';
import 'school/view/compose_message_screen.dart';
import 'school/view/concern_detail_screen.dart';
import 'school/view/concerns_screen.dart';
import 'school/view/invite_parent_screen.dart';
import 'school/view/legal_documents_screen.dart';
import 'school/view/message_detail_screen.dart';
import 'school/view/messages_screen.dart';
import 'school/view/parent_questions_screen.dart';
import 'school/view/parents_screen.dart';
import 'school/view/school_details_screen.dart';
import 'school/view/school_hub_screen.dart';
import 'school/view/staff_form_screen.dart';
import 'school/view/staff_screen.dart';
import 'school/view/student_form_screen.dart';
import 'school/view/student_import_screen.dart';
import 'school/view/student_promotion_screen.dart';
import 'school/view/students_screen.dart';

int _id(GoRouterState s) => int.tryParse(s.pathParameters['id'] ?? '') ?? 0;

/// Nurse routes for running the school (the work of the principal, vice
/// principal, secretary and counsellor in the Saudi app): `/nurse/school/...`.
/// Fixed paths come before `:id` paths so `new`, `compose`, etc. match first.
final List<RouteBase> nurseSchoolRoutes = [
  GoRoute(path: '/nurse/school', builder: (c, s) => const SchoolHubScreen()),

  // Students office
  GoRoute(path: '/nurse/school/students', builder: (c, s) => const SchoolStudentsScreen()),
  GoRoute(path: '/nurse/school/students/new', builder: (c, s) => const SchoolStudentFormScreen()),
  GoRoute(path: '/nurse/school/students/import', builder: (c, s) => const SchoolStudentImportScreen()),
  GoRoute(path: '/nurse/school/students/promote', builder: (c, s) => const SchoolStudentPromotionScreen()),
  GoRoute(path: '/nurse/school/students/:id/edit', builder: (c, s) => SchoolStudentFormScreen(studentId: _id(s))),

  // Parents
  GoRoute(path: '/nurse/school/parents', builder: (c, s) => const SchoolParentsScreen()),
  GoRoute(path: '/nurse/school/parents/invite', builder: (c, s) => const SchoolInviteParentScreen()),

  // Staff
  GoRoute(path: '/nurse/school/staff', builder: (c, s) => const SchoolStaffScreen()),
  GoRoute(path: '/nurse/school/staff/new', builder: (c, s) => const SchoolStaffFormScreen()),
  GoRoute(path: '/nurse/school/staff/:id/edit', builder: (c, s) => SchoolStaffFormScreen(staffId: _id(s))),

  // Bus routes
  GoRoute(path: '/nurse/school/bus-routes', builder: (c, s) => const SchoolBusRoutesScreen()),
  GoRoute(path: '/nurse/school/bus-routes/new', builder: (c, s) => const SchoolBusRouteFormScreen()),
  GoRoute(path: '/nurse/school/bus-routes/:id/edit', builder: (c, s) => SchoolBusRouteFormScreen(routeId: _id(s))),
  GoRoute(path: '/nurse/school/bus-routes/:id/riders', builder: (c, s) => SchoolBusRouteRidersScreen(routeId: _id(s))),

  // Messages and parent questions
  GoRoute(path: '/nurse/school/messages', builder: (c, s) => const SchoolMessagesScreen()),
  GoRoute(path: '/nurse/school/messages/compose', builder: (c, s) => const SchoolComposeMessageScreen()),
  GoRoute(path: '/nurse/school/messages/:id', builder: (c, s) => SchoolMessageDetailScreen(messageId: _id(s))),
  GoRoute(path: '/nurse/school/questions', builder: (c, s) => const SchoolParentQuestionsScreen()),
  GoRoute(
    path: '/nurse/school/questions/:id',
    builder: (c, s) => SchoolParentQuestionThreadScreen(conversationId: _id(s)),
  ),

  // Concern reports
  GoRoute(path: '/nurse/school/concerns', builder: (c, s) => const SchoolConcernsScreen()),
  GoRoute(path: '/nurse/school/concerns/:id', builder: (c, s) => SchoolConcernDetailScreen(incidentId: _id(s))),

  // Advisories
  GoRoute(path: '/nurse/school/advisories', builder: (c, s) => const SchoolAdvisoriesScreen()),
  GoRoute(path: '/nurse/school/advisories/new', builder: (c, s) => const SchoolNewAdvisoryScreen()),

  // Reports and records
  GoRoute(path: '/nurse/school/analytics', builder: (c, s) => const SchoolAnalyticsScreen()),
  GoRoute(path: '/nurse/school/readiness', builder: (c, s) => const SchoolClinicReadinessScreen()),
  GoRoute(path: '/nurse/school/audit-log', builder: (c, s) => const SchoolAuditLogScreen()),

  // School setup
  GoRoute(path: '/nurse/school/details', builder: (c, s) => const SchoolDetailsScreen()),
  GoRoute(path: '/nurse/school/legal', builder: (c, s) => const SchoolLegalDocumentsScreen()),
];
