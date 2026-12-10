import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/router/safe_back.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/models/authorized_person.dart';
import '../../../../data/models/student.dart';
import '../../../../data/repositories/pickup_repository.dart';
import '../../widgets/nurse_ui.dart';
import '../../widgets/student_picker.dart';

/// Releasing a child at the gate without a QR code: pick the student, then an
/// authorised person or type who is collecting; the nurse confirms the ID check.
class GateManualScreen extends StatefulWidget {
  const GateManualScreen({super.key});

  @override
  State<GateManualScreen> createState() => _GateManualScreenState();
}

class _GateManualScreenState extends State<GateManualScreen> {
  final _repo = sl<PickupRepository>();
  final _name = TextEditingController();
  final _relationship = TextEditingController();
  final _notes = TextEditingController();
  Student? _student;
  List<AuthorizedPerson>? _persons;
  String? _personsError;
  int? _personId; // null = someone else
  bool _idChecked = false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _relationship.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickStudent(Student s) async {
    setState(() {
      _student = s;
      _persons = null;
      _personsError = null;
      _personId = null;
    });
    try {
      final list = (await _repo.authorizedPersonsForStudent(s.id)).where((p) => p.isActive).toList();
      if (mounted) setState(() => _persons = list);
    } catch (e) {
      if (mounted) setState(() => _personsError = PickupRepository.messageFor(e));
    }
  }

  AuthorizedPerson? get _person {
    for (final p in _persons ?? const <AuthorizedPerson>[]) {
      if (p.id == _personId) return p;
    }
    return null;
  }

  Future<void> _release() async {
    final s = _student!;
    final p = _person;
    setState(() => _saving = true);
    try {
      await _repo.manual(
        studentId: s.id,
        authorizedPersonId: p?.id,
        collectorName: p?.name ?? _name.text.trim(),
        relationship: p?.relationship ?? (_relationship.text.trim().isEmpty ? null : _relationship.text.trim()),
        notes: ['ID checked by the nurse.', if (_notes.text.trim().isNotEmpty) _notes.text.trim()].join(' '),
      );
      if (!mounted) return;
      nurseSnack(context, context.tr(en: 'Released. The parents are told.', ar: 'تم التسليم وإبلاغ ولي الأمر.'));
      context.safeBack('/nurse/gate');
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      nurseSnack(context, PickupRepository.messageFor(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final persons = _persons;
    final collectorOk = _personId != null || _name.text.trim().isNotEmpty;
    final canRelease = !_saving && _student != null && collectorOk && _idChecked;
    return SchooKeepScaffold(
      roleContext: 'nurse',
      showAiButton: false,
      title: context.tr(en: 'Release without QR', ar: 'تسليم بدون رمز QR'),
      onBack: () => context.safeBack('/nurse/gate'),
      bottomBar: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SchooKeepButton(
          label: context.tr(en: 'Release the child', ar: 'تسليم الطفل'),
          icon: LucideIcons.userCheck,
          onPressed: canRelease ? _release : null,
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StudentPickerField(student: _student, onChanged: _pickStudent),
            if (_student != null) ...[
              NurseSectionTitle(context.tr(en: 'Who is collecting', ar: 'من يستلم الطفل')),
              if (_personsError != null)
                NurseBanner(text: _personsError!, color: SchooKeepColors.error)
              else if (persons == null)
                const LinearProgressIndicator()
              else
                RadioGroup<int?>(
                  groupValue: _personId,
                  onChanged: (v) => setState(() => _personId = v),
                  child: Column(
                    children: [
                      for (final p in persons)
                        RadioListTile<int?>(
                          value: p.id,
                          contentPadding: EdgeInsets.zero,
                          secondary: NurseAvatar(p.initials, size: 36, photoUrl: p.photoUrl),
                          title: Text(p.name),
                          subtitle: Text([if (p.relationship != null) p.relationship!, if (p.phone != null) p.phone!].join(' · ')),
                        ),
                      RadioListTile<int?>(
                        value: null,
                        contentPadding: EdgeInsets.zero,
                        title: Text(context.tr(en: 'Someone else', ar: 'شخص آخر')),
                      ),
                    ],
                  ),
                ),
              if (persons != null && persons.isEmpty)
                NurseBanner(
                  color: SchooKeepColors.warning,
                  text: context.tr(
                    en: 'The parents have not added anyone yet. Release only to a parent after checking their ID.',
                    ar: 'لم يضف أولياء الأمور أحداً بعد. سلّمي الطفل لولي أمره فقط بعد التحقق من هويته.',
                  ),
                ),
              if (_personId == null) ...[
                const SizedBox(height: 8),
                TextField(controller: _name, onChanged: (_) => setState(() {}), decoration: nurseInput(context.tr(en: "Collector's full name *", ar: 'الاسم الكامل للمستلِم *'))),
                const SizedBox(height: 8),
                TextField(controller: _relationship, decoration: nurseInput(context.tr(en: 'Relationship to the child', ar: 'صلة القرابة بالطفل'))),
                const SizedBox(height: 8),
                NurseBanner(
                  color: SchooKeepColors.warning,
                  text: context.tr(
                    en: 'This person is not on the parents\' list. Call a parent to confirm before releasing.',
                    ar: 'هذا الشخص غير موجود في قائمة أولياء الأمور. اتصلي بولي الأمر للتأكيد قبل التسليم.',
                  ),
                ),
              ],
              const SizedBox(height: 8),
              TextField(controller: _notes, decoration: nurseInput(context.tr(en: 'Notes (e.g. ID number seen)', ar: 'ملاحظات (مثل رقم الهوية)'))),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _idChecked,
                onChanged: (v) => setState(() => _idChecked = v ?? false),
                title: Text(context.tr(en: 'I checked their ID', ar: 'تحققتُ من هويته')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
