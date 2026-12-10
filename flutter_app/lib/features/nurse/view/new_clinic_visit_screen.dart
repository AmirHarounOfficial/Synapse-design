import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/student.dart';
import '../../../data/repositories/clinic_repository.dart';
import '../../../data/repositories/student_repository.dart';
import '../widgets/nurse_ui.dart';
import '../widgets/student_picker.dart';
import 'clinic_visit_list_screen.dart';

/// Logs a clinic visit for a real student. The server notifies the parents.
class NewClinicVisitScreen extends StatefulWidget {
  const NewClinicVisitScreen({super.key, this.studentId});

  final int? studentId;

  @override
  State<NewClinicVisitScreen> createState() => _NewClinicVisitScreenState();
}

class _NewClinicVisitScreenState extends State<NewClinicVisitScreen> {
  final _reason = TextEditingController();
  final _notes = TextEditingController();
  Student? _student;
  String _severity = 'low';
  String? _outcome;
  bool _emergency = false;
  bool _saving = false;

  static const _quickReasons = [
    ('Headache', 'صداع'),
    ('Stomach ache', 'ألم في البطن'),
    ('Fever', 'حرارة'),
    ('Injury / fall', 'إصابة / سقوط'),
    ('Asthma symptoms', 'أعراض الربو'),
    ('Allergic reaction', 'رد فعل تحسسي'),
    ('Nausea', 'غثيان'),
  ];

  @override
  void initState() {
    super.initState();
    final id = widget.studentId;
    if (id != null) {
      sl<StudentRepository>().show(id).then((s) {
        if (mounted) setState(() => _student = s);
      }).catchError((Object _) {});
    }
  }

  @override
  void dispose() {
    _reason.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = _student;
    if (s == null) return;
    setState(() => _saving = true);
    try {
      final v = await sl<ClinicRepository>().createVisit(
        studentId: s.id,
        reason: _reason.text.trim(),
        notes: _notes.text.trim(),
        severity: _severity,
        isEmergency: _emergency,
        outcome: _outcome,
      );
      if (!mounted) return;
      nurseSnack(context, context.tr(en: 'Visit saved. The parents are notified.', ar: 'تم حفظ الزيارة وإشعار ولي الأمر.'));
      context.pushReplacement('/nurse/clinic/visit/${v.id}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      nurseSnack(context, ClinicRepository.messageFor(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _student;
    final canSave = !_saving && s != null && _reason.text.trim().isNotEmpty;
    return SchooKeepScaffold(
      roleContext: 'nurse',
      showAiButton: false,
      title: context.tr(en: 'New clinic visit', ar: 'زيارة عيادة جديدة'),
      onBack: () => context.safeBack('/nurse/clinic'),
      bottomBar: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SchooKeepButton(label: context.tr(en: 'Save visit', ar: 'حفظ الزيارة'), icon: LucideIcons.check, onPressed: canSave ? _save : null),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StudentPickerField(student: s, onChanged: (v) => setState(() => _student = v)),
            if (s != null && s.allergens.isNotEmpty) ...[
              const SizedBox(height: 8),
              NurseBanner(
                color: SchooKeepColors.error,
                icon: LucideIcons.alertTriangle,
                text: context.tr(
                  en: 'Allergies: ${s.allergens.map((a) => a.allergen).join(', ')}',
                  ar: 'الحساسية: ${s.allergens.map((a) => a.allergenAr ?? a.allergen).join('، ')}',
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _reason,
              onChanged: (_) => setState(() {}),
              decoration: nurseInput(context.tr(en: 'Reason *', ar: 'السبب *')),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (en, ar) in _quickReasons)
                  ActionChip(
                    label: Text(context.tr(en: en, ar: ar), style: const TextStyle(fontSize: 12)),
                    onPressed: () => setState(() => _reason.text = context.trRead(en: en, ar: ar)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(controller: _notes, maxLines: 4, minLines: 2, decoration: nurseInput(context.tr(en: 'Notes (what you saw and did)', ar: 'ملاحظات (ما لاحظتِه وما قمتِ به)'))),
            NurseSectionTitle(context.tr(en: 'Severity', ar: 'الشدة')),
            SegmentedButton<String>(
              segments: [
                for (final v in ['low', 'medium', 'high', 'critical']) ButtonSegment(value: v, label: Text(clinicSeverityLabel(context, v))),
              ],
              selected: {_severity},
              onSelectionChanged: (v) => setState(() => _severity = v.first),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _emergency,
              activeThumbColor: SchooKeepColors.error,
              title: Text(context.tr(en: 'Emergency', ar: 'حالة طارئة')),
              subtitle: Text(context.tr(en: 'The parents receive an urgent notification.', ar: 'يتلقى ولي الأمر إشعاراً عاجلاً.')),
              onChanged: (v) => setState(() => _emergency = v),
            ),
            NurseSectionTitle(context.tr(en: 'Outcome (optional)', ar: 'النتيجة (اختياري)')),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final o in clinicOutcomes)
                  ChoiceChip(
                    label: Text(clinicOutcomeLabel(context, o)),
                    selected: _outcome == o,
                    onSelected: (sel) => setState(() => _outcome = sel ? o : null),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            NurseBanner(
              text: context.tr(en: 'The server notifies the parents about the visit.', ar: 'يُرسل الخادم إشعاراً إلى ولي الأمر بالزيارة.'),
            ),
          ],
        ),
      ),
    );
  }
}
