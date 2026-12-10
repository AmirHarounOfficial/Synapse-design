import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/di/service_locator.dart';
import '../../core/widgets/role_shell.dart';
import '../../data/repositories/bus_repository.dart';
import '../../data/repositories/pickup_repository.dart';
import 'bus_tabs.dart';
import 'cubit/bus_day_cubit.dart';
import 'view/bus_early_dismissal_screen.dart';
import 'view/bus_handover_screen.dart';
import 'view/bus_history_screen.dart';
import 'view/bus_messages_screen.dart';
import 'view/bus_notifications_screen.dart';
import 'view/bus_report_form_screen.dart';
import 'view/bus_reports_screen.dart';
import 'view/bus_route_screen.dart';
import 'view/bus_scan_screen.dart';
import 'view/bus_settings_screen.dart';

/// Bus driver routes. All live inside the role shell (bottom nav); one
/// [BusDayCubit] is shared by the tabs so the selected route is the same
/// on the Route and Hand-over tabs.
final List<RouteBase> busRoutes = [
  ShellRoute(
    builder: (c, s, child) => BlocProvider(
      create: (_) => BusDayCubit(sl<BusRepository>(), sl<PickupRepository>()),
      child: RoleShell(tabs: busTabs, child: child),
    ),
    routes: [
      GoRoute(path: '/bus/route', builder: (c, s) => const BusRouteScreen()),
      GoRoute(path: '/bus/handover', builder: (c, s) => const BusHandoverScreen()),
      GoRoute(
        path: '/bus/handover/scan',
        builder: (c, s) {
          final extra = s.extra is Map<String, dynamic> ? s.extra! as Map<String, dynamic> : const <String, dynamic>{};
          final routeId = extra['routeId'] as int?;
          // Opened without a route (e.g. a reload): go back to the hand-over list.
          if (routeId == null) return const BusHandoverScreen();
          return BusScanScreen(
            routeId: routeId,
            stopName: extra['stopName'] as String?,
            expectedStudentId: extra['studentId'] as int?,
            expectedStudentName: extra['studentName'] as String?,
          );
        },
      ),
      GoRoute(path: '/bus/early-dismissal', builder: (c, s) => const BusEarlyDismissalScreen()),
      GoRoute(path: '/bus/reports', builder: (c, s) => const BusReportsScreen()),
      GoRoute(path: '/bus/reports/new', builder: (c, s) => const BusReportFormScreen()),
      // Old path kept so existing links still work.
      GoRoute(path: '/bus/report-bias', redirect: (c, s) => '/bus/reports/new'),
      GoRoute(path: '/bus/messages', builder: (c, s) => const BusMessagesScreen()),
      GoRoute(path: '/bus/messages/new', builder: (c, s) => const BusComposeMessageScreen()),
      GoRoute(
        path: '/bus/messages/:id',
        builder: (c, s) {
          final id = int.tryParse(s.pathParameters['id'] ?? '');
          return id == null ? const BusMessagesScreen() : BusMessageDetailScreen(id: id);
        },
      ),
      GoRoute(path: '/bus/notifications', builder: (c, s) => const BusNotificationsScreen()),
      GoRoute(path: '/bus/history', builder: (c, s) => const BusHistoryScreen()),
      GoRoute(path: '/bus/settings', builder: (c, s) => const BusSettingsScreen()),
    ],
  ),
];
