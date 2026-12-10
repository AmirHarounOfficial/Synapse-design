import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/constants/jo_tokens.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../../../../data/models/staff.dart';
import '../../../../data/repositories/staff_repository.dart';
import '../widgets/school_widgets.dart';
import 'staff_screen.dart';

/// `/nurse/school/staff/new` and `/nurse/school/staff/:id/edit`.
/// Pops `true` when saved.
class SchoolStaffFormScreen extends StatefulWidget {
  const SchoolStaffFormScreen({super.key, this.staffId});

  final int? staffId;

  @override
  State<SchoolStaffFormScreen> createState() => _SchoolStaffFormScreenState();
}

class _SchoolStaffFormScreenState extends State<SchoolStaffFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _title = TextEditingController();
  String _role = 'bus_driver';
  bool _active = true;
  bool _loading = false;
  String? _loadError;
  bool _saving = false;

  bool get _editing => widget.staffId != null;

  @override
  void initState() {
    super.initState();
    if (_editing) _load();
  }

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _title]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final s = await sl<StaffRepository>().show(widget.staffId!);
      if (!mounted) return;
      _name.text = s.name;
      _email.text = s.email;
      _phone.text = s.phone ?? '';
      _title.text = s.title ?? '';
      _role = staffRoles.contains(s.role) ? s.role : 'bus_driver';
      _active = s.isActive;
      setState(() => _loading = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = StaffRepository.messageFor(e);
        });
      }
    }
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final repo = sl<StaffRepository>();
    final phone = _phone.text.trim().isEmpty ? null : _phone.text.trim();
    try {
      Staff saved;
      if (_editing) {
        saved = await repo.update(
          widget.staffId!,
          name: _name.text.trim(),
          role: _role,
          phone: phone ?? '',
          title: _title.text.trim(),
          isActive: _active,
        );
      } else {
        saved = await repo.create(
          name: _name.text.trim(),
          email: _email.text.trim(),
          role: _role,
          phone: phone,
          title: _title.text.trim(),
        );
      }
      if (!mounted) return;
      if (!_editing) await showTemporaryPassword(context, saved);
      if (!mounted) return;
      showSnack(context, context.trRead(en: 'Saved', ar: 'تم الحفظ'));
      context.pop(true);
    } catch (e) {
      // For example: the last active nurse cannot be deactivated or changed.
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, StaffRepository.messageFor(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _editing ? context.tr(en: 'Edit staff member', ar: 'تعديل بيانات الموظف') : context.tr(en: 'Add staff member', ar: 'إضافة موظف');
    if (_loading) return SchoolPage(title: title, body: const LoadingBox());
    if (_loadError != null) return SchoolPage(title: title, body: ErrorBox(message: _loadError!, onRetry: _load));

    return SchoolPage(
      title: title,
      bottomBar: BottomAction(
        label: _editing ? context.tr(en: 'Save', ar: 'حفظ') : context.tr(en: 'Create account', ar: 'إنشاء الحساب'),
        icon: LucideIcons.check,
        busy: _saving,
        onPressed: _save,
      ),
      body: Form(
        key: _form,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(context.tr(en: 'Role', ar: 'الدور'),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: SchooKeepColors.textPrimary)),
              const SizedBox(height: 8),
              ChoiceRow<String>(
                options: [for (final r in staffRoles) (r, roleLabel(context, r))],
                selected: _role,
                onSelected: (v) => setState(() => _role = v),
              ),
              const SizedBox(height: 16),
              LabeledField(
                label: context.tr(en: 'Full name', ar: 'الاسم الكامل'),
                controller: _name,
                validator: (v) => (v == null || v.trim().isEmpty) ? context.trRead(en: 'Enter the name', ar: 'أدخل الاسم') : null,
              ),
              LabeledField(
                label: context.tr(en: 'Email (used to sign in)', ar: 'البريد الإلكتروني (لتسجيل الدخول)'),
                controller: _email,
                enabled: !_editing,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                validator: (v) => _editing || (v != null && RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim()))
                    ? null
                    : context.trRead(en: 'Enter a valid email', ar: 'أدخل بريداً إلكترونياً صحيحاً'),
              ),
              LabeledField(
                label: context.tr(en: 'Mobile number', ar: 'رقم الهاتف المحمول'),
                controller: _phone,
                hint: JoTokens.phoneHint,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]'))],
                validator: (v) => (v == null || v.trim().isEmpty || Validators.isValidJordanMobile(v))
                    ? null
                    : context.trRead(en: 'Enter a Jordanian mobile, for example 079 123 4567', ar: 'أدخل رقماً أردنياً، مثل 079 123 4567'),
              ),
              LabeledField(
                label: context.tr(en: 'Job title (optional)', ar: 'المسمى الوظيفي (اختياري)'),
                controller: _title,
              ),
              if (_editing)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _active,
                  activeThumbColor: SchooKeepColors.primary,
                  title: Text(context.tr(en: 'Account active', ar: 'الحساب مفعّل')),
                  subtitle: Text(context.tr(
                    en: 'A deactivated account cannot sign in.',
                    ar: 'لا يمكن تسجيل الدخول بحساب موقوف.',
                  )),
                  onChanged: (v) => setState(() => _active = v),
                ),
              if (!_editing)
                Text(
                  context.tr(
                    en: 'A temporary password is created and shown once after saving.',
                    ar: 'تُنشأ كلمة مرور مؤقتة وتظهر مرة واحدة بعد الحفظ.',
                  ),
                  style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
