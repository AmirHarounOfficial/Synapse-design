import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/jo_tokens.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/clinic_visit.dart';
import '../../../data/repositories/clinic_repository.dart';
import '../widgets/emergency_call_button.dart';
import '../widgets/nurse_ui.dart';

/// Clinical escalation: the nurse decides (ambulance on 911, first aid, call
/// the parent). When opened from a visit, the decision is recorded on it.
class EmergencyEscalationScreen extends StatefulWidget {
  const EmergencyEscalationScreen({super.key, this.visitId});

  final int? visitId;

  @override
  State<EmergencyEscalationScreen> createState() => _EmergencyEscalationScreenState();
}

class _EmergencyEscalationScreenState extends State<EmergencyEscalationScreen> {
  ClinicVisit? _visit;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final id = widget.visitId;
    if (id != null) {
      sl<ClinicRepository>().showVisit(id).then((v) {
        if (mounted) setState(() => _visit = v);
      }).catchError((Object _) {});
    }
  }

  Future<void> _record(String outcome) async {
    final v = _visit;
    if (v == null) return;
    setState(() => _busy = true);
    try {
      final updated = await sl<ClinicRepository>().updateVisit(v.id, {
        'outcome': outcome,
        'is_emergency': true,
        if (outcome == 'ambulance_called') 'severity': 'critical',
      });
      if (!mounted) return;
      setState(() => _visit = updated);
      nurseSnack(context, context.tr(en: 'Recorded on the visit.', ar: 'تم التسجيل على الزيارة.'));
    } catch (e) {
      if (mounted) nurseSnack(context, ClinicRepository.messageFor(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = _visit;
    Widget step(int n, String title, String body, {Widget? action}) => SchooKeepCard(
          margin: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(radius: 14, backgroundColor: SchooKeepColors.error, child: Text('$n', style: const TextStyle(color: Colors.white, fontSize: 13))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(body, style: const TextStyle(fontSize: 13, color: SchooKeepColors.textSecondary)),
                    if (action != null) ...[const SizedBox(height: 8), action],
                  ],
                ),
              ),
            ],
          ),
        );

    return SchooKeepScaffold(
      roleContext: 'nurse',
      showAiButton: false,
      title: context.tr(en: 'Emergency escalation', ar: 'التصعيد الطارئ'),
      onBack: () => context.safeBack('/nurse/clinic'),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (v != null)
              NurseBanner(
                color: SchooKeepColors.error,
                icon: LucideIcons.user,
                text: '${nurseName(context, v.studentName, v.studentNameAr)} · ${nurseName(context, v.reason, v.reasonAr)}',
              ),
            if (v != null) const SizedBox(height: 8),
            step(
              1,
              context.tr(en: 'Life in danger? Call ${JoTokens.emergencyNumber}', ar: 'هل الحياة في خطر؟ اتصلي بالرقم ${JoTokens.emergencyNumber}'),
              context.tr(
                en: 'Breathing problems, unconscious, severe allergic reaction, heavy bleeding, seizure: call ${JoTokens.emergencyNumber} (ambulance, civil defence and police).',
                ar: 'صعوبة التنفس، فقدان الوعي، حساسية شديدة، نزيف حاد، تشنجات: اتصلي بالرقم ${JoTokens.emergencyNumber} (الإسعاف والدفاع المدني والشرطة).',
              ),
              action: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const EmergencyCallButton(),
                  if (v != null) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _busy || v.outcome == 'ambulance_called' ? null : () => _record('ambulance_called'),
                      child: Text(v.outcome == 'ambulance_called'
                          ? context.tr(en: 'Ambulance recorded ✓', ar: 'تم تسجيل طلب الإسعاف ✓')
                          : context.tr(en: 'Record: ambulance called', ar: 'تسجيل: تم طلب الإسعاف')),
                    ),
                  ],
                ],
              ),
            ),
            step(
              2,
              context.tr(en: 'Give first aid', ar: 'قدّمي الإسعافات الأولية'),
              context.tr(
                en: 'Follow the student\'s health record: allergies, emergency medication (for example an adrenaline pen) and instructions.',
                ar: 'اتبعي السجل الصحي للطالب: الحساسية، أدوية الطوارئ (مثل قلم الأدرينالين) والتعليمات.',
              ),
              action: v == null
                  ? null
                  : OutlinedButton.icon(
                      icon: const Icon(LucideIcons.fileText, size: 16),
                      label: Text(context.tr(en: 'Open health record', ar: 'فتح السجل الصحي')),
                      onPressed: () => context.push('/nurse/students/${v.studentId}'),
                    ),
            ),
            step(
              3,
              context.tr(en: 'Inform the parents', ar: 'أبلغي ولي الأمر'),
              context.tr(
                en: 'The server notifies the parents of emergency visits. Ask for consent when you need their permission, or send the student home.',
                ar: 'يُرسل الخادم إشعاراً إلى ولي الأمر بالزيارات الطارئة. اطلبي موافقته عند الحاجة، أو اصرفي الطالب إلى المنزل.',
              ),
              action: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(LucideIcons.shieldAlert, size: 16),
                    label: Text(context.tr(en: 'Ask for consent', ar: 'طلب الموافقة')),
                    onPressed: () => context.push(v == null
                        ? '/nurse/clinic/emergency-consent'
                        : '/nurse/clinic/emergency-consent?student_id=${v.studentId}&visit_id=${v.id}'),
                  ),
                  if (v != null)
                    OutlinedButton(
                      onPressed: _busy || v.outcome == 'referred_to_hospital' ? null : () => _record('referred_to_hospital'),
                      child: Text(context.tr(en: 'Record: referred to hospital', ar: 'تسجيل: أُحيل إلى المستشفى')),
                    ),
                ],
              ),
            ),
            if (v == null)
              SchooKeepButton(
                label: context.tr(en: 'Log an emergency visit', ar: 'تسجيل زيارة طارئة'),
                icon: LucideIcons.plus,
                variant: SchooKeepButtonVariant.danger,
                onPressed: () => context.push('/nurse/clinic/new-visit'),
              ),
          ],
        ),
      ),
    );
  }
}
