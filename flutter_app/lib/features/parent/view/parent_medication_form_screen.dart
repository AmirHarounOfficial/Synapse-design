import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/api_error.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/auth_user.dart';
import '../../../data/repositories/medication_repository.dart';
import '../widgets/labels.dart';
import '../widgets/parent_ui.dart';
import '../widgets/pick_file.dart';
import 'parent_medication_detail_screen.dart';

/// `/parent/app/medications/new`: the parent adds a medication for their child
/// with the doctor's prescription. Adding it is the parent's approval; the
/// nurse then checks the prescription before any dose is given.
class ParentMedicationFormScreen extends StatelessWidget {
  const ParentMedicationFormScreen({super.key});

  @override
  Widget build(BuildContext context) => ParentPage(
        title: context.tr(en: 'Add a medication', ar: 'إضافة دواء'),
        onBack: () => context.safeBack('/parent/app/medications'),
        body: ChildScope(builder: (context, child) => _Form(child: child)),
      );
}

class _Form extends StatefulWidget {
  const _Form({required this.child});

  final ChildSummary child;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _dosage = TextEditingController();
  final _instructions = TextEditingController();
  final _doctor = TextEditingController();
  String _route = 'oral';
  final List<TimeOfDay> _times = [];
  DateTime? _endDate;
  PickedFile? _file;
  bool _agree = false;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _dosage, _instructions, _doctor]) {
      c.dispose();
    }
    super.dispose();
  }

  String _hhmm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _addTime() async {
    final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 12, minute: 0));
    if (t == null) return;
    setState(() {
      if (!_times.any((x) => x.hour == t.hour && x.minute == t.minute)) _times.add(t);
      _times.sort((a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute));
    });
  }

  Future<void> _pickEnd() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: now.add(const Duration(days: 400)),
      initialDate: _endDate ?? now.add(const Duration(days: 7)),
    );
    if (d != null) setState(() => _endDate = d);
  }

  Future<void> _pickFile() async {
    final f = await pickDocumentFile(context);
    if (f == null || !mounted) return;
    if (f.bytes.length > maxUploadBytes) {
      showSnack(context, context.trRead(en: 'The file is larger than 10 MB.', ar: 'حجم الملف أكبر من 10 ميغابايت.'), error: true);
      return;
    }
    setState(() => _file = f);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_file == null) {
      showSnack(context, context.trRead(en: "Please attach the doctor's prescription.", ar: 'يرجى إرفاق وصفة الطبيب.'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final name = _name.text.trim();
      final docId = await uploadPrescription(_file!, studentId: widget.child.id, medicationName: name);
      final ymd = _endDate == null
          ? null
          : '${_endDate!.year}-${_endDate!.month.toString().padLeft(2, '0')}-${_endDate!.day.toString().padLeft(2, '0')}';
      final now = DateTime.now();
      final today = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final med = await sl<MedicationRepository>().create(
        studentId: widget.child.id,
        name: name,
        dosage: _dosage.text.trim(),
        route: _route,
        instructions: _instructions.text.trim().isEmpty ? null : _instructions.text.trim(),
        prescribedBy: _doctor.text.trim().isEmpty ? null : _doctor.text.trim(),
        startDate: ymd == null ? null : today,
        endDate: ymd,
        prescriptionDocumentId: docId,
        doses: _times.isEmpty ? null : [for (final t in _times) {'scheduled_time': _hhmm(t)}],
      );
      if (!mounted) return;
      showSnack(
        context,
        context.trRead(
          en: 'Sent to the nurse. She checks the prescription before the first dose.',
          ar: 'أُرسل إلى الممرضة. ستراجع الوصفة قبل الجرعة الأولى.',
        ),
      );
      context.pushReplacement('/parent/app/medications/${med.id}');
    } catch (e) {
      if (mounted) showSnack(context, apiErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    String? required(String? v) =>
        (v == null || v.trim().isEmpty) ? context.trRead(en: 'Required', ar: 'مطلوب') : null;
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          NoticeBox(
            icon: LucideIcons.user,
            text: context.tr(
              en: 'For ${childName(context, widget.child)}. Adding the medication here is your approval. The nurse checks the prescription before any dose is given.',
              ar: 'لـ ${childName(context, widget.child)}. إضافة الدواء هنا تعني موافقتك عليه. تراجع الممرضة الوصفة قبل إعطاء أي جرعة.',
            ),
          ),
          TextFormField(
            controller: _name,
            validator: required,
            textInputAction: TextInputAction.next,
            decoration: fieldDecoration(context.tr(en: 'Medicine name', ar: 'اسم الدواء')),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _dosage,
            validator: required,
            textInputAction: TextInputAction.next,
            decoration: fieldDecoration(
              context.tr(en: 'Dose', ar: 'الجرعة'),
              hint: context.tr(en: 'e.g. 5 ml, 1 tablet, 2 puffs', ar: 'مثلاً: 5 مل، حبة واحدة، بختان'),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _route,
            decoration: fieldDecoration(context.tr(en: 'How it is taken', ar: 'طريقة الإعطاء')),
            items: [
              for (final r in medicationRoutes) DropdownMenuItem(value: r.value, child: Text(context.tr(en: r.en, ar: r.ar))),
            ],
            onChanged: (v) => setState(() => _route = v ?? 'oral'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _instructions,
            maxLines: 3,
            decoration: fieldDecoration(
              context.tr(en: 'Instructions for the nurse', ar: 'تعليمات للممرضة'),
              hint: context.tr(en: 'e.g. after lunch, only if wheezing', ar: 'مثلاً: بعد الغداء، فقط عند ضيق التنفس'),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _doctor,
            decoration: fieldDecoration(context.tr(en: 'Doctor who prescribed it', ar: 'الطبيب الذي وصفه')),
          ),
          SectionTitle(
            context.tr(en: 'Times at school', ar: 'الأوقات في المدرسة'),
            trailing: TextButton.icon(
              onPressed: _addTime,
              icon: const Icon(LucideIcons.plus, size: 16),
              label: Text(context.tr(en: 'Add time', ar: 'إضافة وقت')),
            ),
          ),
          if (_times.isEmpty)
            Text(
              context.tr(en: 'No fixed time: given only when needed.', ar: 'لا يوجد وقت محدد: يُعطى عند الحاجة فقط.'),
              style: const TextStyle(color: SchooKeepColors.textSecondary),
            )
          else
            Wrap(
              spacing: 8,
              children: [
                for (final t in _times)
                  InputChip(label: Text(_hhmm(t)), onDeleted: () => setState(() => _times.remove(t))),
              ],
            ),
          SectionTitle(context.tr(en: 'Until', ar: 'حتى تاريخ')),
          SchooKeepCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(LucideIcons.calendar, color: SchooKeepColors.primary),
              title: Text(_endDate == null
                  ? context.tr(en: 'No end date', ar: 'بدون تاريخ انتهاء')
                  : fmtDate(_endDate)),
              trailing: _endDate == null
                  ? null
                  : IconButton(onPressed: () => setState(() => _endDate = null), icon: const Icon(LucideIcons.x, size: 18)),
              onTap: _pickEnd,
            ),
          ),
          SectionTitle(context.tr(en: "Doctor's prescription", ar: 'وصفة الطبيب')),
          FilePickField(
            file: _file,
            onPick: _pickFile,
            onClear: () => setState(() => _file = null),
            label: context.tr(en: 'Attach the prescription (required)', ar: 'إرفاق الوصفة (مطلوب)'),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _agree,
            onChanged: (v) => setState(() => _agree = v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(context.tr(
              en: 'I allow the school nurse to give this medication as prescribed.',
              ar: 'أسمح لممرضة المدرسة بإعطاء هذا الدواء حسب الوصفة.',
            )),
          ),
          const SizedBox(height: 8),
          SchooKeepButton(
            label: _busy
                ? context.tr(en: 'Sending…', ar: 'جارٍ الإرسال…')
                : context.tr(en: 'Approve and send to the nurse', ar: 'موافقة وإرسال إلى الممرضة'),
            icon: LucideIcons.send,
            enabled: _agree && !_busy,
            onPressed: _agree && !_busy ? _submit : null,
          ),
        ],
      ),
    );
  }
}
