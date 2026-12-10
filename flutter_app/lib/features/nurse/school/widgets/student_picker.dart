import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/student.dart';
import '../../../../data/repositories/student_repository.dart';
import '../view/students_screen.dart';
import 'school_widgets.dart';

/// Opens a searchable list of the school's students and returns the chosen one.
/// Students whose id is in [exclude] are not offered.
Future<Student?> pickStudent(BuildContext context, {Set<int> exclude = const {}}) {
  return showModalBottomSheet<Student>(
    context: context,
    isScrollControlled: true,
    backgroundColor: SchooKeepColors.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (ctx) => FractionallySizedBox(heightFactor: 0.85, child: _StudentPicker(exclude: exclude)),
  );
}

class _StudentPicker extends StatefulWidget {
  const _StudentPicker({required this.exclude});

  final Set<int> exclude;

  @override
  State<_StudentPicker> createState() => _StudentPickerState();
}

class _StudentPickerState extends State<_StudentPicker> {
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
      final list = await loadAllStudents(query: _query);
      if (mounted) {
        setState(() {
          _students = list.where((s) => !widget.exclude.contains(s.id)).toList();
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = StudentRepository.messageFor(e);
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(context.tr(en: 'Choose a student', ar: 'اختر طالباً'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SearchField(
              hint: context.tr(en: 'Search by name', ar: 'ابحث بالاسم'),
              onChanged: (v) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 350), () {
                  _query = v.trim();
                  _load();
                });
              },
            ),
          ),
          Expanded(
            child: _loading
                ? const LoadingBox()
                : _error != null
                    ? SingleChildScrollView(child: ErrorBox(message: _error!, onRetry: _load))
                    : _students.isEmpty
                        ? EmptyBox(icon: LucideIcons.searchX, title: context.tr(en: 'No students found', ar: 'لا يوجد طلاب'))
                        : ListView.builder(
                            itemCount: _students.length,
                            itemBuilder: (ctx, i) {
                              final s = _students[i];
                              return ListTile(
                                leading: const Icon(LucideIcons.user, color: SchooKeepColors.primary),
                                title: Text(context.isRTL ? (s.nameAr ?? s.name) : s.name),
                                subtitle: Text(gradeLabel(context, s.grade) + (s.section != null ? ' ${s.section}' : '')),
                                onTap: () => Navigator.of(context).pop(s),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
