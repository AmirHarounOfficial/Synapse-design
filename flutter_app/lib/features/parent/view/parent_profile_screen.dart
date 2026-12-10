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
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/data/auth_repository.dart';
import '../widgets/parent_ui.dart';

/// Switches the app language and saves it on the account.
Future<void> setParentLanguage(BuildContext context, String code) async {
  final locale = context.read<LocaleCubit>();
  if (locale.state.languageCode != code) await locale.toggleLanguage();
  try {
    await sl<AuthRepository>().updateMe(locale: code);
  } catch (_) {
    // The app language already changed; the account keeps its old value.
  }
}

/// `/parent/app/profile`: name, phone, language, password, sign out.
class ParentProfileScreen extends StatefulWidget {
  const ParentProfileScreen({super.key});

  @override
  State<ParentProfileScreen> createState() => _ParentProfileScreenState();
}

class _ParentProfileScreenState extends State<ParentProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: Session.user?.name);
  late final _phone = TextEditingController(text: Session.user?.phone);
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await sl<AuthRepository>().updateMe(
        name: _name.text.trim(),
        phone: _phone.text.trim().isEmpty ? null : Validators.normalizeJordanMobile(_phone.text),
      );
      if (mounted) showSnack(context, context.trRead(en: 'Saved.', ar: 'تم الحفظ.'));
    } catch (e) {
      if (mounted) showSnack(context, apiErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logout() async {
    final ok = await confirmDialog(
      context,
      title: context.tr(en: 'Sign out?', ar: 'تسجيل الخروج؟'),
      message: context.tr(en: 'You will need your password to sign in again.', ar: 'ستحتاج كلمة المرور لتسجيل الدخول مجدداً.'),
      confirmLabel: context.tr(en: 'Sign out', ar: 'تسجيل الخروج'),
    );
    if (!ok) return;
    await sl<AuthRepository>().logout();
    ParentChildren.selectedId.value = null;
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final user = Session.user;
    final lang = context.languageCode;
    return ParentPage(
      title: context.tr(en: 'Profile and settings', ar: 'الملف الشخصي والإعدادات'),
      onBack: () => context.safeBack('/parent/app/home'),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
          children: [
            SchooKeepCard(
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 24,
                    backgroundColor: SchooKeepColors.brandGreenLight,
                    child: Icon(LucideIcons.user, color: SchooKeepColors.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text((context.isRTL ? user?.nameAr : null) ?? user?.name ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        Text(user?.email ?? '', style: const TextStyle(color: SchooKeepColors.textSecondary)),
                        if (user?.schoolName != null)
                          Text(context.isRTL ? (user!.schoolNameAr ?? user.schoolName!) : user!.schoolName!,
                              style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SectionTitle(context.tr(en: 'My children', ar: 'أطفالي')),
            if (ParentChildren.all.isEmpty)
              Text(context.tr(en: 'No child linked yet.', ar: 'لا يوجد طفل مرتبط بعد.'),
                  style: const TextStyle(color: SchooKeepColors.textSecondary))
            else
              for (final c in ParentChildren.all)
                SchooKeepCard(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const Icon(LucideIcons.graduationCap, color: SchooKeepColors.primary),
                      const SizedBox(width: 12),
                      Expanded(child: Text(childName(context, c), style: const TextStyle(fontWeight: FontWeight.w600))),
                      if (c.grade != null)
                        Text(context.tr(en: 'Grade ${c.grade}', ar: 'الصف ${c.grade}'),
                            style: const TextStyle(color: SchooKeepColors.textSecondary)),
                    ],
                  ),
                ),
            TextButton.icon(
              onPressed: () => context.push('/parent/onboarding/code'),
              icon: const Icon(LucideIcons.ticket, size: 16),
              label: Text(context.tr(en: 'Add a child with a school code', ar: 'إضافة طفل برمز من المدرسة')),
            ),
            SectionTitle(context.tr(en: 'My details', ar: 'بياناتي')),
            TextFormField(
              controller: _name,
              validator: (v) => (v == null || v.trim().length < 3) ? context.trRead(en: 'Enter your full name', ar: 'أدخل اسمك الكامل') : null,
              decoration: fieldDecoration(context.tr(en: 'Full name', ar: 'الاسم الكامل')),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              validator: (v) => (v == null || v.trim().isEmpty || Validators.isValidJordanMobile(v))
                  ? null
                  : context.trRead(en: 'Enter a Jordanian mobile (07X XXX XXXX)', ar: 'أدخل رقم هاتف أردني (07X XXX XXXX)'),
              decoration: fieldDecoration(context.tr(en: 'Mobile number', ar: 'رقم الهاتف المحمول'), hint: JoTokens.phoneHint),
            ),
            const SizedBox(height: 12),
            SchooKeepButton(
              label: _busy ? context.tr(en: 'Saving…', ar: 'جارٍ الحفظ…') : context.tr(en: 'Save', ar: 'حفظ'),
              enabled: !_busy,
              onPressed: _busy ? null : _save,
            ),
            SectionTitle(context.tr(en: 'Language', ar: 'اللغة')),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'ar', label: Text('العربية')),
                ButtonSegment(value: 'en', label: Text('English')),
              ],
              selected: {lang},
              onSelectionChanged: (s) => setParentLanguage(context, s.first),
            ),
            SectionTitle(context.tr(en: 'More', ar: 'المزيد')),
            SchooKeepCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(LucideIcons.bell),
                    title: Text(context.tr(en: 'Notifications', ar: 'الإشعارات')),
                    onTap: () => context.push('/parent/app/notifications'),
                  ),
                  ListTile(
                    leading: const Icon(LucideIcons.shieldAlert),
                    title: Text(context.tr(en: 'My concern reports', ar: 'بلاغاتي')),
                    onTap: () => context.push('/parent/app/concerns'),
                  ),
                  ListTile(
                    leading: const Icon(LucideIcons.keyRound),
                    title: Text(context.tr(en: 'Change password', ar: 'تغيير كلمة المرور')),
                    onTap: () => showDialog<void>(context: context, builder: (_) => const _PasswordDialog()),
                  ),
                  ListTile(
                    leading: const Icon(LucideIcons.fileLock),
                    title: Text(context.tr(en: 'Privacy', ar: 'الخصوصية')),
                    subtitle: Text(context.tr(en: JoTokens.dataProtectionLaw, ar: JoTokens.dataProtectionLawAr)),
                    onTap: () => context.push('/parent/onboarding/privacy?review=1'),
                  ),
                  ListTile(
                    leading: const Icon(LucideIcons.logOut, color: SchooKeepColors.error),
                    title: Text(context.tr(en: 'Sign out', ar: 'تسجيل الخروج'),
                        style: const TextStyle(color: SchooKeepColors.error)),
                    onTap: _logout,
                  ),
                ],
              ),
            ),
          ],
        ),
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
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await sl<AuthRepository>().changePassword(_current.text, _next.text);
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, context.trRead(en: 'Password changed.', ar: 'تم تغيير كلمة المرور.'));
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.tr(en: 'Change password', ar: 'تغيير كلمة المرور')),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _current,
              obscureText: true,
              decoration: InputDecoration(labelText: context.tr(en: 'Current password', ar: 'كلمة المرور الحالية')),
              validator: (v) => (v == null || v.isEmpty) ? context.trRead(en: 'Required', ar: 'مطلوب') : null,
            ),
            TextFormField(
              controller: _next,
              obscureText: true,
              decoration: InputDecoration(labelText: context.tr(en: 'New password (8+ characters)', ar: 'كلمة المرور الجديدة (8 أحرف أو أكثر)')),
              validator: (v) => (v == null || v.length < 8)
                  ? context.trRead(en: 'At least 8 characters', ar: '8 أحرف على الأقل')
                  : null,
            ),
            TextFormField(
              controller: _confirm,
              obscureText: true,
              decoration: InputDecoration(labelText: context.tr(en: 'Repeat the new password', ar: 'أعد كتابة كلمة المرور الجديدة')),
              validator: (v) => v != _next.text ? context.trRead(en: 'Does not match', ar: 'غير متطابقة') : null,
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!, style: const TextStyle(color: SchooKeepColors.error)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.tr(en: 'Cancel', ar: 'إلغاء'))),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: SchooKeepColors.primary),
          onPressed: _busy ? null : _submit,
          child: Text(context.tr(en: 'Change', ar: 'تغيير')),
        ),
      ],
    );
  }
}
