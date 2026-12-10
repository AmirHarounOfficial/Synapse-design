import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/auth/session.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/data/auth_repository.dart';

/// `/system/session-expiry` (public): shown when the server no longer accepts
/// the sign-in. Clears what is left of the session and sends the user back to
/// the sign-in screen. Health records stay protected on a shared or lost phone.
class SysSessionExpiryScreen extends StatefulWidget {
  const SysSessionExpiryScreen({super.key});

  @override
  State<SysSessionExpiryScreen> createState() => _SysSessionExpiryScreenState();
}

class _SysSessionExpiryScreenState extends State<SysSessionExpiryScreen> {
  bool _signingOut = false;

  @override
  void initState() {
    super.initState();
    // Clear the stored token if a user is still recorded as signed in.
    if (Session.user != null) _signOut(navigate: false);
  }

  Future<void> _signOut({bool navigate = true}) async {
    setState(() => _signingOut = true);
    try {
      await sl<AuthRepository>().logout();
    } catch (_) {
      // The session is cleared locally whatever the server answers.
    }
    if (!mounted) return;
    setState(() => _signingOut = false);
    if (navigate) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    return SchooKeepScaffold(
      showAiButton: false,
      scrollable: true,
      body: Padding(
        padding: const EdgeInsets.fromLTRB(24, 80, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(color: SchooKeepColors.brandGreenLight, shape: BoxShape.circle),
                child: const Icon(LucideIcons.lock, size: 32, color: SchooKeepColors.primary),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              context.tr(en: 'Your session has ended', ar: 'انتهت جلستك'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: SchooKeepColors.textPrimary),
            ),
            const SizedBox(height: 10),
            Text(
              context.tr(
                en: 'To protect students\' health information, SchooKeep signs you out after a period without activity or when your account changes. Please sign in again.',
                ar: 'لحماية المعلومات الصحية للطلاب، يُخرجك SchooKeep من حسابك بعد فترة دون نشاط أو عند تغيّر حسابك. يُرجى تسجيل الدخول مجدداً.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, height: 1.5, color: SchooKeepColors.textSecondary),
            ),
            const SizedBox(height: 28),
            _signingOut
                ? const Center(child: CircularProgressIndicator(color: SchooKeepColors.primary))
                : SchooKeepButton(
                    label: context.tr(en: 'Sign in again', ar: 'تسجيل الدخول مجدداً'),
                    icon: LucideIcons.logIn,
                    onPressed: () => _signOut(),
                  ),
            const SizedBox(height: 16),
            Text(
              context.tr(
                en: 'Forgot your password? Ask the school nurse to reset it.',
                ar: 'نسيت كلمة المرور؟ اطلب من ممرض المدرسة إعادة تعيينها.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
