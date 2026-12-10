import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/medication.dart';
import '../../../data/models/student.dart';
import '../../../data/repositories/medication_repository.dart';
import '../../../data/repositories/student_repository.dart';
import '../widgets/nurse_ui.dart';
import '../widgets/student_picker.dart';

/// The editable fields of a medication, shared by the add and edit screens.
class _MedicationDraft {
  _MedicationDraft();

  factory _MedicationDraft.from(Medication m) {
    final d = _MedicationDraft();
    d.name.text = m.name;
    d.nameAr.text = m.nameAr ?? '';
    d.dosage.text = m.dosage ?? '';
    d.route = (m.route == null || m.route!.isEmpty) ? 'oral' : m.route!;
    d.instructions.text = m.instructions ?? '';
    d.prescribedBy.text = m.prescribedBy ?? '';
    d.supply.text = m.supplyCount?.toString() ?? '';
    d.threshold.text = m.lowSupplyThreshold?.toString() ?? '';
    d.startDate = DateTime.tryParse(m.startDate ?? '');
    d.endDate = DateTime.tryParse(m.endDate ?? '');
    d.times = [
      for (final dose in m.doses)
        if (dose.scheduledTime != null) (time: _parseTime(dose.scheduledTime!), label: dose.label ?? ''),
    ];
    return d;
  }

  static const _routes = ['oral', 'inhaled', 'topical', 'intramuscular', 'eye_drops', 'other'];

  final name = TextEditingController();
  final nameAr = TextEditingController();
  final dosage = TextEditingController();
  String route = 'oral';
  final instructions = TextEditingController();
  final prescribedBy = TextEditingController();
  final supply = TextEditingController();
  final threshold = TextEditingController();
  DateTime? startDate;
  DateTime? endDate;
  List<({TimeOfDay time, String label})> times = [];

  static TimeOfDay _parseTime(String hhmm) {
    final p = hhmm.split(':');
    return TimeOfDay(hour: int.tryParse(p.first) ?? 8, minute: p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0);
  }

  static String fmt(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  bool get isValid => name.text.trim().isNotEmpty && dosage.text.trim().isNotEmpty;

  String? _t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  List<Map<String, dynamic>> get doses => [
        for (final t in times) {'scheduled_time': fmt(t.time), if (t.label.isNotEmpty) 'label': t.label},
      ];

  Map<String, dynamic> toJson() => {
        'name': name.text.trim(),
        'name_ar': _t(nameAr),
        'dosage': dosage.text.trim(),
        'route': route,
        'instructions': _t(instructions),
        'prescribed_by': _t(prescribedBy),
        'supply_count': int.tryParse(supply.text.trim()),
        'low_supply_threshold': int.tryParse(threshold.text.trim()),
        'start_date': startDate == null ? null : nurseIsoDate(startDate!),
        'end_date': endDate == null ? null : nurseIsoDate(endDate!),
        'doses': doses,
      };

  void dispose() {
    for (final c in [name, nameAr, dosage, instructions, prescribedBy, supply, threshold]) {
      c.dispose();
    }
  }
}

String _routeLabel(BuildContext context, String r) => switch (r) {
      'oral' => context.tr(en: 'By mouth', ar: 'عن طريق الفم'),
      'inhaled' => context.tr(en: 'Inhaled', ar: 'استنشاق'),
      'topical' => context.tr(en: 'On the skin', ar: 'موضعي'),
      'intramuscular' => context.tr(en: 'Injection (muscle)', ar: 'حقن عضلي'),
      'eye_drops' => context.tr(en: 'Eye drops', ar: 'قطرة للعين'),
      _ => context.tr(en: 'Other', ar: 'أخرى'),
    };

/// Form fields of a medication (step 2 of adding, and the edit screen).
class _MedicationFields extends StatefulWidget {
  const _MedicationFields({required this.draft, required this.onChanged});

  final _MedicationDraft draft;
  final VoidCallback onChanged;

  @override
  State<_MedicationFields> createState() => _MedicationFieldsState();
}

class _MedicationFieldsState extends State<_MedicationFields> {
  _MedicationDraft get d => widget.draft;

  void _changed() {
    setState(() {});
    widget.onChanged();
  }

  Future<void> _pickDate(bool start) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: (start ? d.startDate : d.endDate) ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    if (picked == null) return;
    start ? d.startDate = picked : d.endDate = picked;
    _changed();
  }

  Future<void> _addTime() async {
    final picked = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 10, minute: 0));
    if (picked == null) return;
    d.times = [...d.times, (time: picked, label: '')]..sort((a, b) => (a.time.hour * 60 + a.time.minute) - (b.time.hour * 60 + b.time.minute));
    _changed();
  }

  @override
  Widget build(BuildContext context) {
    Widget gap() => const SizedBox(height: 12);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(controller: d.name, onChanged: (_) => _changed(), decoration: nurseInput(context.tr(en: 'Medication name *', ar: 'اسم الدواء *'))),
        gap(),
        TextField(controller: d.nameAr, decoration: nurseInput(context.tr(en: 'Name in Arabic (optional)', ar: 'الاسم بالعربية (اختياري)'))),
        gap(),
        TextField(
          controller: d.dosage,
          onChanged: (_) => _changed(),
          decoration: nurseInput(context.tr(en: 'Dose *', ar: 'الجرعة *'), hint: context.tr(en: 'e.g. 5 mg, 2 puffs', ar: 'مثال: 5 ملغ، بختان')),
        ),
        gap(),
        DropdownButtonFormField<String>(
          initialValue: d.route,
          decoration: nurseInput(context.tr(en: 'Route', ar: 'طريقة الإعطاء')),
          items: [for (final r in {..._MedicationDraft._routes, d.route}) DropdownMenuItem(value: r, child: Text(_routeLabel(context, r)))],
          onChanged: (v) {
            d.route = v ?? 'oral';
            _changed();
          },
        ),
        gap(),
        TextField(controller: d.instructions, maxLines: 3, minLines: 2, decoration: nurseInput(context.tr(en: 'Instructions', ar: 'التعليمات'))),
        gap(),
        TextField(controller: d.prescribedBy, decoration: nurseInput(context.tr(en: 'Prescribing doctor', ar: 'الطبيب الواصف'))),
        gap(),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: d.supply,
                keyboardType: TextInputType.number,
                decoration: nurseInput(context.tr(en: 'Supply at school', ar: 'الكمية في المدرسة')),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: d.threshold,
                keyboardType: TextInputType.number,
                decoration: nurseInput(context.tr(en: 'Alert when at', ar: 'تنبيه عند')),
              ),
            ),
          ],
        ),
        gap(),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(LucideIcons.calendar, size: 16),
                label: Text(d.startDate == null ? context.tr(en: 'Start date', ar: 'تاريخ البدء') : nurseDate(d.startDate)),
                onPressed: () => _pickDate(true),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(LucideIcons.calendar, size: 16),
                label: Text(d.endDate == null ? context.tr(en: 'End date', ar: 'تاريخ الانتهاء') : nurseDate(d.endDate)),
                onPressed: () => _pickDate(false),
              ),
            ),
          ],
        ),
        NurseSectionTitle(
          context.tr(en: 'Dose times at school', ar: 'أوقات الجرعات في المدرسة'),
          trailing: TextButton.icon(
            icon: const Icon(LucideIcons.plus, size: 16),
            label: Text(context.tr(en: 'Add time', ar: 'إضافة وقت')),
            onPressed: _addTime,
          ),
        ),
        if (d.times.isEmpty)
          Text(
            context.tr(en: 'No fixed times: the medication is given when needed.', ar: 'لا أوقات ثابتة: يُعطى الدواء عند الحاجة.'),
            style: const TextStyle(fontSize: 13, color: SchooKeepColors.textSecondary),
          ),
        for (var i = 0; i < d.times.length; i++)
          Row(
            children: [
              const Icon(LucideIcons.clock, size: 18, color: SchooKeepColors.primary),
              const SizedBox(width: 8),
              Text(_MedicationDraft.fmt(d.times[i].time), style: const TextStyle(fontWeight: FontWeight.w600)),
              const Spacer(),
              IconButton(
                icon: const Icon(LucideIcons.trash2, size: 18, color: SchooKeepColors.error),
                onPressed: () {
                  d.times = [...d.times]..removeAt(i);
                  _changed();
                },
              ),
            ],
          ),
      ],
    );
  }
}

/// Adding a medication in three steps: student, treatment, review.
class AddMedicationScreen extends StatefulWidget {
  const AddMedicationScreen({super.key, this.studentId});

  final int? studentId;

  @override
  State<AddMedicationScreen> createState() => _AddMedicationScreenState();
}

class _AddMedicationScreenState extends State<AddMedicationScreen> {
  final _draft = _MedicationDraft();
  int _step = 0;
  Student? _student;
  bool _saving = false;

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
    _draft.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final student = _student;
    if (student == null) return;
    setState(() => _saving = true);
    try {
      final j = _draft.toJson();
      final m = await sl<MedicationRepository>().create(
        studentId: student.id,
        name: j['name'] as String,
        dosage: j['dosage'] as String,
        nameAr: j['name_ar'] as String?,
        route: j['route'] as String?,
        instructions: j['instructions'] as String?,
        prescribedBy: j['prescribed_by'] as String?,
        supplyCount: j['supply_count'] as int?,
        lowSupplyThreshold: j['low_supply_threshold'] as int?,
        startDate: j['start_date'] as String?,
        endDate: j['end_date'] as String?,
        doses: _draft.doses,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(LucideIcons.checkCircle, color: SchooKeepColors.accent, size: 40),
          title: Text(ctx.tr(en: 'Medication saved', ar: 'تم حفظ الدواء')),
          content: Text(ctx.tr(
            en: 'The parent was notified. They must approve the medication and attach the doctor\'s prescription in the app. '
                'Then you check the prescription and approve it. No dose can be given before that.',
            ar: 'تم إشعار ولي الأمر. عليه الموافقة على الدواء وإرفاق وصفة الطبيب من التطبيق، '
                'ثم تراجعين الوصفة وتوافقين عليها. لا يمكن إعطاء أي جرعة قبل ذلك.',
          )),
          actions: [FilledButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(ctx.tr(en: 'OK', ar: 'حسناً')))],
        ),
      );
      if (mounted) context.pushReplacement('/nurse/medications/${m.id}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      nurseSnack(context, MedicationRepository.messageFor(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final titles = [
      context.tr(en: 'Student', ar: 'الطالب'),
      context.tr(en: 'Treatment', ar: 'العلاج'),
      context.tr(en: 'Review', ar: 'المراجعة'),
    ];
    final canNext = switch (_step) { 0 => _student != null, 1 => _draft.isValid, _ => !_saving };
    return SchooKeepScaffold(
      roleContext: 'nurse',
      showAiButton: false,
      title: context.tr(en: 'Add medication', ar: 'إضافة دواء'),
      onBack: () => _step == 0 ? context.safeBack('/nurse/medications') : setState(() => _step--),
      bottomBar: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SchooKeepButton(
          label: _step < 2 ? context.tr(en: 'Next', ar: 'التالي') : context.tr(en: 'Save', ar: 'حفظ'),
          icon: _step < 2 ? null : LucideIcons.check,
          onPressed: !canNext ? null : () => _step < 2 ? setState(() => _step++) : _save(),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                for (var i = 0; i < 3; i++)
                  Expanded(
                    child: Column(
                      children: [
                        Container(height: 4, margin: const EdgeInsets.symmetric(horizontal: 2), color: i <= _step ? SchooKeepColors.primary : SchooKeepColors.border),
                        const SizedBox(height: 4),
                        Text('${i + 1}. ${titles[i]}',
                            style: TextStyle(fontSize: 12, color: i == _step ? SchooKeepColors.primary : SchooKeepColors.textSecondary)),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (_step == 0) ...[
              StudentPickerField(student: _student, onChanged: (s) => setState(() => _student = s)),
              if (_student != null && _student!.allergens.isNotEmpty) ...[
                const SizedBox(height: 12),
                NurseBanner(
                  color: SchooKeepColors.error,
                  icon: LucideIcons.alertTriangle,
                  text: context.tr(
                    en: 'Allergies: ${_student!.allergens.map((a) => a.allergen).join(', ')}',
                    ar: 'الحساسية: ${_student!.allergens.map((a) => a.allergenAr ?? a.allergen).join('، ')}',
                  ),
                ),
              ],
            ],
            if (_step == 1) _MedicationFields(draft: _draft, onChanged: () => setState(() {})),
            if (_step == 2) _review(context),
          ],
        ),
      ),
    );
  }

  Widget _review(BuildContext context) {
    final s = _student!;
    final j = _draft.toJson();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SchooKeepCard(
          child: Column(
            children: [
              NurseKeyValue(context.tr(en: 'Student', ar: 'الطالب'), nurseName(context, s.name, s.nameAr)),
              NurseKeyValue(context.tr(en: 'Medication', ar: 'الدواء'), j['name'] as String),
              NurseKeyValue(context.tr(en: 'Dose', ar: 'الجرعة'), j['dosage'] as String),
              NurseKeyValue(context.tr(en: 'Route', ar: 'طريقة الإعطاء'), _routeLabel(context, _draft.route)),
              NurseKeyValue(context.tr(en: 'Dose times', ar: 'أوقات الجرعات'), _draft.times.map((t) => _MedicationDraft.fmt(t.time)).join(', ')),
              NurseKeyValue(context.tr(en: 'Instructions', ar: 'التعليمات'), j['instructions'] as String?),
              NurseKeyValue(context.tr(en: 'Prescribed by', ar: 'الطبيب الواصف'), j['prescribed_by'] as String?),
              NurseKeyValue(context.tr(en: 'Supply', ar: 'الكمية'), (j['supply_count'] as int?)?.toString()),
            ],
          ),
        ),
        const SizedBox(height: 12),
        NurseBanner(
          text: context.tr(
            en: 'After saving, the parent must approve the medication and attach the doctor\'s prescription. You then check and approve it.',
            ar: 'بعد الحفظ، على ولي الأمر الموافقة على الدواء وإرفاق وصفة الطبيب، ثم تراجعينه وتوافقين عليه.',
          ),
        ),
      ],
    );
  }
}

/// Editing a medication. A change to the treatment goes back to the parent.
class EditMedicationScreen extends StatefulWidget {
  const EditMedicationScreen({super.key, required this.id});

  final String id;

  @override
  State<EditMedicationScreen> createState() => _EditMedicationScreenState();
}

class _EditMedicationScreenState extends State<EditMedicationScreen> {
  _MedicationDraft? _draft;
  String? _error;
  bool _saving = false;

  int get _id => int.tryParse(widget.id) ?? 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _draft?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final m = await sl<MedicationRepository>().show(_id);
      if (mounted) setState(() => _draft = _MedicationDraft.from(m));
    } catch (e) {
      if (mounted) setState(() => _error = MedicationRepository.messageFor(e));
    }
  }

  Future<void> _save() async {
    final d = _draft!;
    setState(() => _saving = true);
    try {
      final m = await sl<MedicationRepository>().update(_id, d.toJson());
      if (!mounted) return;
      nurseSnack(
        context,
        m.awaitsParent
            ? context.tr(en: 'Saved. The parent must approve the medication again.', ar: 'تم الحفظ. على ولي الأمر الموافقة على الدواء من جديد.')
            : context.tr(en: 'Saved.', ar: 'تم الحفظ.'),
      );
      context.safeBack('/nurse/medications/$_id');
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      nurseSnack(context, MedicationRepository.messageFor(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _draft;
    return SchooKeepScaffold(
      roleContext: 'nurse',
      showAiButton: false,
      title: context.tr(en: 'Edit medication', ar: 'تعديل الدواء'),
      onBack: () => context.safeBack('/nurse/medications/$_id'),
      bottomBar: d == null
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SchooKeepButton(
                label: context.tr(en: 'Save', ar: 'حفظ'),
                onPressed: (_saving || !d.isValid) ? null : _save,
              ),
            ),
      body: _error != null
          ? NurseError(message: _error!, onRetry: _load)
          : d == null
              ? const NurseLoading()
              : Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      NurseBanner(
                        color: SchooKeepColors.warning,
                        text: context.tr(
                          en: 'Changing the name, dose, route or instructions sends the medication back to the parent for approval. Doses stop until then.',
                          ar: 'تعديل الاسم أو الجرعة أو طريقة الإعطاء أو التعليمات يعيد الدواء إلى ولي الأمر للموافقة، وتتوقف الجرعات حتى ذلك الحين.',
                        ),
                      ),
                      const SizedBox(height: 12),
                      _MedicationFields(draft: d, onChanged: () => setState(() {})),
                    ],
                  ),
                ),
    );
  }
}
