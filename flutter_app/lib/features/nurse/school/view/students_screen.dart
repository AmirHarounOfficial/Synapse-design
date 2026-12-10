import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/student.dart';
import '../../../../data/repositories/student_repository.dart';
import '../cubit/load_cubit.dart';
import '../widgets/school_widgets.dart';

/// Grades offered in the filter and the student form (Jordanian schools: KG1,
/// KG2 and grades 1 to 12).
const List<String> schoolGrades = ['KG1', 'KG2', '1', '2', '3', '4', '5', '6', '7', '8', '9', '10', '11', '12'];

/// Loads every page of students for a search.
Future<List<Student>> loadAllStudents({String? query, String? grade}) async {
  final repo = sl<StudentRepository>();
  final all = <Student>[];
  var page = 1;
  while (true) {
    final res = await repo.list(query: query, grade: grade, page: page);
    all.addAll(res.items);
    if (!res.hasMore || page >= 40) break;
    page++;
  }
  return all;
}

/// `/nurse/school/students`: the students office.
class SchoolStudentsScreen extends StatefulWidget {
  const SchoolStudentsScreen({super.key});

  @override
  State<SchoolStudentsScreen> createState() => _SchoolStudentsScreenState();
}

class _SchoolStudentsScreenState extends State<SchoolStudentsScreen> {
  String _query = '';
  String _grade = 'all';
  Timer? _debounce;
  late final LoadCubit<List<Student>> _cubit =
      LoadCubit<List<Student>>(() => loadAllStudents(query: _query, grade: _grade == 'all' ? null : _grade));

  @override
  void dispose() {
    _debounce?.cancel();
    _cubit.close();
    super.dispose();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _query = v.trim();
      _cubit.load(quiet: true);
    });
  }

  Future<void> _open(String path) async {
    final changed = await context.push<bool>(path);
    if (changed == true) _cubit.load(quiet: true);
  }

  Future<void> _delete(Student s) async {
    final ok = await confirmAction(
      context,
      title: context.trRead(en: 'Delete student?', ar: 'حذف الطالب؟'),
      message: context.trRead(
        en: '${s.name} and their records will be removed from the school. This cannot be undone.',
        ar: 'سيُحذف ${s.nameAr ?? s.name} وسجلاته من المدرسة. لا يمكن التراجع عن ذلك.',
      ),
      confirmLabel: context.trRead(en: 'Delete', ar: 'حذف'),
      danger: true,
    );
    if (!ok || !mounted) return;
    try {
      await sl<StudentRepository>().delete(s.id);
      if (!mounted) return;
      showSnack(context, context.trRead(en: 'Student deleted', ar: 'تم حذف الطالب'));
      _cubit.load(quiet: true);
    } catch (e) {
      if (mounted) showSnack(context, StudentRepository.messageFor(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: SchoolPage(
        title: context.tr(en: 'Students', ar: 'الطلاب'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(LucideIcons.moreVertical, size: 20, color: SchooKeepColors.primary),
            onSelected: _open,
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: '/nurse/school/students/import',
                child: Text(context.tr(en: 'Import a list', ar: 'استيراد قائمة')),
              ),
              PopupMenuItem(
                value: '/nurse/school/students/promote',
                child: Text(context.tr(en: 'End-of-year promotion', ar: 'الترفيع في نهاية العام')),
              ),
            ],
          ),
          BarAction(
            icon: LucideIcons.userPlus,
            tooltip: context.tr(en: 'Add student', ar: 'إضافة طالب'),
            onPressed: () => _open('/nurse/school/students/new'),
          ),
        ],
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: SearchField(
                hint: context.tr(en: 'Search by name or national number', ar: 'ابحث بالاسم أو الرقم الوطني'),
                onChanged: _onSearch,
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final g in ['all', ...schoolGrades])
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: ChoiceChip(
                        label: Text(g == 'all' ? context.tr(en: 'All grades', ar: 'كل الصفوف') : gradeLabel(context, g)),
                        selected: _grade == g,
                        showCheckmark: false,
                        selectedColor: SchooKeepColors.brandGreenLight,
                        labelStyle: TextStyle(
                            fontSize: 12, color: _grade == g ? SchooKeepColors.primary : SchooKeepColors.textSecondary),
                        onSelected: (_) {
                          setState(() => _grade = g);
                          _cubit.load(quiet: true);
                        },
                      ),
                    ),
                ],
              ),
            ),
            LoadView<List<Student>>(
              isEmpty: (l) => l.isEmpty,
              emptyIcon: LucideIcons.graduationCap,
              emptyTitle: context.tr(en: 'No students found', ar: 'لا يوجد طلاب'),
              emptyText: context.tr(
                en: 'Add a student or import your class lists.',
                ar: 'أضف طالباً أو استورد قوائم الصفوف.',
              ),
              builder: (context, students) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Text(
                      context.tr(en: '${students.length} students', ar: '${students.length} طالب'),
                      style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
                    ),
                  ),
                  for (final s in students)
                    ListCard(
                      icon: LucideIcons.user,
                      title: context.isRTL ? (s.nameAr ?? s.name) : s.name,
                      subtitle: [
                        gradeLabel(context, s.grade) + (s.section != null ? ' ${s.section}' : ''),
                        if (s.nationalId != null && s.nationalId!.isNotEmpty) s.nationalId!,
                      ].join(' · '),
                      extra: s.allergens.isEmpty
                          ? null
                          : StatusPill(
                              label: context.tr(en: 'Allergies: ${s.allergens.length}', ar: 'حساسية: ${s.allergens.length}'),
                              color: s.hasSevereAllergy ? SchooKeepColors.error : SchooKeepColors.warning,
                              icon: LucideIcons.alertTriangle,
                            ),
                      onTap: () => _open('/nurse/school/students/${s.id}/edit'),
                      trailing: PopupMenuButton<String>(
                        icon: const Icon(LucideIcons.moreHorizontal, size: 18, color: SchooKeepColors.textSecondary),
                        onSelected: (v) => v == 'edit' ? _open('/nurse/school/students/${s.id}/edit') : _delete(s),
                        itemBuilder: (ctx) => [
                          PopupMenuItem(value: 'edit', child: Text(context.tr(en: 'Edit', ar: 'تعديل'))),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text(context.tr(en: 'Delete', ar: 'حذف'), style: const TextStyle(color: SchooKeepColors.error)),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
