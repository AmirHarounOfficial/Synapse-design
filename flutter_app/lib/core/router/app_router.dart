import 'package:go_router/go_router.dart';

import '../../features/auth/auth_routes.dart';
import '../../features/bus/bus_routes.dart';
import '../../features/nurse/nurse_routes.dart';
import '../../features/parent/parent_routes.dart';
import '../../features/system/system_routes.dart';
import '../auth/session.dart';
import 'not_found_redirect.dart';

/// Screens anyone may open without signing in.
const _publicPrefixes = ['/splash', '/login', '/parent/onboarding', '/system/session-expiry'];

/// Paths every signed-in role may open (shared overlays).
const _sharedPrefixes = ['/system'];

bool _startsWithAny(String path, List<String> prefixes) =>
    prefixes.any((p) => path == p || path.startsWith('$p/'));

/// App route graph. Each of the three roles owns a `<role>_routes.dart`.
///
/// The redirect keeps a signed-in user inside their own role's screens (a
/// parent cannot open `/nurse/...` by typing the path) and sends signed-out
/// users to the login screen. The server enforces the same rules.
final appRouter = GoRouter(
  initialLocation: '/splash',
  refreshListenable: Session.current,
  redirect: (context, state) {
    final path = state.uri.path;
    final user = Session.user;
    if (path == '/') return user?.homeRoute ?? '/splash';
    if (_startsWithAny(path, _publicPrefixes)) return null;
    if (user == null) return '/splash';
    if (_startsWithAny(path, _sharedPrefixes)) return null;
    if (!_startsWithAny(path, [user.routePrefix])) return user.homeRoute;
    return null;
  },
  routes: [
    ...authRoutes,
    ...nurseRoutes,
    ...parentRoutes,
    ...busRoutes,
    ...systemRoutes,
  ],
  errorBuilder: (c, s) => const NotFoundRedirect(),
);
