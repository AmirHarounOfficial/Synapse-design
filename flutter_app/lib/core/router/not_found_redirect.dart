import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../auth/session.dart';

/// Shown for an unknown path: goes back to the user's home (or sign-in).
class NotFoundRedirect extends StatefulWidget {
  const NotFoundRedirect({super.key});

  @override
  State<NotFoundRedirect> createState() => _NotFoundRedirectState();
}

class _NotFoundRedirectState extends State<NotFoundRedirect> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.go(Session.user?.homeRoute ?? '/splash');
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}
