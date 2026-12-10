import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/auth_user.dart';
import '../../../data/models/dose_administration.dart';
import '../../../data/models/home_dose_report.dart';
import '../../../data/models/medication.dart';
import '../../../data/repositories/care_repository.dart';
import '../../../data/repositories/medication_repository.dart';
import '../widgets/labels.dart';
import '../widgets/load_cubit.dart';
import '../widgets/parent_ui.dart';

/// `/parent/app/medications`: the child's medications with their state in the
/// Jordan hand-off (parent approves with the prescription → nurse checks →
/// active), the doses given at school and the doses reported from home.
class ParentMedicationsScreen extends StatelessWidget {
  const ParentMedicationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: ParentPage(
        title: context.tr(en: 'Medications', ar: 'الأدوية'),
        inShell: true,
        showAiButton: true,
        actions: [
          IconButton(
            tooltip: context.tr(en: 'Add a medication', ar: 'إضافة دواء'),
            onPressed: () => context.push('/parent/app/medications/new'),
            icon: const Icon(LucideIcons.plusCircle, color: SchooKeepColors.primary),
          ),
        ],
        body: ChildScope(
          builder: (context, child) => Column(
            children: [
              Material(
                color: SchooKeepColors.surface,
                child: TabBar(
                  labelColor: SchooKeepColors.primary,
                  indicatorColor: SchooKeepColors.primary,
                  unselectedLabelColor: SchooKeepColors.textSecondary,
                  tabs: [
                    Tab(text: context.tr(en: 'Medications', ar: 'الأدوية')),
                    Tab(text: context.tr(en: 'At school', ar: 'في المدرسة')),
                    Tab(text: context.tr(en: 'At home', ar: 'في المنزل')),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _MedicationList(child: child),
                    _SchoolDoses(child: child),
                    _HomeDoses(child: child),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MedicationList extends StatelessWidget {
  const _MedicationList({required this.child});

  final ChildSummary child;

  @override
  Widget build(BuildContext context) {
    return LoadView<List<Medication>>(
      load: () async {
        final items = (await sl<MedicationRepository>().list(studentId: child.id)).items;
        int rank(Medication m) => m.awaitsParent ? 0 : m.isPending ? 1 : m.isApproved ? 2 : m.isSuspended ? 3 : 4;
        return items..sort((a, b) => rank(a).compareTo(rank(b)));
      },
      isEmpty: (l) => l.isEmpty,
      empty: EmptyState(
        icon: LucideIcons.pill,
        title: context.tr(en: 'No medications at school', ar: 'لا توجد أدوية في المدرسة'),
        message: context.tr(
          en: 'If ${firstName(context, child)} needs a medicine at school, add it with the doctor\'s prescription. The nurse checks it before any dose is given.',
          ar: 'إذا احتاج ${firstName(context, child)} إلى دواء في المدرسة فأضفه مع الوصفة الطبية. تراجعه الممرضة قبل إعطاء أي جرعة.',
        ),
        action: SchooKeepButton(
          label: context.tr(en: 'Add a medication', ar: 'إضافة دواء'),
          icon: LucideIcons.plus,
          fullWidth: false,
          onPressed: () => context.push('/parent/app/medications/new'),
        ),
      ),
      builder: (context, meds, reload) => RefreshIndicator(
        onRefresh: reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
          children: [
            NoticeBox(
              icon: LucideIcons.info,
              text: context.tr(
                en: 'No dose is given at school until you approve the medication with the doctor\'s prescription and the nurse has checked it.',
                ar: 'لا تُعطى أي جرعة في المدرسة قبل موافقتك على الدواء مع الوصفة الطبية ومراجعة الممرضة لها.',
              ),
            ),
            for (final m in meds) MedicationCard(medication: m, onChanged: reload),
          ],
        ),
      ),
    );
  }
}

/// One medication with its state and the parent's next step.
class MedicationCard extends StatelessWidget {
  const MedicationCard({super.key, required this.medication, required this.onChanged});

  final Medication medication;
  final Future<void> Function() onChanged;

  Future<void> _open(BuildContext context) async {
    await context.push('/parent/app/medications/${medication.id}');
    await onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final m = medication;
    final state = medicationState(context, m);
    return SchooKeepCard(
      margin: const EdgeInsets.only(bottom: 10),
      onTap: () => _open(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(medicationName(context, m), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    if (m.dosage != null) Text(m.dosage!, style: const TextStyle(color: SchooKeepColors.textSecondary)),
                  ],
                ),
              ),
              StatusChip(state.text, state.color),
            ],
          ),
          if (m.doses.isNotEmpty)
            InfoLine(LucideIcons.clock, m.doses.map((d) => d.scheduledTime).nonNulls.join(' · ')),
          if (m.instructions?.isNotEmpty ?? false) InfoLine(LucideIcons.info, m.instructions!),
          if (m.isDeclined && m.declinedReason != null)
            InfoLine(LucideIcons.xCircle, context.tr(en: 'Reason: ${m.declinedReason}', ar: 'السبب: ${m.declinedReason}'),
                color: SchooKeepColors.error),
          if (m.isSuspended && m.suspendedReason != null)
            InfoLine(LucideIcons.pauseCircle,
                context.tr(en: 'Paused: ${m.suspendedReason}', ar: 'سبب الإيقاف: ${m.suspendedReason}')),
          if (m.isLowSupply)
            InfoLine(
              LucideIcons.alertTriangle,
              context.tr(
                en: 'Supply at school is low (${m.supplyCount} left). Please send more.',
                ar: 'الكمية في المدرسة قليلة (متبقٍ ${m.supplyCount}). يرجى إرسال المزيد.',
              ),
              color: SchooKeepColors.warning,
            ),
          if (m.awaitsNurse && !m.hasPrescription)
            InfoLine(
              LucideIcons.fileWarning,
              context.tr(
                en: 'No prescription attached yet. The nurse needs it to approve.',
                ar: 'لم تُرفق وصفة طبية بعد. تحتاجها الممرضة للموافقة.',
              ),
              color: SchooKeepColors.warning,
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (m.awaitsParent)
                _SmallButton(
                  label: context.tr(en: 'Review and approve', ar: 'مراجعة وموافقة'),
                  icon: LucideIcons.checkCircle,
                  onTap: () => _open(context),
                  filled: true,
                ),
              if (m.awaitsParent)
                _SmallButton(
                  label: context.tr(en: 'Decline', ar: 'رفض'),
                  icon: LucideIcons.xCircle,
                  color: SchooKeepColors.error,
                  onTap: () async {
                    if (await declineMedication(context, m)) await onChanged();
                  },
                ),
              if (m.awaitsNurse && !m.hasPrescription)
                _SmallButton(
                  label: context.tr(en: 'Attach prescription', ar: 'إرفاق الوصفة'),
                  icon: LucideIcons.paperclip,
                  onTap: () => _open(context),
                  filled: true,
                ),
              if (m.isApproved)
                _SmallButton(
                  label: context.tr(en: 'Pause at school', ar: 'إيقاف مؤقت في المدرسة'),
                  icon: LucideIcons.pauseCircle,
                  onTap: () async {
                    if (await pauseMedication(context, m)) await onChanged();
                  },
                ),
              if (m.isSuspended)
                _SmallButton(
                  label: context.tr(en: 'Resume', ar: 'استئناف'),
                  icon: LucideIcons.playCircle,
                  onTap: () async {
                    if (await resumeMedication(context, m)) await onChanged();
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.color = SchooKeepColors.primary,
    this.filled = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final style = filled
        ? FilledButton.styleFrom(backgroundColor: color, visualDensity: VisualDensity.compact)
        : OutlinedButton.styleFrom(
            foregroundColor: color,
            side: BorderSide(color: color),
            visualDensity: VisualDensity.compact,
          );
    return filled
        ? FilledButton.icon(style: style, onPressed: onTap, icon: Icon(icon, size: 16), label: Text(label))
        : OutlinedButton.icon(style: style, onPressed: onTap, icon: Icon(icon, size: 16), label: Text(label));
  }
}

// ---- Actions shared with the detail screen ----

Future<bool> declineMedication(BuildContext context, Medication m) async {
  final reason = await askReason(
    context,
    title: context.tr(en: 'Decline this medication?', ar: 'رفض هذا الدواء؟'),
    message: context.tr(
      en: 'The nurse will not give ${medicationName(context, m)} at school and will see your reason.',
      ar: 'لن تعطي الممرضة ${medicationName(context, m)} في المدرسة وسترى سببك.',
    ),
    hint: context.tr(en: 'Reason', ar: 'السبب'),
    confirmLabel: context.tr(en: 'Decline', ar: 'رفض'),
    danger: true,
  );
  if (reason == null || !context.mounted) return false;
  return runAction(
    context,
    () => sl<MedicationRepository>().decline(m.id, reason),
    success: context.tr(en: 'Medication declined. The nurse was told.', ar: 'تم رفض الدواء وإبلاغ الممرضة.'),
  );
}

Future<bool> pauseMedication(BuildContext context, Medication m) async {
  final reason = await askReason(
    context,
    title: context.tr(en: 'Pause the school dose?', ar: 'إيقاف الجرعة المدرسية مؤقتاً؟'),
    message: context.tr(
      en: 'The nurse will not give ${medicationName(context, m)} until you resume it.',
      ar: 'لن تعطي الممرضة ${medicationName(context, m)} حتى تستأنفه.',
    ),
    hint: context.tr(en: 'Reason (for example: doctor stopped it)', ar: 'السبب (مثلاً: أوقفه الطبيب)'),
    confirmLabel: context.tr(en: 'Pause', ar: 'إيقاف مؤقت'),
  );
  if (reason == null || !context.mounted) return false;
  return runAction(
    context,
    () => sl<MedicationRepository>().suspend(m.id, reason),
    success: context.tr(en: 'Paused. The nurse was told.', ar: 'تم الإيقاف المؤقت وإبلاغ الممرضة.'),
  );
}

Future<bool> resumeMedication(BuildContext context, Medication m) async {
  final ok = await confirmDialog(
    context,
    title: context.tr(en: 'Resume the school dose?', ar: 'استئناف الجرعة المدرسية؟'),
    message: context.tr(
      en: 'The nurse may give ${medicationName(context, m)} again as prescribed.',
      ar: 'يمكن للممرضة إعطاء ${medicationName(context, m)} مجدداً حسب الوصفة.',
    ),
    confirmLabel: context.tr(en: 'Resume', ar: 'استئناف'),
  );
  if (!ok || !context.mounted) return false;
  return runAction(
    context,
    () => sl<MedicationRepository>().resume(m.id),
    success: context.tr(en: 'Resumed.', ar: 'تم الاستئناف.'),
  );
}

// ---- Doses given at school ----

class _SchoolDoses extends StatelessWidget {
  const _SchoolDoses({required this.child});

  final ChildSummary child;

  @override
  Widget build(BuildContext context) {
    return LoadView<(List<DoseAdministration>, Map<int, Medication>)>(
      load: () async {
        final repo = sl<MedicationRepository>();
        final (doses, meds) = await (repo.doseAdministrations(studentId: child.id), repo.list(studentId: child.id)).wait;
        return (doses.items, {for (final m in meds.items) m.id: m});
      },
      isEmpty: (d) => d.$1.isEmpty,
      empty: EmptyState(
        icon: LucideIcons.clipboardList,
        title: context.tr(en: 'No doses recorded at school', ar: 'لا توجد جرعات مسجلة في المدرسة'),
        message: context.tr(
          en: 'Every dose the nurse gives, misses or that the child refuses appears here.',
          ar: 'تظهر هنا كل جرعة تعطيها الممرضة أو تفوت أو يرفضها الطفل.',
        ),
      ),
      builder: (context, data, reload) {
        final (doses, meds) = data;
        return RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
            children: [for (final d in doses) DoseTile(dose: d, medication: meds[d.medicationId])],
          ),
        );
      },
    );
  }
}

class DoseTile extends StatelessWidget {
  const DoseTile({super.key, required this.dose, this.medication});

  final DoseAdministration dose;
  final Medication? medication;

  @override
  Widget build(BuildContext context) {
    final s = doseStatus(context, dose.status);
    final at = parseDate(dose.administeredAt) ?? parseDate(dose.scheduledFor);
    return SchooKeepCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Icon(LucideIcons.pill, color: s.color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  medication == null ? context.tr(en: 'Medication', ar: 'دواء') : medicationName(context, medication!),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(fmtDateTime(at), style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary)),
                if (dose.notes?.isNotEmpty ?? false)
                  Text(dose.notes!, style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary)),
              ],
            ),
          ),
          StatusChip(s.text, s.color),
        ],
      ),
    );
  }
}

// ---- Doses given at home ----

class _HomeDoses extends StatelessWidget {
  const _HomeDoses({required this.child});

  final ChildSummary child;

  @override
  Widget build(BuildContext context) {
    final report = SchooKeepButton(
      label: context.tr(en: 'Report a dose given at home', ar: 'الإبلاغ عن جرعة أُعطيت بالمنزل'),
      icon: LucideIcons.plus,
      onPressed: () => context.push('/parent/app/report-home-dose'),
    );
    return LoadView<List<HomeDoseReport>>(
      load: () async => (await sl<CareRepository>().homeDoseReports(studentId: child.id)).items,
      isEmpty: (l) => l.isEmpty,
      empty: EmptyState(
        icon: LucideIcons.home,
        title: context.tr(en: 'No home doses reported', ar: 'لم يُبلّغ عن جرعات منزلية'),
        message: context.tr(
          en: 'If you gave a medicine this morning, tell the nurse so it is not given twice.',
          ar: 'إذا أعطيت دواءً هذا الصباح فأبلغ الممرضة حتى لا يُعطى مرتين.',
        ),
        action: report,
      ),
      builder: (context, reports, reload) => RefreshIndicator(
        onRefresh: reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
          children: [
            report,
            const SizedBox(height: 12),
            for (final r in reports) HomeDoseTile(report: r),
          ],
        ),
      ),
    );
  }
}

class HomeDoseTile extends StatelessWidget {
  const HomeDoseTile({super.key, required this.report});

  final HomeDoseReport report;

  @override
  Widget build(BuildContext context) {
    final r = report;
    return SchooKeepCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  [r.medicationName, ?r.dosage].join(' · '),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              r.isAcknowledged
                  ? StatusChip(context.tr(en: 'Seen by the nurse', ar: 'اطّلعت عليه الممرضة'), SchooKeepColors.accent,
                      icon: LucideIcons.checkCheck)
                  : StatusChip(context.tr(en: 'Not seen yet', ar: 'لم يُطّلع عليه بعد'), SchooKeepColors.warning),
            ],
          ),
          InfoLine(LucideIcons.clock, context.tr(en: 'Given at ${fmtDateTime(r.givenAt)}', ar: 'أُعطيت في ${fmtDateTime(r.givenAt)}')),
          if (r.notes?.isNotEmpty ?? false) InfoLine(LucideIcons.stickyNote, r.notes!),
        ],
      ),
    );
  }
}
