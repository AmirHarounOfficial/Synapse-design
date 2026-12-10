import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../../../../data/models/student.dart';
import '../../../../data/repositories/student_repository.dart';
import '../widgets/school_widgets.dart';
import 'students_screen.dart';

const List<String> _bloodTypes = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

/// `/nurse/school/students/new` and `/nurse/school/students/:id/edit`.
/// Pops `true` when something was saved or deleted.
class SchoolStudentFormScreen extends StatefulWidget {
  const SchoolStudentFormScreen({super.key, this.studentId});

  final int? studentId;

  @override
  State<SchoolStudentFormScreen> createState() => _SchoolStudentFormScreenState();
}

class _SchoolStudentFormScreenState extends State<SchoolStudentFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _nameAr = TextEditingController();
  final _section = TextEditingController();
  final _nationalId = TextEditingController();
  final _summary = TextEditingController();
  String? _grade;
  String? _gender;
  String? _bloodType;
  DateTime? _dob;

  bool _loading = false;
  String? _loadError;
  bool _saving = false;

  bool get _editing => widget.studentId != null;

  @override
  void initState() {
    super.initState();
    if (_editing) _load();
  }

  @override
  void dispose() {
    for (final c in [_name, _nameAr, _section, _nationalId, _summary]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final s = await sl<StudentRepository>().show(widget.studentId!);
      if (!mounted) return;
      _fill(s);
      setState(() => _loading = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = StudentRepository.messageFor(e);
        });
      }
    }
  }

  void _fill(Student s) {
    _name.text = s.name;
    _nameAr.text = s.nameAr ?? '';
    _section.text = s.section ?? '';
    _nationalId.text = s.nationalId ?? '';
    _summary.text = s.medicalSummary ?? '';
    _grade = s.grade;
    _gender = s.gender;
    _bloodType = _bloodTypes.contains(s.bloodType) ? s.bloodType : null;
    _dob = DateTime.tryParse(s.dateOfBirth ?? '');
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 8),
      firstDate: DateTime(now.year - 25),
      lastDate: now,
    );
    if (picked != null) setState(() => _dob = picked);
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final fields = <String, dynamic>{
      'name': _name.text.trim(),
      'name_ar': _nameAr.text.trim().isEmpty ? null : _nameAr.text.trim(),
      'grade': _grade,
      'section': _section.text.trim().isEmpty ? null : _section.text.trim().toUpperCase(),
      'national_id': _nationalId.text.trim().isEmpty ? null : _nationalId.text.trim(),
      'date_of_birth': _dob == null
          ? null
          : '${_dob!.year.toString().padLeft(4, '0')}-${_dob!.month.toString().padLeft(2, '0')}-${_dob!.day.toString().padLeft(2, '0')}',
      'gender': _gender,
      'blood_type': _bloodType,
      'medical_summary': _summary.text.trim().isEmpty ? null : _summary.text.trim(),
    };
    try {
      final repo = sl<StudentRepository>();
      if (_editing) {
        await repo.update(widget.studentId!, fields);
      } else {
        fields.removeWhere((k, v) => v == null);
        await repo.create(fields);
      }
      if (!mounted) return;
      showSnack(context, context.trRead(en: 'Student saved', ar: 'تم حفظ الطالب'));
      context.pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, StudentRepository.messageFor(e), error: true);
      }
    }
  }

  Future<void> _delete() async {
    final ok = await confirmAction(
      context,
      title: context.trRead(en: 'Delete student?', ar: 'حذف الطالب؟'),
      message: context.trRead(
        en: 'The student and their records will be removed from the school. This cannot be undone.',
        ar: 'سيُحذف الطالب وسجلاته من المدرسة. لا يمكن التراجع عن ذلك.',
      ),
      confirmLabel: context.trRead(en: 'Delete', ar: 'حذف'),
      danger: true,
    );
    if (!ok || !mounted) return;
    try {
      await sl<StudentRepository>().delete(widget.studentId!);
      if (!mounted) return;
      showSnack(context, context.trRead(en: 'Student deleted', ar: 'تم حذف الطالب'));
      context.pop(true);
    } catch (e) {
      if (mounted) showSnack(context, StudentRepository.messageFor(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _editing ? context.tr(en: 'Edit student', ar: 'تعديل بيانات الطالب') : context.tr(en: 'Add student', ar: 'إضافة طالب');
    if (_loading) return SchoolPage(title: title, body: const LoadingBox());
    if (_loadError != null) return SchoolPage(title: title, body: ErrorBox(message: _loadError!, onRetry: _load));

    return SchoolPage(
      title: title,
      actions: [
        if (_editing)
          BarAction(icon: LucideIcons.trash2, tooltip: context.tr(en: 'Delete', ar: 'حذف'), onPressed: _saving ? null : _delete),
      ],
      bottomBar: BottomAction(
        label: context.tr(en: 'Save', ar: 'حفظ'),
        icon: LucideIcons.check,
        busy: _saving,
        onPressed: _save,
      ),
      body: Form(
        key: _form,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LabeledField(
                label: context.tr(en: 'Full name (English)', ar: 'الاسم الكامل (بالإنجليزية)'),
                controller: _name,
                validator: (v) => (v == null || v.trim().isEmpty) ? context.trRead(en: 'Enter the name', ar: 'أدخل الاسم') : null,
              ),
              LabeledField(
                label: context.tr(en: 'Full name (Arabic)', ar: 'الاسم الكامل (بالعربية)'),
                controller: _nameAr,
                textDirection: TextDirection.rtl,
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: LabeledDropdown<String>(
                      label: context.tr(en: 'Grade', ar: 'الصف'),
                      value: schoolGrades.contains(_grade) ? _grade : null,
                      items: [for (final g in schoolGrades) DropdownMenuItem(value: g, child: Text(gradeLabel(context, g)))],
                      onChanged: (v) => setState(() => _grade = v),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: LabeledField(
                      label: context.tr(en: 'Section', ar: 'الشعبة'),
                      controller: _section,
                      hint: 'A',
                    ),
                  ),
                ],
              ),
              LabeledField(
                label: context.tr(en: 'Jordanian national number (optional)', ar: 'الرقم الوطني الأردني (اختياري)'),
                controller: _nationalId,
                hint: context.tr(en: '10 digits', ar: '10 أرقام'),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                validator: (v) => (v == null || v.trim().isEmpty || Validators.isValidNationalId(v))
                    ? null
                    : context.trRead(en: 'The national number has 10 digits', ar: 'الرقم الوطني مكوّن من 10 أرقام'),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  context.tr(
                    en: 'Leave it empty for students without a Jordanian national number (for example a passport or personal number).',
                    ar: 'اتركه فارغاً للطلاب الذين لا يحملون رقماً وطنياً أردنياً (مثل جواز السفر أو الرقم الشخصي).',
                  ),
                  style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
                ),
              ),
              Text(context.tr(en: 'Date of birth', ar: 'تاريخ الميلاد'),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: SchooKeepColors.textPrimary)),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: _pickDob,
                icon: const Icon(LucideIcons.calendar, size: 16),
                label: Text(_dob == null ? context.tr(en: 'Choose a date', ar: 'اختر تاريخاً') : fmtDate(context, _dob)),
                style: OutlinedButton.styleFrom(alignment: AlignmentDirectional.centerStart, minimumSize: const Size.fromHeight(44)),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: LabeledDropdown<String>(
                      label: context.tr(en: 'Gender', ar: 'الجنس'),
                      value: _gender,
                      items: [
                        DropdownMenuItem(value: 'male', child: Text(context.tr(en: 'Male', ar: 'ذكر'))),
                        DropdownMenuItem(value: 'female', child: Text(context.tr(en: 'Female', ar: 'أنثى'))),
                      ],
                      onChanged: (v) => setState(() => _gender = v),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: LabeledDropdown<String>(
                      label: context.tr(en: 'Blood type', ar: 'فصيلة الدم'),
                      value: _bloodType,
                      items: [for (final b in _bloodTypes) DropdownMenuItem(value: b, child: Text(b))],
                      onChanged: (v) => setState(() => _bloodType = v),
                    ),
                  ),
                ],
              ),
              LabeledField(
                label: context.tr(en: 'Medical summary', ar: 'ملخص طبي'),
                controller: _summary,
                maxLines: 4,
                hint: context.tr(en: 'Conditions the nurse should know about', ar: 'حالات يجب أن يعرفها الممرض'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
