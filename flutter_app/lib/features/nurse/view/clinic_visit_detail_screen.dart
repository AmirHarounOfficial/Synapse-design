import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/clinic_visit.dart';
import '../../../data/models/emergency_consent.dart';
import '../../../data/repositories/clinic_repository.dart';
import '../../../data/repositories/student_repository.dart';
import '../widgets/early_dismissal_sheet.dart';
import '../widgets/nurse_ui.dart';
import 'clinic_visit_list_screen.dart';
import 'emergency_consent_request_screen.dart';

/// One clinic visit: details, outcome, consents asked for it, and the next
/// steps (ask consent, send home, emergency).
class ClinicVisitDetailScreen extends StatefulWidget {
  const ClinicVisitDetailScreen({super.key, required this.id});

  final String id;

  @override
  State<ClinicVisitDetailScreen> createState() => _ClinicVisitDetailScreenState();
}

class _ClinicVisitDetailScreenState extends State<ClinicVisitDetailScreen> {
  final _repo = sl<ClinicRepository>();
  ClinicVisit? _visit;
  List<EmergencyConsent> _consents = const [];
  String? _error;
  bool _busy = false;

  int get _id => int.tryParse(widget.id) ?? 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final v = await _repo.showVisit(_id);
      final consents = (await _repo.listConsents(studentId: v.studentId)).items.where((c) => c.clinicVisitId == v.id).toList();
      if (mounted) {
        setState(() {
          _visit = v;
          _consents = consents;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = ClinicRepository.messageFor(e));
    }
  }

  Future<void> _setOutcome(String outcome) async {
    setState(() => _busy = true);
    try {
      final v = await _repo.updateVisit(_id, {'outcome': outcome});
      if (!mounted) return;
      setState(() => _visit = v);
      nurseSnack(context, context.tr(en: 'Outcome saved.', ar: 'تم حفظ النتيجة.'));
    } catch (e) {
      if (mounted) nurseSnack(context, ClinicRepository.messageFor(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editNotes() async {
    final text = await nursePromptText(
      context,
      title: context.tr(en: 'Add to notes', ar: 'إضافة إلى الملاحظات'),
      label: context.tr(en: 'Note', ar: 'ملاحظة'),
    );
    if (text == null || !mounted) return;
    final old = _visit?.notes ?? '';
    setState(() => _busy = true);
    try {
      final v = await _repo.updateVisit(_id, {'notes': old.isEmpty ? text : '$old\n${nurseTime(DateTime.now())} $text'});
      if (mounted) setState(() => _visit = v);
    } catch (e) {
      if (mounted) nurseSnack(context, ClinicRepository.messageFor(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendHome(ClinicVisit v) async {
    setState(() => _busy = true);
    try {
      final student = await sl<StudentRepository>().show(v.studentId);
      if (!mounted) return;
      setState(() => _busy = false);
      final created = await showEarlyDismissalSheet(context, student, reason: nurseName(context, v.reason, v.reasonAr));
      if (created && mounted) {
        nurseSnack(context, context.tr(en: 'Early dismissal sent. The parents are notified.', ar: 'تم إرسال الانصراف المبكر وإشعار ولي الأمر.'));
        if (v.outcome != 'sent_home') await _setOutcome('sent_home');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      nurseSnack(context, StudentRepository.messageFor(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = _visit;
    return SchooKeepScaffold(
      roleContext: 'nurse',
      title: context.tr(en: 'Clinic visit', ar: 'زيارة العيادة'),
      onBack: () => context.safeBack('/nurse/clinic'),
      body: _error != null
          ? NurseError(message: _error!, onRetry: _load)
          : v == null
              ? const NurseLoading()
              : Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SchooKeepCard(
                        onTap: () => context.push('/nurse/students/${v.studentId}'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(nurseName(context, v.studentName, v.studentNameAr),
                                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                                ),
                                if (v.isEmergency) NurseChip(context.tr(en: 'Emergency', ar: 'طارئة'), color: SchooKeepColors.error),
                                const SizedBox(width: 6),
                                NurseChip(clinicSeverityLabel(context, v.severity), color: clinicSeverityColor(v.severity)),
                              ],
                            ),
                            const Divider(height: 20),
                            NurseKeyValue(context.tr(en: 'Reason', ar: 'السبب'), nurseName(context, v.reason, v.reasonAr)),
                            NurseKeyValue(context.tr(en: 'Time', ar: 'الوقت'), nurseDateTime(v.visitedAt?.toLocal())),
                            NurseKeyValue(context.tr(en: 'Outcome', ar: 'النتيجة'), clinicOutcomeLabel(context, v.outcome)),
                            NurseKeyValue(context.tr(en: 'Notes', ar: 'الملاحظات'), v.notes),
                          ],
                        ),
                      ),
                      if ((v.photoUrl ?? '').isNotEmpty) ...[
                        const SizedBox(height: 8),
                        ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(v.photoUrl!, height: 180, fit: BoxFit.cover)),
                      ],
                      NurseSectionTitle(context.tr(en: 'Outcome', ar: 'النتيجة')),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final o in clinicOutcomes)
                            ChoiceChip(
                              label: Text(clinicOutcomeLabel(context, o)),
                              selected: v.outcome == o,
                              onSelected: _busy || v.outcome == o ? null : (_) => _setOutcome(o),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        icon: const Icon(LucideIcons.edit3, size: 16),
                        label: Text(context.tr(en: 'Add a note', ar: 'إضافة ملاحظة')),
                        onPressed: _busy ? null : _editNotes,
                      ),
                      NurseSectionTitle(context.tr(en: 'Next steps', ar: 'الخطوات التالية')),
                      SchooKeepButton(
                        label: context.tr(en: 'Ask parents for emergency consent', ar: 'طلب موافقة طارئة من ولي الأمر'),
                        icon: LucideIcons.shieldAlert,
                        variant: SchooKeepButtonVariant.outline,
                        onPressed: _busy
                            ? null
                            : () async {
                                await context.push('/nurse/clinic/emergency-consent?student_id=${v.studentId}&visit_id=${v.id}');
                                if (mounted) _load();
                              },
                      ),
                      const SizedBox(height: 8),
                      SchooKeepButton(
                        label: context.tr(en: 'Send home early', ar: 'انصراف مبكر'),
                        icon: LucideIcons.doorOpen,
                        variant: SchooKeepButtonVariant.outline,
                        onPressed: _busy ? null : () => _sendHome(v),
                      ),
                      const SizedBox(height: 8),
                      SchooKeepButton(
                        label: context.tr(en: 'Emergency escalation', ar: 'تصعيد طارئ'),
                        icon: LucideIcons.siren,
                        variant: SchooKeepButtonVariant.danger,
                        onPressed: () => context.push('/nurse/clinic/emergency-escalation?visit_id=${v.id}'),
                      ),
                      const SizedBox(height: 8),
                      NurseBanner(
                        text: context.tr(
                          en: 'The server notifies the parents of consent requests, early dismissals and emergencies.',
                          ar: 'يُرسل الخادم إشعاراً إلى ولي الأمر بطلبات الموافقة والانصراف المبكر والحالات الطارئة.',
                        ),
                      ),
                      if (_consents.isNotEmpty) ...[
                        NurseSectionTitle(context.tr(en: 'Consent requests', ar: 'طلبات الموافقة'), count: _consents.length),
                        for (final c in _consents) ConsentTile(consent: c),
                      ],
                    ],
                  ),
                ),
    );
  }
}
