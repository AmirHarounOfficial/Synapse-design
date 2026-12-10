import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/api_error.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/dose_administration.dart';
import '../../../data/models/medication.dart';
import '../../../data/repositories/document_repository.dart';
import '../../../data/repositories/medication_repository.dart';
import '../widgets/labels.dart';
import '../widgets/load_cubit.dart';
import '../widgets/parent_ui.dart';
import '../widgets/pick_file.dart';
import 'parent_medications_screen.dart';

/// Uploads the doctor's prescription for [studentId]; returns the document id.
Future<int> uploadPrescription(PickedFile file, {required int studentId, required String medicationName}) async {
  final doc = await sl<DocumentRepository>().uploadBytes(
    bytes: file.bytes,
    filename: file.name,
    studentId: studentId,
    type: 'prescription',
    title: 'Prescription — $medicationName',
  );
  return doc.id;
}

/// `/parent/app/medications/:id`: review a medication, approve it with the
/// doctor's prescription, decline it, pause or resume it, and its school doses.
class ParentMedicationDetailScreen extends StatelessWidget {
  const ParentMedicationDetailScreen({super.key, required this.medicationId});

  final int medicationId;

  @override
  Widget build(BuildContext context) {
    return ParentPage(
      title: context.tr(en: 'Medication', ar: 'الدواء'),
      onBack: () => context.safeBack('/parent/app/medications'),
      body: LoadView<(Medication, List<DoseAdministration>)>(
        load: () async {
          final repo = sl<MedicationRepository>();
          final m = await repo.show(medicationId);
          final doses = await repo.doseAdministrations(studentId: m.studentId);
          return (m, doses.items.where((d) => d.medicationId == m.id).toList());
        },
        builder: (context, data, reload) => _Detail(medication: data.$1, doses: data.$2, reload: reload),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.medication, required this.doses, required this.reload});

  final Medication medication;
  final List<DoseAdministration> doses;
  final Future<void> Function() reload;

  @override
  Widget build(BuildContext context) {
    final m = medication;
    final state = medicationState(context, m);
    final child = ParentChildren.byId(m.studentId);
    return RefreshIndicator(
      onRefresh: reload,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          SchooKeepCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(medicationName(context, m),
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    ),
                    StatusChip(state.text, state.color),
                  ],
                ),
                if (child != null) InfoLine(LucideIcons.user, childName(context, child)),
                _Field(context.tr(en: 'Dose', ar: 'الجرعة'), m.dosage),
                _Field(context.tr(en: 'How it is taken', ar: 'طريقة الإعطاء'), m.route == null ? null : optionLabel(context, medicationRoutes, m.route!)),
                _Field(context.tr(en: 'Instructions', ar: 'التعليمات'), m.instructions),
                _Field(context.tr(en: 'Prescribed by', ar: 'الطبيب الواصف'), m.prescribedBy),
                _Field(
                  context.tr(en: 'Times at school', ar: 'الأوقات في المدرسة'),
                  m.doses.isEmpty
                      ? context.tr(en: 'When needed', ar: 'عند الحاجة')
                      : m.doses.map((d) => [d.scheduledTime, d.label].nonNulls.join(' ')).join(' · '),
                ),
                if (m.startDate != null || m.endDate != null)
                  _Field(context.tr(en: 'Period', ar: 'المدة'), '${fmtIsoDate(m.startDate)} → ${fmtIsoDate(m.endDate)}'),
                if (m.supplyCount != null)
                  _Field(context.tr(en: 'Supply at school', ar: 'الكمية في المدرسة'), '${m.supplyCount}'),
                if (m.isDeclined) _Field(context.tr(en: 'Reason declined', ar: 'سبب الرفض'), m.declinedReason),
                if (m.isSuspended) _Field(context.tr(en: 'Reason paused', ar: 'سبب الإيقاف'), m.suspendedReason),
              ],
            ),
          ),
          SectionTitle(context.tr(en: 'Steps', ar: 'الخطوات')),
          _Steps(medication: m),
          if (m.awaitsParent) _ApproveSection(medication: m, onDone: reload),
          if (m.awaitsNurse && !m.hasPrescription) _ApproveSection(medication: m, onDone: reload, attachOnly: true),
          if (m.isApproved || m.isSuspended) ...[
            const SizedBox(height: 16),
            if (m.isApproved)
              SchooKeepButton(
                label: context.tr(en: 'Pause the school dose', ar: 'إيقاف الجرعة المدرسية مؤقتاً'),
                icon: LucideIcons.pauseCircle,
                variant: SchooKeepButtonVariant.outline,
                onPressed: () async {
                  if (await pauseMedication(context, m)) await reload();
                },
              ),
            if (m.isSuspended)
              SchooKeepButton(
                label: context.tr(en: 'Resume the school dose', ar: 'استئناف الجرعة المدرسية'),
                icon: LucideIcons.playCircle,
                onPressed: () async {
                  if (await resumeMedication(context, m)) await reload();
                },
              ),
          ],
          SectionTitle(context.tr(en: 'Doses at school', ar: 'الجرعات في المدرسة')),
          if (doses.isEmpty)
            Text(context.tr(en: 'No doses recorded yet.', ar: 'لا توجد جرعات مسجلة بعد.'),
                style: const TextStyle(color: SchooKeepColors.textSecondary))
          else
            for (final d in doses) DoseTile(dose: d, medication: m),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field(this.label, this.value);

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    if (value == null || value!.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary)),
          Text(value!, style: const TextStyle(fontSize: 14)),
        ],
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.medication});

  final Medication medication;

  @override
  Widget build(BuildContext context) {
    final m = medication;
    Widget step(bool done, String title, String? sub, {bool failed = false}) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                failed ? LucideIcons.xCircle : (done ? LucideIcons.checkCircle2 : LucideIcons.circle),
                size: 20,
                color: failed ? SchooKeepColors.error : (done ? SchooKeepColors.accent : SchooKeepColors.textSecondary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    if (sub != null) Text(sub, style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary)),
                  ],
                ),
              ),
            ],
          ),
        );
    return SchooKeepCard(
      child: Column(
        children: [
          step(
            m.parentAuthorized,
            context.tr(en: 'You approve it', ar: 'موافقتك'),
            m.parentAuthorized ? fmtDateTime(parseDate(m.parentAuthorizedAt)) : null,
            failed: m.isDeclined && !m.parentAuthorized,
          ),
          step(
            m.hasPrescription,
            context.tr(en: "Doctor's prescription attached", ar: 'إرفاق وصفة الطبيب'),
            m.prescription?.title,
          ),
          step(
            m.approvedAt != null,
            context.tr(en: 'The nurse checks the prescription', ar: 'مراجعة الممرضة للوصفة'),
            m.approvedAt != null ? fmtDateTime(parseDate(m.approvedAt)) : null,
            failed: m.isDeclined && m.parentAuthorized,
          ),
          step(
            m.canBeGiven,
            context.tr(en: 'Can be given at school', ar: 'يمكن إعطاؤه في المدرسة'),
            null,
          ),
        ],
      ),
    );
  }
}

/// Parent approves the medication with the doctor's prescription (or only
/// attaches the prescription when they already approved it).
class _ApproveSection extends StatefulWidget {
  const _ApproveSection({required this.medication, required this.onDone, this.attachOnly = false});

  final Medication medication;
  final Future<void> Function() onDone;
  final bool attachOnly;

  @override
  State<_ApproveSection> createState() => _ApproveSectionState();
}

class _ApproveSectionState extends State<_ApproveSection> {
  PickedFile? _file;
  bool _reviewed = false;
  bool _busy = false;

  Medication get m => widget.medication;

  bool get _canSubmit =>
      !_busy && (_file != null || (m.hasPrescription && !widget.attachOnly)) && (_reviewed || widget.attachOnly);

  Future<void> _pick() async {
    final f = await pickDocumentFile(context);
    if (f == null || !mounted) return;
    if (f.bytes.length > maxUploadBytes) {
      showSnack(context, context.trRead(en: 'The file is larger than 10 MB.', ar: 'حجم الملف أكبر من 10 ميغابايت.'), error: true);
      return;
    }
    setState(() => _file = f);
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      int? docId;
      if (_file != null) {
        docId = await uploadPrescription(_file!, studentId: m.studentId, medicationName: m.name);
      }
      await sl<MedicationRepository>().authorize(m.id, prescriptionDocumentId: docId);
      if (!mounted) return;
      showSnack(
        context,
        context.trRead(
          en: 'Sent to the nurse. She checks the prescription before the first dose.',
          ar: 'أُرسل إلى الممرضة. ستراجع الوصفة قبل الجرعة الأولى.',
        ),
      );
      await widget.onDone();
    } catch (e) {
      if (mounted) showSnack(context, apiErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(widget.attachOnly
            ? context.tr(en: "Attach the doctor's prescription", ar: 'إرفاق وصفة الطبيب')
            : context.tr(en: 'Your approval', ar: 'موافقتك')),
        if (!widget.attachOnly)
          NoticeBox(
            icon: LucideIcons.stethoscope,
            text: context.tr(
              en: 'The school nurse added this medication. Check the name, dose and times above. If they are right, approve it and attach the doctor\'s prescription.',
              ar: 'أضافت ممرضة المدرسة هذا الدواء. تحقق من الاسم والجرعة والأوقات أعلاه. إذا كانت صحيحة فوافق عليه وأرفق وصفة الطبيب.',
            ),
          ),
        if (m.hasPrescription && !widget.attachOnly)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InfoLine(
              LucideIcons.fileCheck,
              context.tr(
                en: 'A prescription is already attached${m.prescription?.title != null ? ': ${m.prescription!.title}' : ''}. You can attach a newer one.',
                ar: 'الوصفة مرفقة مسبقاً${m.prescription?.title != null ? ': ${m.prescription!.title}' : ''}. يمكنك إرفاق وصفة أحدث.',
              ),
            ),
          ),
        FilePickField(
          file: _file,
          onPick: _pick,
          onClear: () => setState(() => _file = null),
          label: context.tr(en: "Doctor's prescription", ar: 'وصفة الطبيب'),
        ),
        if (!widget.attachOnly)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _reviewed,
            onChanged: (v) => setState(() => _reviewed = v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(context.tr(
              en: 'I checked the details and allow the nurse to give this medication at school.',
              ar: 'راجعت التفاصيل وأسمح للممرضة بإعطاء هذا الدواء في المدرسة.',
            )),
          ),
        const SizedBox(height: 8),
        SchooKeepButton(
          label: _busy
              ? context.tr(en: 'Sending…', ar: 'جارٍ الإرسال…')
              : widget.attachOnly
                  ? context.tr(en: 'Attach and send to the nurse', ar: 'إرفاق وإرسال إلى الممرضة')
                  : context.tr(en: 'Approve and send to the nurse', ar: 'موافقة وإرسال إلى الممرضة'),
          icon: LucideIcons.checkCircle,
          enabled: _canSubmit,
          onPressed: _canSubmit ? _submit : null,
        ),
        if (!widget.attachOnly) ...[
          const SizedBox(height: 8),
          SchooKeepButton(
            label: context.tr(en: 'Decline', ar: 'رفض'),
            icon: LucideIcons.xCircle,
            variant: SchooKeepButtonVariant.outline,
            onPressed: _busy
                ? null
                : () async {
                    if (await declineMedication(context, m)) await widget.onDone();
                  },
          ),
        ],
      ],
    );
  }
}
