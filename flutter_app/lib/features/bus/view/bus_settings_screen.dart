import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/auth/session.dart';
import '../../../core/constants/jo_tokens.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/localization/locale_cubit.dart';
import '../../../core/network/api_error.dart';
import '../../../core/network/data_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/auth_user.dart';
import '../../../data/models/bus_route.dart';
import '../../auth/data/auth_repository.dart';
import '../cubit/bus_day_cubit.dart';
import '../widgets/bus_widgets.dart';

/// `+962 7X XXX XXXX` from any accepted way of writing a Jordanian mobile.
String _intlMobile(String input) {
  final local = Validators.normalizeJordanMobile(input); // 07XXXXXXXX
  final d = local.substring(1);
  return '${JoTokens.countryCode} ${d.substring(0, 2)} ${d.substring(2, 5)} ${d.substring(5)}';
}

/// Profile, phone, language, password and sign-out for the driver.
class BusSettingsScreen extends StatelessWidget {
  const BusSettingsScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr(en: 'Log out?', ar: 'تسجيل الخروج؟')),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(context.tr(en: 'Cancel', ar: 'إلغاء'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: SchooKeepColors.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(context.tr(en: 'Log out', ar: 'تسجيل الخروج')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await sl<AuthRepository>().logout();
    if (context.mounted) context.go('/login');
  }

  Future<void> _toggleLanguage(BuildContext context) async {
    final cubit = context.read<LocaleCubit>();
    final next = cubit.state.languageCode == 'en' ? 'ar' : 'en';
    await cubit.toggleLanguage();
    try {
      await sl<AuthRepository>().updateMe(locale: next);
    } catch (_) {
      // The language on this phone has changed; saving it to the account is optional.
    }
  }

  @override
  Widget build(BuildContext context) {
    return SchooKeepScaffold(
      showAiButton: false,
      appBar: SchooKeepAppBar(title: context.tr(en: 'Settings', ar: 'الإعدادات')),
      body: ValueListenableBuilder<AuthUser?>(
        valueListenable: Session.current,
        builder: (context, user, _) {
          if (user == null) {
            return BusEmptyView(icon: LucideIcons.user, text: context.tr(en: 'Not signed in.', ar: 'لم يتم تسجيل الدخول.'));
          }
          final name = context.isRTL && (user.nameAr?.isNotEmpty ?? false) ? user.nameAr! : user.name;
          final school = context.isRTL && (user.schoolNameAr?.isNotEmpty ?? false) ? user.schoolNameAr : user.schoolName;
          final day = context.watch<BusDayCubit>().state;
          final routes = day is DataLoaded<BusDay> ? day.data.routes : const <BusRoute>[];
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SchooKeepCard(
                  child: Row(
                    children: [
                      PersonAvatar(
                        photoUrl: user.avatarUrl,
                        initials: name.trim().isEmpty ? '?' : name.trim().substring(0, 1).toUpperCase(),
                        size: 60,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                            Text(context.tr(en: 'Bus driver', ar: 'سائق حافلة'),
                                style: const TextStyle(fontSize: 14, color: SchooKeepColors.textSecondary)),
                            Text(user.email, style: const TextStyle(fontSize: 14, color: SchooKeepColors.textSecondary)),
                            if (school != null) Text(school, style: const TextStyle(fontSize: 14, color: SchooKeepColors.textSecondary)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (routes.isNotEmpty) ...[
                  BusSectionTitle(context.tr(en: 'My routes', ar: 'مساراتي')),
                  for (final r in routes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('${periodLabel(context, r.period)} · ${r.name}${r.busNumber != null ? ' · ${r.busNumber}' : ''}',
                          style: const TextStyle(fontSize: 15)),
                    ),
                ],
                const SizedBox(height: 8),
                _PhoneField(initial: user.phone),
                const SizedBox(height: 16),
                BusLinkTile(
                  icon: LucideIcons.languages,
                  title: context.tr(en: 'Language: English', ar: 'اللغة: العربية'),
                  subtitle: context.tr(en: 'Switch to Arabic', ar: 'التبديل إلى الإنجليزية'),
                  onTap: () => _toggleLanguage(context),
                ),
                BusLinkTile(
                  icon: LucideIcons.lock,
                  title: context.tr(en: 'Change password', ar: 'تغيير كلمة المرور'),
                  onTap: () => showDialog<void>(context: context, builder: (_) => const _PasswordDialog()),
                ),
                BusLinkTile(
                  icon: LucideIcons.history,
                  title: context.tr(en: 'Route history', ar: 'سجل الرحلات'),
                  onTap: () => context.push('/bus/history'),
                ),
                BusLinkTile(
                  icon: LucideIcons.clock,
                  title: context.tr(en: 'Early dismissals', ar: 'الانصراف المبكر'),
                  onTap: () => context.push('/bus/early-dismissal'),
                ),
                BusLinkTile(
                  icon: LucideIcons.shieldAlert,
                  title: context.tr(en: 'My concern reports', ar: 'بلاغاتي'),
                  onTap: () => context.push('/bus/reports'),
                ),
                BusLinkTile(
                  icon: LucideIcons.bell,
                  title: context.tr(en: 'Notifications', ar: 'الإشعارات'),
                  onTap: () => context.push('/bus/notifications'),
                ),
                const SizedBox(height: 8),
                const BusEmergencyButton(),
                const SizedBox(height: 12),
                SchooKeepButton(
                  label: context.tr(en: 'Log out', ar: 'تسجيل الخروج'),
                  icon: LucideIcons.logOut,
                  variant: SchooKeepButtonVariant.outline,
                  height: 56,
                  onPressed: () => _logout(context),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PhoneField extends StatefulWidget {
  const _PhoneField({required this.initial});
  final String? initial;

  @override
  State<_PhoneField> createState() => _PhoneFieldState();
}

class _PhoneFieldState extends State<_PhoneField> {
  final _formKey = GlobalKey<FormState>();
  late final _controller = TextEditingController(text: widget.initial ?? '');
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final phone = _intlMobile(_controller.text);
      await sl<AuthRepository>().updateMe(phone: phone);
      if (!mounted) return;
      _controller.text = phone;
      showBusSnack(context, context.trRead(en: 'Phone number saved.', ar: 'تم حفظ رقم الهاتف.'));
    } catch (e) {
      if (mounted) showBusSnack(context, apiErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: TextFormField(
              controller: _controller,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontSize: 17),
              decoration: InputDecoration(
                labelText: context.tr(en: 'Mobile number', ar: 'رقم الهاتف المحمول'),
                hintText: JoTokens.phoneHint,
                border: const OutlineInputBorder(),
              ),
              validator: (v) => Validators.isValidJordanMobile(v ?? '')
                  ? null
                  : context.trRead(
                      en: 'Enter a Jordanian mobile number, e.g. ${JoTokens.phoneHint}',
                      ar: 'أدخل رقم هاتف محمول أردني، مثل ${JoTokens.phoneHint}'),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            height: 58,
            width: 96,
            child: _saving
                ? const Center(child: CircularProgressIndicator())
                : SchooKeepButton(label: context.tr(en: 'Save', ar: 'حفظ'), height: 58, onPressed: _save),
          ),
        ],
      ),
    );
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog();

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await sl<AuthRepository>().changePassword(_current.text, _next.text);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final text = context.trRead(en: 'Password changed.', ar: 'تم تغيير كلمة المرور.');
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(content: Text(text)));
    } catch (e) {
      if (mounted) setState(() => _error = e is AuthException ? e.message : apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    InputDecoration deco(String label) => InputDecoration(labelText: label, border: const OutlineInputBorder());
    return AlertDialog(
      title: Text(context.tr(en: 'Change password', ar: 'تغيير كلمة المرور')),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _current,
                obscureText: true,
                decoration: deco(context.tr(en: 'Current password', ar: 'كلمة المرور الحالية')),
                validator: (v) => (v ?? '').isEmpty ? context.trRead(en: 'Required', ar: 'مطلوب') : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _next,
                obscureText: true,
                decoration: deco(context.tr(en: 'New password', ar: 'كلمة المرور الجديدة')),
                validator: (v) => (v ?? '').length < 8
                    ? context.trRead(en: 'At least 8 characters', ar: '8 أحرف على الأقل')
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _confirm,
                obscureText: true,
                decoration: deco(context.tr(en: 'Repeat new password', ar: 'أعد كتابة كلمة المرور الجديدة')),
                validator: (v) => v != _next.text
                    ? context.trRead(en: 'The passwords do not match', ar: 'كلمتا المرور غير متطابقتين')
                    : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: SchooKeepColors.error)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(), child: Text(context.tr(en: 'Cancel', ar: 'إلغاء'))),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(context.tr(en: 'Save', ar: 'حفظ')),
        ),
      ],
    );
  }
}
