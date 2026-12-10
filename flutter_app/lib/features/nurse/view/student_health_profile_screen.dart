import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/data_state.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/launch.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/activity_restriction.dart';
import '../../../data/models/student.dart';
import '../../../data/repositories/care_repository.dart';
import '../../../data/repositories/clinic_repository.dart';
import '../../../data/repositories/medication_repository.dart';
import '../../../data/repositories/student_repository.dart';
import '../cubit/student_profile_cubit.dart';
import '../widgets/early_dismissal_sheet.dart';
import '../widgets/medication_status.dart';
import '../widgets/nurse_ui.dart';

/// A student's health record: allergies, medications, activity restrictions,
/// guardians, authorised persons and clinic visits, plus early dismissal.
class StudentHealthProfileScreen extends StatelessWidget {
  const StudentHealthProfileScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) => BlocProvider(
        create: (_) => StudentProfileCubit(
          sl<StudentRepository>(),
          sl<MedicationRepository>(),
          sl<CareRepository>(),
          sl<ClinicRepository>(),
          int.tryParse(id) ?? 0,
        ),
        child: const _View(),
      );
}

String severityLabel(BuildContext context, String? s) => switch (s) {
      'mild' => context.tr(en: 'Mild', ar: 'خفيفة'),
      'moderate' => context.tr(en: 'Moderate', ar: 'متوسطة'),
      'severe' => context.tr(en: 'Severe', ar: 'شديدة'),
      'life_threatening' => context.tr(en: 'Life-threatening', ar: 'مهددة للحياة'),
      _ => context.tr(en: 'Not set', ar: 'غير محددة'),
    };

Color severityColor(String? s) => switch (s) {
      'life_threatening' || 'severe' => SchooKeepColors.error,
      'moderate' => SchooKeepColors.warning,
      _ => SchooKeepColors.secondary,
    };

String restrictionTypeLabel(BuildContext context, String t) => switch (t) {
      'sport' => context.tr(en: 'Sport / PE', ar: 'الرياضة'),
      'outdoor' => context.tr(en: 'Outdoor activity', ar: 'النشاط الخارجي'),
      'diet' => context.tr(en: 'Food', ar: 'الطعام'),
      _ => context.tr(en: 'Other', ar: 'أخرى'),
    };

class _View extends StatefulWidget {
  const _View();

  @override
  State<_View> createState() => _ViewState();
}

class _ViewState extends State<_View> {
  bool _busy = false;

  Future<void> _run(Future<String?> Function() action, String success) async {
    setState(() => _busy = true);
    final error = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    nurseSnack(context, error ?? success, error: error != null);
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<StudentProfileCubit>();
    return SchooKeepScaffold(
      roleContext: 'nurse',
      title: context.tr(en: 'Health record', ar: 'السجل الصحي'),
      onBack: () => context.safeBack('/nurse/students'),
      body: BlocBuilder<StudentProfileCubit, DataState<StudentProfile>>(
        builder: (context, state) => NurseAsync<StudentProfile>(
          state: state,
          onRetry: cubit.load,
          builder: (p) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(context, p.student),
                const SizedBox(height: 12),
                _quickActions(context, p.student),
                _allergies(context, p.student),
                _medications(context, p),
                _restrictions(context, p),
                _guardians(context, p.student),
                _authorized(context, p.student),
                _visits(context, p),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, Student s) => SchooKeepCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                NurseAvatar(s.initials, size: 56, photoUrl: s.photoUrl),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(nurseName(context, s.name, s.nameAr), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      if (s.classLabel.isNotEmpty)
                        Text(context.tr(en: 'Class ${s.classLabel}', ar: 'الصف ${s.classLabel}'),
                            style: const TextStyle(color: SchooKeepColors.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            NurseKeyValue(context.tr(en: 'Date of birth', ar: 'تاريخ الميلاد'), s.dateOfBirth == null ? null : nurseDate(DateTime.tryParse(s.dateOfBirth!))),
            NurseKeyValue(context.tr(en: 'Blood type', ar: 'فصيلة الدم'), s.bloodType),
            NurseKeyValue(context.tr(en: 'National number', ar: 'الرقم الوطني'), s.nationalId),
            NurseKeyValue(context.tr(en: 'Health summary', ar: 'ملخص صحي'), s.medicalSummary),
          ],
        ),
      );

  Widget _quickActions(BuildContext context, Student s) {
    Widget btn(IconData icon, String label, VoidCallback onTap, {Color color = SchooKeepColors.primary}) => Expanded(
          child: SchooKeepCard(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            onTap: _busy ? null : onTap,
            child: Column(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(height: 4),
                Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        );
    final cubit = context.read<StudentProfileCubit>();
    return Row(
      children: [
        btn(LucideIcons.stethoscope, context.tr(en: 'Clinic visit', ar: 'زيارة عيادة'), () => context.push('/nurse/clinic/new-visit?student_id=${s.id}')),
        const SizedBox(width: 6),
        btn(LucideIcons.pill, context.tr(en: 'Medication', ar: 'دواء'), () async {
          await context.push('/nurse/medications/add?student_id=${s.id}');
          cubit.load(quiet: true);
        }),
        const SizedBox(width: 6),
        btn(LucideIcons.doorOpen, context.tr(en: 'Send home', ar: 'انصراف مبكر'), () async {
          if (await showEarlyDismissalSheet(context, s) && context.mounted) {
            nurseSnack(context, context.tr(en: 'Early dismissal sent. The parents are notified.', ar: 'تم إرسال الانصراف المبكر وإشعار ولي الأمر.'));
          }
        }, color: SchooKeepColors.warning),
        const SizedBox(width: 6),
        btn(LucideIcons.shieldAlert, context.tr(en: 'Consent', ar: 'موافقة طارئة'),
            () => context.push('/nurse/clinic/emergency-consent?student_id=${s.id}'),
            color: SchooKeepColors.error),
      ],
    );
  }

  // ---- Allergies ----

  Widget _allergies(BuildContext context, Student s) {
    final cubit = context.read<StudentProfileCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NurseSectionTitle(
          context.tr(en: 'Allergies', ar: 'الحساسية'),
          count: s.allergens.length,
          trailing: TextButton.icon(
            icon: const Icon(LucideIcons.plus, size: 16),
            label: Text(context.tr(en: 'Add', ar: 'إضافة')),
            onPressed: _busy ? null : () => _addAllergen(context),
          ),
        ),
        if (s.allergens.isEmpty) NurseEmpty(message: context.tr(en: 'No known allergies.', ar: 'لا توجد حساسية معروفة.')),
        for (final a in s.allergens)
          NurseTile(
            accent: severityColor(a.severity),
            leading: Icon(LucideIcons.alertTriangle, color: severityColor(a.severity)),
            title: nurseName(context, a.allergen, a.allergenAr),
            subtitle: [severityLabel(context, a.severity), if ((a.notes ?? '').isNotEmpty) a.notes!].join(' · '),
            trailing: a.id == null
                ? null
                : IconButton(
                    icon: const Icon(LucideIcons.trash2, size: 18, color: SchooKeepColors.error),
                    onPressed: _busy
                        ? null
                        : () async {
                            final ok = await nurseConfirm(
                              context,
                              title: context.tr(en: 'Remove allergy?', ar: 'حذف الحساسية؟'),
                              message: nurseName(context, a.allergen, a.allergenAr),
                              confirmColor: SchooKeepColors.error,
                            );
                            if (ok && context.mounted) {
                              await _run(() => cubit.removeAllergen(a.id!), context.tr(en: 'Allergy removed.', ar: 'تم حذف الحساسية.'));
                            }
                          },
                  ),
          ),
      ],
    );
  }

  Future<void> _addAllergen(BuildContext context) async {
    final name = TextEditingController();
    final nameAr = TextEditingController();
    final notes = TextEditingController();
    var severity = 'moderate';
    final cubit = context.read<StudentProfileCubit>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(ctx.tr(en: 'Add allergy', ar: 'إضافة حساسية')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: name, onChanged: (_) => setState(() {}), decoration: nurseInput(ctx.tr(en: 'Allergy (English) *', ar: 'الحساسية (بالإنجليزية) *'))),
                const SizedBox(height: 8),
                TextField(controller: nameAr, decoration: nurseInput(ctx.tr(en: 'Allergy (Arabic)', ar: 'الحساسية (بالعربية)'))),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: severity,
                  decoration: nurseInput(ctx.tr(en: 'Severity', ar: 'الشدة')),
                  items: [
                    for (final s in ['mild', 'moderate', 'severe', 'life_threatening'])
                      DropdownMenuItem(value: s, child: Text(severityLabel(ctx, s))),
                  ],
                  onChanged: (v) => setState(() => severity = v ?? 'moderate'),
                ),
                const SizedBox(height: 8),
                TextField(controller: notes, decoration: nurseInput(ctx.tr(en: 'Notes (e.g. what to do)', ar: 'ملاحظات (مثل الإجراء المطلوب)'))),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(ctx.tr(en: 'Cancel', ar: 'إلغاء'))),
            FilledButton(
              onPressed: name.text.trim().isEmpty ? null : () => Navigator.of(ctx).pop(true),
              child: Text(ctx.tr(en: 'Add', ar: 'إضافة')),
            ),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      await _run(
        () => cubit.addAllergen(
          allergen: name.text.trim(),
          allergenAr: nameAr.text.trim().isEmpty ? null : nameAr.text.trim(),
          severity: severity,
          notes: notes.text.trim().isEmpty ? null : notes.text.trim(),
        ),
        context.tr(en: 'Allergy added.', ar: 'تمت إضافة الحساسية.'),
      );
    }
    name.dispose();
    nameAr.dispose();
    notes.dispose();
  }

  // ---- Medications ----

  Widget _medications(BuildContext context, StudentProfile p) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NurseSectionTitle(context.tr(en: 'Medications', ar: 'الأدوية'), count: p.medications.length),
          if (p.medications.isEmpty) NurseEmpty(message: context.tr(en: 'No medications.', ar: 'لا توجد أدوية.')),
          for (final m in p.medications)
            NurseTile(
              leading: const Icon(LucideIcons.pill, color: SchooKeepColors.primary),
              title: '${nurseName(context, m.name, m.nameAr)} ${m.dosage ?? ''}',
              subtitle: medicationTimes(m),
              trailing: MedicationStateChip(m),
              onTap: () async {
                await context.push('/nurse/medications/${m.id}');
                if (context.mounted) context.read<StudentProfileCubit>().load(quiet: true);
              },
            ),
        ],
      );

  // ---- Activity restrictions ----

  Widget _restrictions(BuildContext context, StudentProfile p) {
    final cubit = context.read<StudentProfileCubit>();
    final active = p.restrictions.where((r) => r.active).toList();
    final ended = p.restrictions.where((r) => !r.active).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NurseSectionTitle(
          context.tr(en: 'Activity restrictions', ar: 'قيود النشاط'),
          count: active.length,
          trailing: TextButton.icon(
            icon: const Icon(LucideIcons.plus, size: 16),
            label: Text(context.tr(en: 'Add', ar: 'إضافة')),
            onPressed: _busy ? null : () => _addRestriction(context),
          ),
        ),
        if (active.isEmpty) NurseEmpty(message: context.tr(en: 'No active restrictions.', ar: 'لا توجد قيود فعّالة.')),
        for (final r in active) _restrictionTile(context, r, onEnd: () async {
          final ok = await nurseConfirm(
            context,
            title: context.tr(en: 'End restriction?', ar: 'إنهاء القيد؟'),
            message: r.reason,
          );
          if (ok && context.mounted) {
            await _run(() => cubit.endRestriction(r.id), context.tr(en: 'Restriction ended.', ar: 'تم إنهاء القيد.'));
          }
        }),
        if (ended.isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(context.tr(en: 'Ended (${ended.length})', ar: 'منتهية (${ended.length})'), style: const TextStyle(fontSize: 13)),
            children: [for (final r in ended) _restrictionTile(context, r)],
          ),
      ],
    );
  }

  Widget _restrictionTile(BuildContext context, ActivityRestriction r, {VoidCallback? onEnd}) => NurseTile(
        leading: Icon(LucideIcons.activity, color: r.active ? SchooKeepColors.warning : SchooKeepColors.textSecondary),
        title: '${restrictionTypeLabel(context, r.type)} · ${r.reason}',
        subtitle: [
          '${r.startsOn ?? ''}${r.endsOn == null ? '' : ' → ${r.endsOn}'}',
          r.parentAcknowledgedAt != null
              ? context.tr(en: 'Parent acknowledged ${nurseDate(r.parentAcknowledgedAt)}', ar: 'اطلع ولي الأمر ${nurseDate(r.parentAcknowledgedAt)}')
              : context.tr(en: 'Parent has not acknowledged yet', ar: 'لم يطلع ولي الأمر بعد'),
        ].join(' · '),
        trailing: onEnd == null ? const SizedBox.shrink() : TextButton(onPressed: _busy ? null : onEnd, child: Text(context.tr(en: 'End', ar: 'إنهاء'))),
      );

  Future<void> _addRestriction(BuildContext context) async {
    final reason = TextEditingController();
    var type = 'sport';
    var start = DateTime.now();
    DateTime? end;
    final cubit = context.read<StudentProfileCubit>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(ctx.tr(en: 'New activity restriction', ar: 'قيد نشاط جديد')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: nurseInput(ctx.tr(en: 'Type', ar: 'النوع')),
                  items: [for (final t in ['sport', 'outdoor', 'diet', 'other']) DropdownMenuItem(value: t, child: Text(restrictionTypeLabel(ctx, t)))],
                  onChanged: (v) => setState(() => type = v ?? 'sport'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: reason,
                  maxLines: 2,
                  onChanged: (_) => setState(() {}),
                  decoration: nurseInput(ctx.tr(en: 'Reason (shared with the parent) *', ar: 'السبب (يُشارك مع ولي الأمر) *')),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final d = await showDatePicker(context: ctx, initialDate: start, firstDate: DateTime(start.year - 1), lastDate: DateTime(start.year + 1));
                          if (d != null) setState(() => start = d);
                        },
                        child: Text(ctx.tr(en: 'From ${nurseDate(start)}', ar: 'من ${nurseDate(start)}')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final d = await showDatePicker(context: ctx, initialDate: end ?? start, firstDate: start, lastDate: DateTime(start.year + 1));
                          if (d != null) setState(() => end = d);
                        },
                        child: Text(end == null ? ctx.tr(en: 'Until (optional)', ar: 'حتى (اختياري)') : ctx.tr(en: 'To ${nurseDate(end)}', ar: 'إلى ${nurseDate(end)}')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(ctx.tr(en: 'Cancel', ar: 'إلغاء'))),
            FilledButton(
              onPressed: reason.text.trim().isEmpty ? null : () => Navigator.of(ctx).pop(true),
              child: Text(ctx.tr(en: 'Save', ar: 'حفظ')),
            ),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      await _run(
        () => cubit.addRestriction(
          type: type,
          reason: reason.text.trim(),
          startsOn: nurseIsoDate(start),
          endsOn: end == null ? null : nurseIsoDate(end!),
        ),
        context.tr(en: 'Restriction saved. The parents are notified.', ar: 'تم حفظ القيد وإشعار ولي الأمر.'),
      );
    }
    reason.dispose();
  }

  // ---- Guardians and authorised persons ----

  Widget _guardians(BuildContext context, Student s) {
    final cubit = context.read<StudentProfileCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NurseSectionTitle(context.tr(en: 'Parents with app access', ar: 'أولياء الأمور المرتبطون'), count: s.guardians.length),
        if (s.guardians.isEmpty)
          NurseEmpty(message: context.tr(en: 'No parent account is linked.', ar: 'لا يوجد حساب ولي أمر مرتبط.')),
        for (final g in s.guardians)
          NurseTile(
            leading: NurseAvatar(g.name.isEmpty ? '?' : g.name.substring(0, 1), size: 36),
            title: '${g.name}${g.isPrimary ? ' · ${context.tr(en: 'primary', ar: 'أساسي')}' : ''}',
            subtitle: [if (g.relationship != null) g.relationship!, if (g.phone != null) g.phone!, if (g.email != null) g.email!].join(' · '),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (g.phone != null)
                IconButton(
                  tooltip: context.tr(en: 'Call', ar: 'اتصال'),
                  icon: const Icon(LucideIcons.phone, size: 18, color: SchooKeepColors.primary),
                  onPressed: () async {
                    if (await Launch.call(g.phone!)) return;
                    if (context.mounted) nurseSnack(context, context.tr(en: 'Calls are not available on this device: ${g.phone}', ar: 'لا يمكن الاتصال من هذا الجهاز: ${g.phone}'));
                  },
                ),
              IconButton(
              tooltip: context.tr(en: 'Remove link', ar: 'إزالة الارتباط'),
              icon: const Icon(LucideIcons.userX, size: 18, color: SchooKeepColors.error),
              onPressed: _busy
                  ? null
                  : () async {
                      final ok = await nurseConfirm(
                        context,
                        title: context.tr(en: 'Remove this parent link?', ar: 'إزالة ارتباط ولي الأمر؟'),
                        message: context.tr(
                          en: '${g.name} will no longer see this student in the app.',
                          ar: 'لن يرى ${g.name} هذا الطالب في التطبيق بعد الآن.',
                        ),
                        confirmColor: SchooKeepColors.error,
                      );
                      if (ok && context.mounted) {
                        await _run(() => cubit.removeGuardian(g.id), context.tr(en: 'Link removed.', ar: 'تمت إزالة الارتباط.'));
                      }
                    },
            ),
            ]),
          ),
      ],
    );
  }

  Widget _authorized(BuildContext context, Student s) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NurseSectionTitle(context.tr(en: 'Allowed to collect', ar: 'المفوضون بالاستلام'), count: s.authorizedPersons.length),
          Text(
            context.tr(en: 'Managed by the parents in their app.', ar: 'يديرها أولياء الأمور من تطبيقهم.'),
            style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
          ),
          const SizedBox(height: 6),
          if (s.authorizedPersons.isEmpty) NurseEmpty(message: context.tr(en: 'Nobody added yet.', ar: 'لم تتم إضافة أحد بعد.')),
          for (final a in s.authorizedPersons)
            NurseTile(
              leading: NurseAvatar(a.initials, size: 36, photoUrl: a.photoUrl),
              title: a.name,
              subtitle: [if (a.relationship != null) a.relationship!, if (a.phone != null) a.phone!].join(' · '),
              trailing: a.isActive
                  ? NurseChip(context.tr(en: 'Active', ar: 'فعّال'), color: SchooKeepColors.accent)
                  : NurseChip(context.tr(en: 'Inactive', ar: 'غير فعّال')),
            ),
        ],
      );

  Widget _visits(BuildContext context, StudentProfile p) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NurseSectionTitle(context.tr(en: 'Clinic visits', ar: 'زيارات العيادة'), count: p.visits.length),
          if (p.visits.isEmpty) NurseEmpty(message: context.tr(en: 'No clinic visits.', ar: 'لا توجد زيارات.')),
          for (final v in p.visits.take(10))
            NurseTile(
              leading: Icon(LucideIcons.stethoscope, color: v.isEmergency ? SchooKeepColors.error : SchooKeepColors.primary),
              title: nurseName(context, v.reason, v.reasonAr),
              subtitle: nurseDateTime(v.visitedAt?.toLocal()),
              onTap: () => context.push('/nurse/clinic/visit/${v.id}'),
            ),
        ],
      );
}
