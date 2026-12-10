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
import '../../../data/models/medication.dart';
import '../../../data/models/student.dart';
import '../../../data/repositories/medication_repository.dart';
import '../../../data/repositories/student_repository.dart';
import '../cubit/medication_detail_cubit.dart';
import '../widgets/medication_status.dart';
import '../widgets/nurse_ui.dart';

/// One medication: the parent's approval, the prescription, and the nurse's
/// actions (approve, decline, pause, resume, low supply, edit).
class NurseMedicationDetailScreen extends StatelessWidget {
  const NurseMedicationDetailScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) => BlocProvider(
        create: (_) => MedicationDetailCubit(sl<MedicationRepository>(), sl<StudentRepository>(), int.tryParse(id) ?? 0),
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

  Future<void> _act(Future<String?> Function() action, String success) async {
    setState(() => _busy = true);
    final error = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    nurseSnack(context, error ?? success, error: error != null);
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<MedicationDetailCubit>();
    return SchooKeepScaffold(
      roleContext: 'nurse',
      title: context.tr(en: 'Medication', ar: 'الدواء'),
      onBack: () => context.safeBack('/nurse/medications'),
      body: BlocBuilder<MedicationDetailCubit, DataState<MedicationDetail>>(
        builder: (context, state) => NurseAsync<MedicationDetail>(
          state: state,
          onRetry: cubit.load,
          builder: (d) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(context, d),
                NurseSectionTitle(context.tr(en: 'Approval', ar: 'الموافقة')),
                _handOff(context, d),
                NurseSectionTitle(context.tr(en: 'Treatment', ar: 'العلاج')),
                _details(context, d.medication),
                NurseSectionTitle(context.tr(en: 'Actions', ar: 'الإجراءات')),
                _actions(context, d),
                if (d.medication.administrations.isNotEmpty) ...[
                  NurseSectionTitle(context.tr(en: 'Recent doses', ar: 'الجرعات الأخيرة')),
                  for (final a in d.medication.administrations.take(10))
                    NurseTile(
                      leading: Icon(
                        a.status == 'given' ? LucideIcons.checkCircle : LucideIcons.xCircle,
                        color: a.status == 'given' ? SchooKeepColors.accent : SchooKeepColors.warning,
                      ),
                      title: _doseStatus(context, a.status),
                      subtitle: nurseDateTime(nurseParse(a.administeredAt ?? a.scheduledFor)),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, MedicationDetail d) {
    final m = d.medication;
    final s = d.student;
    return SchooKeepCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(nurseName(context, m.name, m.nameAr),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              ),
              MedicationStateChip(m),
            ],
          ),
          if (m.dosage != null) Text(m.dosage!, style: const TextStyle(color: SchooKeepColors.textSecondary)),
          if (s != null) ...[
            const Divider(height: 20),
            InkWell(
              onTap: () => context.push('/nurse/students/${s.id}'),
              child: Row(
                children: [
                  NurseAvatar(s.initials, size: 32, photoUrl: s.photoUrl),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${nurseName(context, s.name, s.nameAr)}${s.classLabel.isEmpty ? '' : ' · ${s.classLabel}'}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (s.hasSevereAllergy) NurseChip(context.tr(en: 'Severe allergy', ar: 'حساسية شديدة'), color: SchooKeepColors.error),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _handOff(BuildContext context, MedicationDetail d) {
    final m = d.medication;
    final parentName = d.approvedByParentName;
    final pausedByParent = _pausedByParent(d);
    return SchooKeepCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _step(
            context,
            done: m.parentAuthorized,
            title: context.tr(en: 'Parent approval', ar: 'موافقة ولي الأمر'),
            detail: m.parentAuthorized
                ? context.tr(
                    en: 'Approved${parentName == null ? '' : ' by $parentName'} on ${nurseDateTime(nurseParse(m.parentAuthorizedAt))}',
                    ar: 'تمت الموافقة${parentName == null ? '' : ' من $parentName'} بتاريخ ${nurseDateTime(nurseParse(m.parentAuthorizedAt))}',
                  )
                : context.tr(en: 'The parent has not approved this medication yet.', ar: 'لم يوافق ولي الأمر على هذا الدواء بعد.'),
          ),
          const SizedBox(height: 12),
          _step(
            context,
            done: m.hasPrescription,
            title: context.tr(en: "Doctor's prescription", ar: 'وصفة الطبيب'),
            detail: m.hasPrescription
                ? [
                    m.prescription?.title ?? context.tr(en: 'Prescription attached', ar: 'الوصفة مرفقة'),
                    if (m.prescribedBy != null) m.prescribedBy!,
                  ].join(' · ')
                : context.tr(en: 'No prescription attached. The parent attaches it in the app.', ar: 'لا توجد وصفة مرفقة. يرفقها ولي الأمر من التطبيق.'),
            action: m.hasPrescription
                ? TextButton.icon(
                    icon: const Icon(LucideIcons.fileText, size: 16),
                    label: Text(context.tr(en: 'Open prescription', ar: 'فتح الوصفة')),
                    onPressed: () => context.push('/nurse/documents/review/${m.prescriptionDocumentId}'),
                  )
                : null,
          ),
          const SizedBox(height: 12),
          _step(
            context,
            done: m.isApproved,
            title: context.tr(en: 'Your check', ar: 'مراجعتك'),
            detail: m.isApproved
                ? context.tr(en: 'Approved on ${nurseDateTime(nurseParse(m.approvedAt))}', ar: 'تمت الموافقة بتاريخ ${nurseDateTime(nurseParse(m.approvedAt))}')
                : m.isDeclined
                    ? context.tr(en: 'Declined: ${m.declinedReason ?? ''}', ar: 'مرفوض: ${m.declinedReason ?? ''}')
                    : context.tr(en: 'Not approved yet.', ar: 'لم تتم الموافقة بعد.'),
          ),
          if (m.isSuspended) ...[
            const SizedBox(height: 12),
            NurseBanner(
              color: SchooKeepColors.warning,
              icon: LucideIcons.pauseCircle,
              text: [
                pausedByParent
                    ? context.tr(en: 'Paused by the parent', ar: 'أوقفه ولي الأمر مؤقتاً')
                    : context.tr(en: 'Paused', ar: 'موقوف مؤقتاً'),
                nurseDateTime(nurseParse(m.suspendedAt)),
                if ((m.suspendedReason ?? '').isNotEmpty) m.suspendedReason!,
              ].join(' · '),
            ),
          ],
        ],
      ),
    );
  }

  bool _pausedByParent(MedicationDetail d) {
    final by = d.medication.suspendedBy;
    if (by == null) return false;
    return (d.student?.guardians ?? const <Guardian>[]).any((g) => g.id == by);
  }

  Widget _step(BuildContext context, {required bool done, required String title, required String detail, Widget? action}) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(done ? LucideIcons.checkCircle : LucideIcons.circle,
              size: 20, color: done ? SchooKeepColors.accent : SchooKeepColors.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(detail, style: const TextStyle(fontSize: 13, color: SchooKeepColors.textSecondary)),
                ?action,
              ],
            ),
          ),
        ],
      );

  Widget _details(BuildContext context, Medication m) => SchooKeepCard(
        child: Column(
          children: [
            NurseKeyValue(context.tr(en: 'Dose', ar: 'الجرعة'), m.dosage),
            NurseKeyValue(context.tr(en: 'Route', ar: 'طريقة الإعطاء'), m.route),
            NurseKeyValue(context.tr(en: 'Dose times', ar: 'أوقات الجرعات'), medicationTimes(m)),
            NurseKeyValue(context.tr(en: 'Instructions', ar: 'التعليمات'), m.instructions),
            NurseKeyValue(context.tr(en: 'Prescribed by', ar: 'الطبيب الواصف'), m.prescribedBy),
            NurseKeyValue(context.tr(en: 'Supply at school', ar: 'الكمية في المدرسة'),
                m.supplyCount == null ? null : '${m.supplyCount}${m.lowSupplyThreshold == null ? '' : ' (${context.tr(en: 'alert at', ar: 'تنبيه عند')} ${m.lowSupplyThreshold})'}'),
            NurseKeyValue(context.tr(en: 'Start', ar: 'البداية'), m.startDate),
            NurseKeyValue(context.tr(en: 'End', ar: 'النهاية'), m.endDate),
          ],
        ),
      );

  Widget _actions(BuildContext context, MedicationDetail d) {
    final m = d.medication;
    final cubit = context.read<MedicationDetailCubit>();
    final canApprove = m.isPending && m.parentAuthorized && m.hasPrescription;
    final whyNot = !m.isPending
        ? null
        : !m.parentAuthorized
            ? context.tr(en: 'You can approve once the parent has approved it.', ar: 'يمكنك الموافقة بعد موافقة ولي الأمر.')
            : !m.hasPrescription
                ? context.tr(en: "You can approve once the doctor's prescription is attached.", ar: 'يمكنك الموافقة بعد إرفاق وصفة الطبيب.')
                : null;
    final children = <Widget>[];
    void add(Widget w) => children.addAll([w, const SizedBox(height: 8)]);

    if (m.isPending) {
      add(SchooKeepButton(
        label: context.tr(en: 'Approve', ar: 'موافقة'),
        icon: LucideIcons.checkCircle,
        onPressed: (_busy || !canApprove)
            ? null
            : () async {
                final ok = await nurseConfirm(
                  context,
                  title: context.tr(en: 'Approve this medication?', ar: 'الموافقة على هذا الدواء؟'),
                  message: context.tr(
                    en: 'You checked the prescription. After approval, doses can be given at school. The parent is notified.',
                    ar: 'تحققت من الوصفة. بعد الموافقة يمكن إعطاء الجرعات في المدرسة. سيتم إشعار ولي الأمر.',
                  ),
                );
                if (ok && context.mounted) {
                  await _act(cubit.approve, context.tr(en: 'Medication approved.', ar: 'تمت الموافقة على الدواء.'));
                }
              },
      ));
      if (whyNot != null) add(NurseBanner(text: whyNot, color: SchooKeepColors.warning));
      add(SchooKeepButton(
        label: context.tr(en: 'Decline', ar: 'رفض'),
        icon: LucideIcons.xCircle,
        variant: SchooKeepButtonVariant.danger,
        onPressed: _busy
            ? null
            : () async {
                final reason = await nursePromptText(
                  context,
                  title: context.tr(en: 'Decline medication', ar: 'رفض الدواء'),
                  label: context.tr(en: 'Reason (sent to the parent)', ar: 'السبب (يُرسل إلى ولي الأمر)'),
                  confirmColor: SchooKeepColors.error,
                );
                if (reason != null && context.mounted) {
                  await _act(() => cubit.decline(reason), context.tr(en: 'Medication declined.', ar: 'تم رفض الدواء.'));
                }
              },
      ));
    }
    if (m.isPending || m.isApproved) {
      add(SchooKeepButton(
        label: context.tr(en: 'Pause', ar: 'إيقاف مؤقت'),
        icon: LucideIcons.pauseCircle,
        variant: SchooKeepButtonVariant.outline,
        onPressed: _busy
            ? null
            : () async {
                final reason = await nursePromptText(
                  context,
                  title: context.tr(en: 'Pause medication', ar: 'إيقاف الدواء مؤقتاً'),
                  label: context.tr(en: 'Reason (sent to the parent)', ar: 'السبب (يُرسل إلى ولي الأمر)'),
                );
                if (reason != null && context.mounted) {
                  await _act(() => cubit.suspend(reason), context.tr(en: 'Medication paused.', ar: 'تم إيقاف الدواء مؤقتاً.'));
                }
              },
      ));
    }
    if (m.isSuspended) {
      if (_pausedByParent(d)) {
        add(NurseBanner(
          text: context.tr(
            en: 'The parent paused this medication; only the parent can resume it.',
            ar: 'أوقف ولي الأمر هذا الدواء؛ ولا يستأنفه إلا ولي الأمر.',
          ),
          color: SchooKeepColors.warning,
        ));
      }
      add(SchooKeepButton(
        label: context.tr(en: 'Resume', ar: 'استئناف'),
        icon: LucideIcons.playCircle,
        onPressed: _busy ? null : () => _act(cubit.resume, context.tr(en: 'Medication resumed.', ar: 'تم استئناف الدواء.')),
      ));
    }
    if (!m.isDeclined) {
      add(SchooKeepButton(
        label: context.tr(en: 'Notify parents: low supply', ar: 'إبلاغ ولي الأمر: الكمية منخفضة'),
        icon: LucideIcons.bell,
        variant: m.isLowSupply ? SchooKeepButtonVariant.primary : SchooKeepButtonVariant.outline,
        onPressed: _busy
            ? null
            : () => _act(cubit.notifyLowSupply,
                context.tr(en: 'The parents were told to bring more.', ar: 'تم إبلاغ ولي الأمر بإحضار كمية إضافية.')),
      ));
      add(SchooKeepButton(
        label: context.tr(en: 'Edit', ar: 'تعديل'),
        icon: LucideIcons.edit3,
        variant: SchooKeepButtonVariant.outline,
        onPressed: _busy
            ? null
            : () async {
                await context.push('/nurse/medications/${m.id}/edit');
                if (mounted) cubit.load();
              },
      ));
      add(NurseBanner(
        text: context.tr(
          en: 'Changing the name, dose, route or instructions sends the medication back to the parent for approval.',
          ar: 'تعديل الاسم أو الجرعة أو طريقة الإعطاء أو التعليمات يعيد الدواء إلى ولي الأمر للموافقة من جديد.',
        ),
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }

  String _doseStatus(BuildContext context, String? s) => switch (s) {
        'given' => context.tr(en: 'Given', ar: 'أُعطيت'),
        'missed' => context.tr(en: 'Missed', ar: 'فائتة'),
        'refused' => context.tr(en: 'Refused', ar: 'رفضها الطالب'),
        'conflict' => context.tr(en: 'Not given (conflict)', ar: 'لم تُعطَ (تعارض)'),
        _ => context.tr(en: 'Pending', ar: 'قيد الانتظار'),
      };
}
