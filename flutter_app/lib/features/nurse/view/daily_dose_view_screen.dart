import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/data_state.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/home_dose_report.dart';
import '../../../data/models/medication.dart';
import '../../../data/repositories/care_repository.dart';
import '../../../data/repositories/medication_repository.dart';
import '../../../data/repositories/student_repository.dart';
import '../cubit/daily_dose_cubit.dart';
import '../widgets/nurse_ui.dart';

/// Today's doses. Only approved medications appear; doses the parent gave at
/// home today are shown next to the schedule and must be acknowledged.
class DailyDoseViewScreen extends StatelessWidget {
  const DailyDoseViewScreen({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
        create: (_) => DailyDoseCubit(sl<MedicationRepository>(), sl<CareRepository>(), sl<StudentRepository>()),
        child: const _View(),
      );
}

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

  String _student(DailyDoseData d, int id) {
    final s = d.students[id];
    return s == null ? '#$id' : nurseName(context, s.name, s.nameAr);
  }

  Future<void> _give(DailyDoseData data, Medication m, DateTime? scheduledAt) async {
    final cubit = context.read<DailyDoseCubit>();
    final home = data.homeDosesFor(m);
    if (home.isNotEmpty) {
      final r = home.first;
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(LucideIcons.alertTriangle, color: SchooKeepColors.error, size: 36),
          title: Text(ctx.tr(en: 'Already given at home', ar: 'أُعطيت في المنزل')),
          content: Text(ctx.tr(
            en: 'The parent reported giving ${r.medicationName}${r.dosage == null ? '' : ' (${r.dosage})'} at ${nurseTime(r.givenAt)} today. '
                'Giving it again may be a double dose.',
            ar: 'أبلغ ولي الأمر أنه أعطى ${r.medicationName}${r.dosage == null ? '' : ' (${r.dosage})'} الساعة ${nurseTime(r.givenAt)} اليوم. '
                'إعطاؤه مرة أخرى قد يكون جرعة مضاعفة.',
          )),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(ctx.tr(en: 'Cancel', ar: 'إلغاء'))),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop('conflict'),
              child: Text(ctx.tr(en: 'Do not give', ar: 'عدم الإعطاء')),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: SchooKeepColors.error),
              onPressed: () => Navigator.of(ctx).pop('given'),
              child: Text(ctx.tr(en: 'Give anyway', ar: 'إعطاء رغم ذلك')),
            ),
          ],
        ),
      );
      if (choice == null || !mounted) return;
      if (choice == 'conflict') {
        await _run(
          () => cubit.logDose(m, 'conflict', scheduledFor: scheduledAt, notes: 'Given at home by the parent at ${nurseTime(r.givenAt)}.'),
          context.tr(en: 'Recorded as not given. The parent is told.', ar: 'سُجلت كجرعة لم تُعطَ. تم إبلاغ ولي الأمر.'),
        );
        return;
      }
    } else {
      final ok = await nurseConfirm(
        context,
        title: context.tr(en: 'Give dose?', ar: 'إعطاء الجرعة؟'),
        message: '${_student(data, m.studentId)} · ${nurseName(context, m.name, m.nameAr)} ${m.dosage ?? ''}',
        confirmLabel: context.tr(en: 'Given', ar: 'تم الإعطاء'),
      );
      if (!ok || !mounted) return;
    }
    await _run(() => cubit.logDose(m, 'given', scheduledFor: scheduledAt),
        context.tr(en: 'Dose recorded. The parent is told.', ar: 'تم تسجيل الجرعة وإبلاغ ولي الأمر.'));
  }

  Future<void> _notGiven(Medication m, DateTime? scheduledAt) async {
    final cubit = context.read<DailyDoseCubit>();
    final status = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(LucideIcons.userX),
              title: Text(ctx.tr(en: 'Student refused', ar: 'رفض الطالب')),
              onTap: () => Navigator.of(ctx).pop('refused'),
            ),
            ListTile(
              leading: const Icon(LucideIcons.clock),
              title: Text(ctx.tr(en: 'Missed (student did not come)', ar: 'فائتة (لم يحضر الطالب)')),
              onTap: () => Navigator.of(ctx).pop('missed'),
            ),
          ],
        ),
      ),
    );
    if (status == null || !mounted) return;
    await _run(() => cubit.logDose(m, status, scheduledFor: scheduledAt),
        context.tr(en: 'Recorded. The parent is told.', ar: 'تم التسجيل وإبلاغ ولي الأمر.'));
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<DailyDoseCubit>();
    return SchooKeepScaffold(
      roleContext: 'nurse',
      title: context.tr(en: "Today's doses", ar: 'جرعات اليوم'),
      onBack: () => context.safeBack('/nurse/medications'),
      body: BlocBuilder<DailyDoseCubit, DataState<DailyDoseData>>(
        builder: (context, state) => NurseAsync<DailyDoseData>(
          state: state,
          onRetry: cubit.load,
          builder: (d) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                NurseBanner(
                  text: context.tr(
                    en: 'Only medications approved by the parent and by you are listed. The parent is told about every dose.',
                    ar: 'تظهر هنا فقط الأدوية التي وافق عليها ولي الأمر ووافقتِ عليها. يُبلَّغ ولي الأمر بكل جرعة.',
                  ),
                ),
                NurseSectionTitle(context.tr(en: 'Given at home today', ar: 'أُعطيت في المنزل اليوم'), count: d.homeReports.length),
                if (d.homeReports.isEmpty)
                  NurseEmpty(message: context.tr(en: 'No home doses reported today.', ar: 'لم يُبلَّغ عن جرعات منزلية اليوم.')),
                for (final r in d.homeReports) _homeTile(context, d, r),
                NurseSectionTitle(context.tr(en: 'Schedule', ar: 'الجدول'), count: d.scheduled.length),
                if (d.scheduled.isEmpty)
                  NurseEmpty(message: context.tr(en: 'No doses scheduled today.', ar: 'لا جرعات مجدولة اليوم.'), icon: LucideIcons.clock),
                for (final s in d.scheduled) _scheduledTile(context, d, s),
                if (d.asNeeded.isNotEmpty) ...[
                  NurseSectionTitle(context.tr(en: 'When needed', ar: 'عند الحاجة'), count: d.asNeeded.length),
                  for (final m in d.asNeeded) _asNeededTile(context, d, m),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _homeTile(BuildContext context, DailyDoseData d, HomeDoseReport r) => NurseTile(
        accent: r.isAcknowledged ? null : SchooKeepColors.warning,
        leading: const Icon(LucideIcons.home, color: SchooKeepColors.warning),
        title: '${_student(d, r.studentId)} · ${r.medicationName}${r.dosage == null ? '' : ' ${r.dosage}'}',
        subtitle: [
          context.tr(en: 'Given at ${nurseTime(r.givenAt)}', ar: 'أُعطيت الساعة ${nurseTime(r.givenAt)}'),
          if ((r.notes ?? '').isNotEmpty) r.notes!,
          if (r.isAcknowledged) context.tr(en: 'Acknowledged', ar: 'تم الاطلاع'),
        ].join(' · '),
        trailing: r.isAcknowledged
            ? const Icon(LucideIcons.checkCircle, color: SchooKeepColors.accent)
            : TextButton(
                onPressed: _busy
                    ? null
                    : () => _run(() => context.read<DailyDoseCubit>().acknowledge(r),
                        context.tr(en: 'Acknowledged.', ar: 'تم الاطلاع.')),
                child: Text(context.tr(en: 'Acknowledge', ar: 'اطلعت')),
              ),
      );

  Widget _scheduledTile(BuildContext context, DailyDoseData d, ScheduledDose s) {
    final m = s.medication;
    final logged = s.logged;
    final home = d.homeDosesFor(m);
    final due = s.scheduledAt != null && s.scheduledAt!.isBefore(DateTime.now());
    return SchooKeepCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      borderColor: home.isNotEmpty && logged == null ? SchooKeepColors.error.withValues(alpha: 0.5) : SchooKeepColors.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(s.time ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: SchooKeepColors.primary)),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap: () => context.push('/nurse/medications/${m.id}'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_student(d, m.studentId), style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text('${nurseName(context, m.name, m.nameAr)} ${m.dosage ?? ''}',
                          style: const TextStyle(fontSize: 13, color: SchooKeepColors.textSecondary)),
                    ],
                  ),
                ),
              ),
              if (logged != null)
                NurseChip(_status(context, logged.status), color: logged.status == 'given' ? SchooKeepColors.accent : SchooKeepColors.warning)
              else if (due)
                NurseChip(context.tr(en: 'Due', ar: 'مستحقة'), color: SchooKeepColors.error),
            ],
          ),
          if (home.isNotEmpty && logged == null) ...[
            const SizedBox(height: 8),
            NurseBanner(
              color: SchooKeepColors.error,
              icon: LucideIcons.home,
              text: context.tr(
                en: 'The parent gave this at home at ${nurseTime(home.first.givenAt)}.',
                ar: 'أعطاه ولي الأمر في المنزل الساعة ${nurseTime(home.first.givenAt)}.',
              ),
            ),
          ],
          if (logged == null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(LucideIcons.check, size: 16),
                    label: Text(context.tr(en: 'Give', ar: 'إعطاء')),
                    onPressed: _busy ? null : () => _give(d, m, s.scheduledAt),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy ? null : () => _notGiven(m, s.scheduledAt),
                    child: Text(context.tr(en: 'Not given', ar: 'لم تُعطَ')),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _asNeededTile(BuildContext context, DailyDoseData d, Medication m) {
    final givenToday = d.administrations.where((a) => a.medicationId == m.id && a.status == 'given').length;
    return NurseTile(
      leading: const Icon(LucideIcons.pill, color: SchooKeepColors.primary),
      title: '${_student(d, m.studentId)} · ${nurseName(context, m.name, m.nameAr)} ${m.dosage ?? ''}',
      subtitle: [
        if ((m.instructions ?? '').isNotEmpty) m.instructions!,
        if (givenToday > 0) context.tr(en: 'Given today: $givenToday', ar: 'أُعطيت اليوم: $givenToday'),
        if (d.homeDosesFor(m).isNotEmpty) context.tr(en: 'Given at home today', ar: 'أُعطيت في المنزل اليوم'),
      ].join(' · '),
      trailing: TextButton(
        onPressed: _busy ? null : () => _give(d, m, null),
        child: Text(context.tr(en: 'Give', ar: 'إعطاء')),
      ),
    );
  }

  String _status(BuildContext context, String? s) => switch (s) {
        'given' => context.tr(en: 'Given', ar: 'أُعطيت'),
        'missed' => context.tr(en: 'Missed', ar: 'فائتة'),
        'refused' => context.tr(en: 'Refused', ar: 'مرفوضة'),
        'conflict' => context.tr(en: 'Held back', ar: 'لم تُعطَ'),
        _ => context.tr(en: 'Pending', ar: 'قيد الانتظار'),
      };
}
