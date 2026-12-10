import 'package:go_router/go_router.dart';

import 'view/login_screen.dart';
import 'view/splash_screen.dart';

/// Sign-in routes (full-screen, no bottom bar).
final List<RouteBase> authRoutes = [
  GoRoute(path: '/splash', builder: (c, s) => const SplashScreen()),
  GoRoute(path: '/login', builder: (c, s) => const LoginScreen()),
];
