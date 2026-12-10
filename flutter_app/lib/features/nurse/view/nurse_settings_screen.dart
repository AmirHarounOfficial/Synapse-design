import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/auth/session.dart';
import '../../../core/constants/jo_tokens.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/api_error.dart';
import '../../../core/localization/locale_cubit.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/auth_user.dart';
import '../../auth/data/auth_repository.dart';
import '../widgets/nurse_ui.dart';

/// Nurse settings: profile (name, phone), language, password, sign out.
class NurseSettingsScreen extends StatefulWidget {
  const NurseSettingsScreen({super.key});

  @override
  State<NurseSettingsScreen> createState() => _NurseSettingsScreenState();
}

class _NurseSettingsScreenState extends State<NurseSettingsScreen> {
  final _auth = sl<AuthRepository>();
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final u = Session.user;
    _name = TextEditingController(text: u?.name ?? '');
    _phone = TextEditingController(text: u?.phone ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  String _errorText(Object e) => e is AuthException ? e.message : apiErrorMessage(e);

  Future<void> _saveProfile() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final phone = _phone.text.trim();
      await _auth.updateMe(name: _name.text.trim(), phone: phone.isEmpty ? null : Validators.normalizeJordanMobile(phone));
      if (mounted) nurseSnack(context, context.tr(en: 'Profile saved.', ar: 'تم حفظ الملف الشخصي.'));
    } catch (e) {
      if (mounted) nurseSnack(context, _errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleLanguage() async {
    final locale = context.read<LocaleCubit>();
    await locale.toggleLanguage();
    try {
      await _auth.updateMe(locale: locale.state.languageCode);
    } catch (_) {
      // The app language is stored on the device; the server copy is optional.
    }
  }

  Future<void> _changePassword() async {
    final current = TextEditingController();
    final next = TextEditingController();
    final confirm = TextEditingController();
    final key = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr(en: 'Change password', ar: 'تغيير كلمة المرور')),
        content: Form(
          key: key,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: current,
                obscureText: true,
                decoration: nurseInput(ctx.tr(en: 'Current password', ar: 'كلمة المرور الحالية')),
                validator: (v) => (v ?? '').isEmpty ? ctx.tr(en: 'Required', ar: 'مطلوب') : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: next,
                obscureText: true,
                decoration: nurseInput(ctx.tr(en: 'New password (8+ characters)', ar: 'كلمة المرور الجديدة (8 أحرف على الأقل)')),
                validator: (v) => (v ?? '').length < 8 ? ctx.tr(en: 'At least 8 characters', ar: '8 أحرف على الأقل') : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: confirm,
                obscureText: true,
                decoration: nurseInput(ctx.tr(en: 'Repeat new password', ar: 'أعيدي كلمة المرور الجديدة')),
                validator: (v) => v != next.text ? ctx.tr(en: 'Passwords do not match', ar: 'كلمتا المرور غير متطابقتين') : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(ctx.tr(en: 'Cancel', ar: 'إلغاء'))),
          FilledButton(
            onPressed: () {
              if (key.currentState?.validate() ?? false) Navigator.of(ctx).pop(true);
            },
            child: Text(ctx.tr(en: 'Change', ar: 'تغيير')),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      try {
        await _auth.changePassword(current.text, next.text);
        if (mounted) nurseSnack(context, context.tr(en: 'Password changed.', ar: 'تم تغيير كلمة المرور.'));
      } catch (e) {
        if (mounted) nurseSnack(context, _errorText(e), error: true);
      }
    }
    current.dispose();
    next.dispose();
    confirm.dispose();
  }

  Future<void> _logout() async {
    final ok = await nurseConfirm(
      context,
      title: context.tr(en: 'Sign out?', ar: 'تسجيل الخروج؟'),
      message: context.tr(en: 'You will need your password to sign in again.', ar: 'ستحتاجين إلى كلمة المرور لتسجيل الدخول مجدداً.'),
      confirmColor: SchooKeepColors.error,
    );
    if (!ok || !mounted) return;
    await sl<AuthRepository>().logout();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    return SchooKeepScaffold(
      roleContext: 'nurse',
      showAiButton: false,
      title: context.tr(en: 'Settings', ar: 'الإعدادات'),
      onBack: () => context.safeBack('/nurse/dashboard'),
      body: ValueListenableBuilder<AuthUser?>(
        valueListenable: Session.current,
        builder: (context, user, _) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SchooKeepCard(
                child: Row(
                  children: [
                    NurseAvatar(
                      (user?.name ?? '?').trim().isEmpty ? '?' : user!.name.trim().substring(0, 1),
                      size: 52,
                      photoUrl: user?.avatarUrl,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(nurseName(context, user?.name, user?.nameAr), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                          Text(user?.email ?? '', style: const TextStyle(color: SchooKeepColors.textSecondary)),
                          if (user?.schoolName != null)
                            Text(nurseName(context, user!.schoolName, user.schoolNameAr), style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              NurseSectionTitle(context.tr(en: 'Profile', ar: 'الملف الشخصي')),
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _name,
                      decoration: nurseInput(context.tr(en: 'Full name', ar: 'الاسم الكامل')),
                      validator: (v) => (v ?? '').trim().isEmpty ? context.tr(en: 'Required', ar: 'مطلوب') : null,
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      textDirection: TextDirection.ltr, // numbers read left to right in Arabic too
                      decoration: nurseInput(context.tr(en: 'Mobile', ar: 'رقم الهاتف المحمول'), hint: JoTokens.phoneHint),
                      validator: (v) {
                        final p = (v ?? '').trim();
                        if (p.isEmpty) return null;
                        return Validators.isValidJordanMobile(p)
                            ? null
                            : context.tr(en: 'Enter a Jordanian mobile, e.g. 079 123 4567', ar: 'أدخلي رقماً أردنياً، مثل 079 123 4567');
                      },
                    ),
                    const SizedBox(height: 8),
                    SchooKeepButton(label: context.tr(en: 'Save profile', ar: 'حفظ الملف الشخصي'), onPressed: _saving ? null : _saveProfile),
                  ],
                ),
              ),
              NurseSectionTitle(context.tr(en: 'App', ar: 'التطبيق')),
              NurseTile(
                leading: const Icon(LucideIcons.languages, color: SchooKeepColors.primary),
                title: context.tr(en: 'Language', ar: 'اللغة'),
                subtitle: context.tr(en: 'English · tap for العربية', ar: 'العربية · اضغطي للإنجليزية'),
                onTap: _toggleLanguage,
              ),
              NurseTile(
                leading: const Icon(LucideIcons.bell, color: SchooKeepColors.primary),
                title: context.tr(en: 'Notifications', ar: 'الإشعارات'),
                onTap: () => context.push('/nurse/notifications'),
              ),
              NurseTile(
                leading: const Icon(LucideIcons.key, color: SchooKeepColors.primary),
                title: context.tr(en: 'Change password', ar: 'تغيير كلمة المرور'),
                onTap: _changePassword,
              ),
              NurseTile(
                leading: const Icon(LucideIcons.logOut, color: SchooKeepColors.error),
                title: context.tr(en: 'Sign out', ar: 'تسجيل الخروج'),
                onTap: _logout,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
