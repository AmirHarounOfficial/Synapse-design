import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/jo_tokens.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/emergency_consent.dart';
import '../../../data/models/student.dart';
import '../../../data/repositories/clinic_repository.dart';
import '../../../data/repositories/student_repository.dart';
import '../widgets/emergency_call_button.dart';
import '../widgets/nurse_ui.dart';
import '../widgets/student_picker.dart';

/// A consent request and its answer.
class ConsentTile extends StatelessWidget {
  const ConsentTile({super.key, required this.consent});

  final EmergencyConsent consent;

  @override
  Widget build(BuildContext context) {
    final c = consent;
    final (label, color, icon) = switch (c.status) {
      'approved' => (context.tr(en: 'Parent agreed', ar: 'وافق ولي الأمر'), SchooKeepColors.accent, LucideIcons.checkCircle),
      'declined' => (context.tr(en: 'Parent refused', ar: 'رفض ولي الأمر'), SchooKeepColors.error, LucideIcons.xCircle),
      _ => (context.tr(en: 'Waiting for the parent', ar: 'بانتظار ولي الأمر'), SchooKeepColors.warning, LucideIcons.clock),
    };
    return NurseTile(
      accent: color,
      leading: Icon(icon, color: color),
      title: '${c.studentName ?? '#${c.studentId}'} · $label',
      subtitle: [
        c.details ?? '',
        context.tr(en: 'Asked ${nurseDateTime(c.createdAt?.toLocal())}', ar: 'طُلبت ${nurseDateTime(c.createdAt?.toLocal())}'),
        if (c.respondedAt != null)
          context.tr(en: 'Answered ${nurseDateTime(c.respondedAt!.toLocal())}', ar: 'أُجيبت ${nurseDateTime(c.respondedAt!.toLocal())}'),
      ].where((s) => s.isNotEmpty).join('\n'),
      onTap: c.clinicVisitId == null ? null : () => context.push('/nurse/clinic/visit/${c.clinicVisitId}'),
    );
  }
}

/// Ask the parents for consent to emergency care, and follow the answers.
class EmergencyConsentRequestScreen extends StatefulWidget {
  const EmergencyConsentRequestScreen({super.key, this.studentId, this.visitId});

  final int? studentId;
  final int? visitId;

  @override
  State<EmergencyConsentRequestScreen> createState() => _EmergencyConsentRequestScreenState();
}

class _EmergencyConsentRequestScreenState extends State<EmergencyConsentRequestScreen> {
  final _repo = sl<ClinicRepository>();
  final _details = TextEditingController();
  Student? _student;
  List<EmergencyConsent>? _consents;
  String? _error;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    final id = widget.studentId;
    if (id != null) {
      sl<StudentRepository>().show(id).then((s) {
        if (mounted) setState(() => _student = s);
      }).catchError((Object _) {});
    }
    _load();
  }

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final page = await _repo.listConsents(studentId: widget.studentId);
      if (mounted) setState(() => _consents = page.items);
    } catch (e) {
      if (mounted) setState(() => _error = ClinicRepository.messageFor(e));
    }
  }

  Future<void> _send() async {
    final s = _student;
    if (s == null) return;
    setState(() => _sending = true);
    try {
      await _repo.requestConsent(studentId: s.id, clinicVisitId: widget.visitId, details: _details.text.trim());
      if (!mounted) return;
      _details.clear();
      nurseSnack(context, context.tr(en: 'Request sent. The parents are notified.', ar: 'تم إرسال الطلب وإشعار ولي الأمر.'));
      await _load();
    } catch (e) {
      if (mounted) nurseSnack(context, ClinicRepository.messageFor(e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final consents = _consents;
    final canSend = !_sending && _student != null && _details.text.trim().isNotEmpty;
    return SchooKeepScaffold(
      roleContext: 'nurse',
      title: context.tr(en: 'Emergency consent', ar: 'الموافقة الطارئة'),
      onBack: () => context.safeBack('/nurse/clinic'),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NurseBanner(
              color: SchooKeepColors.error,
              icon: LucideIcons.alertTriangle,
              text: context.tr(
                en: 'In a life-threatening emergency do not wait for consent: call ${JoTokens.emergencyNumber} first.',
                ar: 'في حالة طارئة تهدد الحياة لا تنتظري الموافقة: اتصلي بالرقم ${JoTokens.emergencyNumber} أولاً.',
              ),
            ),
            const SizedBox(height: 8),
            const EmergencyCallButton(variant: EmergencyCallVariant.outline),
            NurseSectionTitle(context.tr(en: 'New request', ar: 'طلب جديد')),
            StudentPickerField(
              student: _student,
              enabled: widget.studentId == null,
              onChanged: (s) => setState(() => _student = s),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _details,
              maxLines: 4,
              minLines: 3,
              onChanged: (_) => setState(() {}),
              decoration: nurseInput(
                context.tr(en: 'What happened and what you ask permission for *', ar: 'ماذا حدث وما الذي تطلبين الموافقة عليه *'),
              ),
            ),
            const SizedBox(height: 8),
            SchooKeepButton(
              label: context.tr(en: 'Send to parents', ar: 'إرسال إلى ولي الأمر'),
              icon: LucideIcons.send,
              onPressed: canSend ? _send : null,
            ),
            const SizedBox(height: 6),
            Text(
              context.tr(en: 'The server notifies the parents; their answer appears below.', ar: 'يُرسل الخادم إشعاراً إلى ولي الأمر؛ ويظهر رده أدناه.'),
              style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
            ),
            NurseSectionTitle(
              context.tr(en: 'Requests', ar: 'الطلبات'),
              trailing: IconButton(icon: const Icon(LucideIcons.refreshCw, size: 18), onPressed: _load),
            ),
            if (_error != null)
              NurseError(message: _error!, onRetry: _load)
            else if (consents == null)
              const NurseLoading()
            else if (consents.isEmpty)
              NurseEmpty(message: context.tr(en: 'No consent requests.', ar: 'لا توجد طلبات موافقة.'))
            else
              for (final c in consents) ConsentTile(consent: c),
          ],
        ),
      ),
    );
  }
}
