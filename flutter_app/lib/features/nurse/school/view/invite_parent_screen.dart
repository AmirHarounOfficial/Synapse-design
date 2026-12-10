import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/constants/jo_tokens.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/models/parent_account.dart';
import '../../../../data/models/student.dart';
import '../../../../data/repositories/school_admin_repository.dart';
import '../widgets/school_widgets.dart';
import '../widgets/student_picker.dart';
import 'parents_screen.dart';

/// `/nurse/school/parents/invite`: creates an invitation code for one child.
/// Pops `true` when a code was created.
class SchoolInviteParentScreen extends StatefulWidget {
  const SchoolInviteParentScreen({super.key});

  @override
  State<SchoolInviteParentScreen> createState() => _SchoolInviteParentScreenState();
}

class _SchoolInviteParentScreenState extends State<SchoolInviteParentScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  Student? _student;
  String _relationship = 'father';
  bool _busy = false;
  ParentInvitation? _created;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final s = await pickStudent(context);
    if (s != null) setState(() => _student = s);
  }

  Future<void> _submit() async {
    if (_student == null) {
      showSnack(context, context.trRead(en: 'Choose the student first', ar: 'اختر الطالب أولاً'), error: true);
      return;
    }
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    try {
      final inv = await sl<SchoolAdminRepository>().invite(
        studentId: _student!.id,
        name: _name.text.trim(),
        phone: _phone.text.trim().isEmpty ? null : Validators.normalizeJordanMobile(_phone.text),
        relationship: _relationship,
      );
      if (mounted) {
        setState(() {
          _busy = false;
          _created = inv;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, SchoolAdminRepository.messageFor(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = context.tr(en: 'Invite a parent', ar: 'دعوة ولي أمر');
    if (_created != null) return _result(context, title, _created!);

    return SchoolPage(
      title: title,
      bottomBar: BottomAction(
        label: context.tr(en: 'Create code', ar: 'إنشاء الرمز'),
        icon: LucideIcons.ticket,
        busy: _busy,
        onPressed: _submit,
      ),
      body: Form(
        key: _form,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(context.tr(en: 'Student', ar: 'الطالب'),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: SchooKeepColors.textPrimary)),
              const SizedBox(height: 6),
              SchooKeepCard(
                onTap: _pick,
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(LucideIcons.graduationCap, size: 18, color: SchooKeepColors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _student == null
                            ? context.tr(en: 'Choose a student', ar: 'اختر طالباً')
                            : '${context.isRTL ? (_student!.nameAr ?? _student!.name) : _student!.name} · ${gradeLabel(context, _student!.grade)}',
                        style: TextStyle(color: _student == null ? SchooKeepColors.textSecondary : SchooKeepColors.textPrimary),
                      ),
                    ),
                    const RtlIcon(LucideIcons.chevronRight, size: 18, color: SchooKeepColors.textSecondary),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              LabeledField(
                label: context.tr(en: 'Parent\'s name', ar: 'اسم ولي الأمر'),
                controller: _name,
                validator: (v) => (v == null || v.trim().isEmpty) ? context.trRead(en: 'Enter the name', ar: 'أدخل الاسم') : null,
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
                    : context.trRead(
                        en: 'Enter a Jordanian mobile, for example 079 123 4567',
                        ar: 'أدخل رقماً أردنياً، مثل 079 123 4567',
                      ),
              ),
              Text(context.tr(en: 'Relationship to the student', ar: 'صلة القرابة بالطالب'),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: SchooKeepColors.textPrimary)),
              const SizedBox(height: 8),
              ChoiceRow<String>(
                options: [
                  for (final r in ['father', 'mother', 'guardian', 'other']) (r, relationshipLabel(context, r)),
                ],
                selected: _relationship,
                onSelected: (v) => setState(() => _relationship = v),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _result(BuildContext context, String title, ParentInvitation inv) {
    return SchoolPage(
      title: title,
      onBack: () => context.pop(true),
      bottomBar: BottomAction(label: context.tr(en: 'Done', ar: 'تم'), onPressed: () => context.pop(true)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(LucideIcons.checkCircle2, size: 44, color: SchooKeepColors.accent),
            const SizedBox(height: 10),
            Text(
              context.tr(en: 'Code for ${inv.name}', ar: 'رمز ${inv.name}'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            if (inv.studentName != null)
              Text(
                context.tr(en: 'Links to ${inv.studentName}', ar: 'يربطه بالطالب ${inv.studentName}'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: SchooKeepColors.textSecondary),
              ),
            const SizedBox(height: 16),
            BigCode(value: inv.code),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: inv.code));
                showSnack(context, context.trRead(en: 'Copied', ar: 'تم النسخ'));
              },
              icon: const Icon(LucideIcons.copy, size: 16),
              label: Text(context.tr(en: 'Copy code', ar: 'نسخ الرمز')),
            ),
            if (inv.expiresAt != null)
              Text(
                context.tr(en: 'Valid until ${fmtDate(context, inv.expiresAt)}', ar: 'صالح حتى ${fmtDate(context, inv.expiresAt)}'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
              ),
            const SizedBox(height: 16),
            SchooKeepCard(
              color: SchooKeepColors.brandGreenLight,
              borderColor: SchooKeepColors.primary.withAlpha(60),
              child: Text(invitationHowTo(context), style: const TextStyle(fontSize: 13)),
            ),
          ],
        ),
      ),
    );
  }
}
