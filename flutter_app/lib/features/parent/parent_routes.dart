import 'package:go_router/go_router.dart';

import '../../core/widgets/role_shell.dart';
import '../../data/models/authorized_person.dart';
import 'parent_app_tabs.dart';
import 'widgets/parent_ui.dart';
import 'view/parent_bus_screen.dart';
import 'view/parent_chat_screen.dart';
import 'view/parent_chatbot_assistant_screen.dart';
import 'view/parent_concerns_screen.dart';
import 'view/parent_document_upload_screen.dart';
import 'view/parent_health_screen.dart';
import 'view/parent_home_screen.dart';
import 'view/parent_medication_detail_screen.dart';
import 'view/parent_medication_form_screen.dart';
import 'view/parent_medications_screen.dart';
import 'view/parent_notifications_screen.dart';
import 'view/parent_onboarding_screens.dart';
import 'view/parent_pickups_screen.dart';
import 'view/parent_profile_screen.dart';
import 'view/parent_report_home_dose_screen.dart';

int _id(GoRouterState s, String name) => int.tryParse(s.pathParameters[name] ?? '') ?? 0;

AuthorizedPerson? _person(GoRouterState s) => s.extra is AuthorizedPerson ? s.extra as AuthorizedPerson : null;

/// Parent routes.
///
/// - `/parent/app/...`: the signed-in parent app. The five tab screens sit in
///   a [RoleShell] with the bottom bar; the other screens open full screen.
/// - `/parent/onboarding/...`: joining with an invitation code. Public (the
///   router lets signed-out users open it); the steps after the account is
///   created need the session the account step starts.
final List<RouteBase> parentRoutes = [
  ShellRoute(
    builder: (c, s, child) => RoleShell(tabs: parentAppTabs, child: child),
    routes: [
      GoRoute(path: '/parent/app/home', builder: (c, s) => LanguageScope(child: const ParentHomeScreen())),
      GoRoute(
        path: '/parent/app/health',
        builder: (c, s) => LanguageScope(child: ParentHealthScreen(initialTab: s.uri.queryParameters['tab'])),
      ),
      GoRoute(path: '/parent/app/medications', builder: (c, s) => LanguageScope(child: const ParentMedicationsScreen())),
      GoRoute(path: '/parent/app/pickups', builder: (c, s) => LanguageScope(child: const ParentPickupsScreen())),
      GoRoute(path: '/parent/app/chat', builder: (c, s) => LanguageScope(child: const ParentChatScreen())),
    ],
  ),

  // Full-screen parent screens.
  GoRoute(path: '/parent/app/medications/new', builder: (c, s) => LanguageScope(child: const ParentMedicationFormScreen())),
  GoRoute(
    path: '/parent/app/medications/:id',
    builder: (c, s) => LanguageScope(child: ParentMedicationDetailScreen(medicationId: _id(s, 'id'))),
  ),
  GoRoute(path: '/parent/app/report-home-dose', builder: (c, s) => LanguageScope(child: const ParentReportHomeDoseScreen())),
  GoRoute(path: '/parent/app/documents/upload', builder: (c, s) => LanguageScope(child: const ParentDocumentUploadScreen())),
  GoRoute(path: '/parent/app/pickups/new', builder: (c, s) => LanguageScope(child: const ParentPickupFormScreen())),
  GoRoute(
    path: '/parent/app/pickups/:id/edit',
    builder: (c, s) => LanguageScope(child: ParentPickupFormScreen(personId: _id(s, 'id'), person: _person(s))),
  ),
  GoRoute(
    path: '/parent/app/pickups/:id/qr',
    builder: (c, s) => LanguageScope(child: ParentPickupQrScreen(personId: _id(s, 'id'), person: _person(s))),
  ),
  GoRoute(path: '/parent/app/bus', builder: (c, s) => LanguageScope(child: const ParentBusScreen())),
  GoRoute(path: '/parent/app/chat/new-message', builder: (c, s) => LanguageScope(child: const ParentComposeScreen(question: false))),
  GoRoute(path: '/parent/app/chat/new-question', builder: (c, s) => LanguageScope(child: const ParentComposeScreen(question: true))),
  GoRoute(
    path: '/parent/app/chat/messages/:id',
    builder: (c, s) => LanguageScope(child: ParentMessageThreadScreen(messageId: _id(s, 'id'))),
  ),
  GoRoute(
    path: '/parent/app/chat/questions/:id',
    builder: (c, s) => LanguageScope(child: ParentQuestionThreadScreen(conversationId: _id(s, 'id'))),
  ),
  GoRoute(path: '/parent/app/chatbot-assistant', builder: (c, s) => LanguageScope(child: const ParentChatbotAssistantScreen())),
  GoRoute(path: '/parent/app/notifications', builder: (c, s) => LanguageScope(child: const ParentNotificationsScreen())),
  GoRoute(path: '/parent/app/profile', builder: (c, s) => LanguageScope(child: const ParentProfileScreen())),
  GoRoute(path: '/parent/app/concerns', builder: (c, s) => LanguageScope(child: const ParentConcernsScreen())),
  GoRoute(path: '/parent/app/concerns/new', builder: (c, s) => LanguageScope(child: const ParentConcernFormScreen())),

  // Onboarding with an invitation code.
  GoRoute(path: '/parent/onboarding', redirect: (c, s) => '/parent/onboarding/code'),
  GoRoute(path: '/parent/onboarding/code', builder: (c, s) => const ParentOnboardingCodeScreen()),
  GoRoute(path: '/parent/onboarding/account', builder: (c, s) => const ParentOnboardingAccountScreen()),
  GoRoute(
    path: '/parent/onboarding/privacy',
    builder: (c, s) => ParentOnboardingPrivacyScreen(review: s.uri.queryParameters['review'] == '1'),
  ),
  GoRoute(path: '/parent/onboarding/emergency-consent', builder: (c, s) => const ParentOnboardingConsentScreen()),
  GoRoute(path: '/parent/onboarding/documents', builder: (c, s) => const ParentOnboardingDocumentsScreen()),
  GoRoute(path: '/parent/onboarding/authorized-pickups', builder: (c, s) => const ParentOnboardingPickupsScreen()),
  GoRoute(path: '/parent/onboarding/complete', builder: (c, s) => const ParentOnboardingCompleteScreen()),
];
