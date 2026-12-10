import 'package:flutter/foundation.dart';

import '../../data/models/auth_user.dart';

/// The signed-in user. Set after login or when the splash restores a token;
/// cleared on logout or when the server rejects the token. The router reads
/// it to keep each role inside its own screens.
abstract final class Session {
  static final ValueNotifier<AuthUser?> current = ValueNotifier<AuthUser?>(null);

  static AuthUser? get user => current.value;

  static void signIn(AuthUser user) => current.value = user;

  static void signOut() => current.value = null;
}
