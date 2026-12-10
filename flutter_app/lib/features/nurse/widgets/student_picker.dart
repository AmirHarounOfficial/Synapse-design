import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/student.dart';
import '../../../data/repositories/student_repository.dart';
import 'nurse_ui.dart';

/// Opens a searchable list of the school's students and returns the one picked.
Future<Student?> pickStudent(BuildContext context) => showModalBottomSheet<Student>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SchooKeepColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => const _StudentPickerSheet(),
    );

class _StudentPickerSheet extends StatefulWidget {
  const _StudentPickerSheet();

  @override
  State<_StudentPickerSheet> createState() => _StudentPickerSheetState();
}

class _StudentPickerSheetState extends State<_StudentPickerSheet> {
  final _repo = sl<StudentRepository>();
  Timer? _debounce;
  String _query = '';
  bool _loading = true;
  String? _error;
  List<Student> _students = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _repo.list(query: _query);
      if (!mounted) return;
      setState(() {
        _students = page.items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = StudentRepository.messageFor(e);
        _loading = false;
      });
    }
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _query = v.trim();
      _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height * 0.75;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: height,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(context.tr(en: 'Choose a student', ar: 'اختر الطالب'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                autofocus: true,
                onChanged: _onChanged,
                decoration: nurseInput(
                  context.tr(en: 'Search by name or national number', ar: 'ابحث بالاسم أو الرقم الوطني'),
                  suffix: const Icon(LucideIcons.search, size: 18),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _loading
                  ? const NurseLoading()
                  : _error != null
                      ? NurseError(message: _error!, onRetry: _load)
                      : _students.isEmpty
                          ? NurseEmpty(message: context.tr(en: 'No students found.', ar: 'لا يوجد طلاب مطابقون.'))
                          : ListView.builder(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              itemCount: _students.length,
                              itemBuilder: (_, i) {
                                final s = _students[i];
                                return NurseTile(
                                  leading: NurseAvatar(s.initials, photoUrl: s.photoUrl),
                                  title: nurseName(context, s.name, s.nameAr),
                                  subtitle: [
                                    if (s.classLabel.isNotEmpty) context.tr(en: 'Class ${s.classLabel}', ar: 'الصف ${s.classLabel}'),
                                    if (s.hasSevereAllergy) context.tr(en: 'Severe allergy', ar: 'حساسية شديدة'),
                                  ].join(' · '),
                                  onTap: () => Navigator.of(context).pop(s),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A form field that shows the chosen student and opens [pickStudent].
class StudentPickerField extends StatelessWidget {
  const StudentPickerField({super.key, required this.student, required this.onChanged, this.enabled = true});

  final Student? student;
  final ValueChanged<Student> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final s = student;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: !enabled
          ? null
          : () async {
              final picked = await pickStudent(context);
              if (picked != null) onChanged(picked);
            },
      child: InputDecorator(
        decoration: nurseInput(context.tr(en: 'Student', ar: 'الطالب'), suffix: const Icon(LucideIcons.search, size: 18)),
        child: Text(
          s == null
              ? context.tr(en: 'Tap to choose', ar: 'اضغط للاختيار')
              : '${nurseName(context, s.name, s.nameAr)}${s.classLabel.isEmpty ? '' : ' · ${s.classLabel}'}',
          style: TextStyle(color: s == null ? SchooKeepColors.textSecondary : SchooKeepColors.textPrimary),
        ),
      ),
    );
  }
}
