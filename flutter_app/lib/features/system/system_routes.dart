import 'package:go_router/go_router.dart';

import 'view/ramadan_mode_screen.dart';
import 'view/sys_consent_pending_screen.dart';
import 'view/sys_session_expiry_screen.dart';
import 'view/sys_weather_advisory_screen.dart';

/// Full-screen system states shared by all roles, outside any role shell.
/// (`/system/session-expiry` is public; the others need a signed-in user.)
final List<RouteBase> systemRoutes = [
  GoRoute(path: '/system/weather-advisory', builder: (c, s) => const SysWeatherAdvisoryScreen()),
  GoRoute(path: '/system/consent-pending', builder: (c, s) => const SysConsentPendingScreen()),
  GoRoute(path: '/system/session-expiry', builder: (c, s) => const SysSessionExpiryScreen()),
  GoRoute(path: '/system/ramadan', builder: (c, s) => const RamadanModeScreen()),
];
