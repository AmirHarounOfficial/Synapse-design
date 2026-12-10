import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/data_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/student.dart';
import '../../../data/repositories/student_repository.dart';
import '../cubit/student_list_cubit.dart';
import '../widgets/nurse_ui.dart';

/// Students tab: search the school's students and open a health record.
class StudentSearchScreen extends StatelessWidget {
  const StudentSearchScreen({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
        create: (_) => StudentListCubit(sl<StudentRepository>()),
        child: const _View(),
      );
}

class _View extends StatefulWidget {
  const _View();

  @override
  State<_View> createState() => _ViewState();
}

class _ViewState extends State<_View> {
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _query = v.trim();
      context.read<StudentListCubit>().load(query: _query);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<StudentListCubit>();
    return SchooKeepScaffold(
      reserveBottomNav: true,
      roleContext: 'nurse',
      title: context.tr(en: 'Students', ar: 'الطلاب'),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              onChanged: _onChanged,
              decoration: nurseInput(
                context.tr(en: 'Search by name or national number', ar: 'ابحث بالاسم أو الرقم الوطني'),
                suffix: const Icon(LucideIcons.search, size: 18),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(LucideIcons.doorOpen, size: 16),
                    label: Text(context.tr(en: 'Early dismissals', ar: 'الانصراف المبكر')),
                    onPressed: () => context.push('/nurse/early-dismissals'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(LucideIcons.qrCode, size: 16),
                    label: Text(context.tr(en: 'School gate', ar: 'بوابة المدرسة')),
                    onPressed: () => context.push('/nurse/gate'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            BlocBuilder<StudentListCubit, DataState<List<Student>>>(
              builder: (context, state) => NurseAsync<List<Student>>(
                state: state,
                onRetry: () => cubit.load(query: _query),
                builder: (students) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (students.isEmpty)
                      NurseEmpty(message: context.tr(en: 'No students found.', ar: 'لا يوجد طلاب مطابقون.'), icon: LucideIcons.users),
                    for (final s in students)
                      NurseTile(
                        leading: NurseAvatar(s.initials, photoUrl: s.photoUrl),
                        title: nurseName(context, s.name, s.nameAr),
                        subtitle: [
                          if (s.classLabel.isNotEmpty) context.tr(en: 'Class ${s.classLabel}', ar: 'الصف ${s.classLabel}'),
                          if (s.allergens.isNotEmpty)
                            context.tr(
                              en: 'Allergies: ${s.allergens.map((a) => a.allergen).join(', ')}',
                              ar: 'الحساسية: ${s.allergens.map((a) => a.allergenAr ?? a.allergen).join('، ')}',
                            ),
                        ].join(' · '),
                        accent: s.hasSevereAllergy ? SchooKeepColors.error : null,
                        onTap: () => context.push('/nurse/students/${s.id}'),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
