import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/repositories/student_repository.dart';
import '../widgets/school_widgets.dart';
import 'students_screen.dart';

/// `/nurse/school/students/promote`: end-of-year promotion to the next grade.
class SchoolStudentPromotionScreen extends StatefulWidget {
  const SchoolStudentPromotionScreen({super.key});

  @override
  State<SchoolStudentPromotionScreen> createState() => _SchoolStudentPromotionScreenState();
}

class _SchoolStudentPromotionScreenState extends State<SchoolStudentPromotionScreen> {
  String _from = 'all';
  bool _busy = false;
  Map<String, dynamic>? _result;

  Future<void> _promote() async {
    final all = _from == 'all';
    final ok = await confirmAction(
      context,
      title: context.trRead(en: 'Promote students?', ar: 'ترفيع الطلاب؟'),
      message: all
          ? context.trRead(
              en: 'Every student with a numeric grade moves up one grade. Run this once, at the end of the school year.',
              ar: 'ينتقل كل طالب صفّه رقمي إلى الصف التالي. نفّذ ذلك مرة واحدة في نهاية العام الدراسي.',
            )
          : context.trRead(
              en: 'Students in grade $_from move up one grade.',
              ar: 'ينتقل طلاب الصف $_from إلى الصف التالي.',
            ),
      confirmLabel: context.trRead(en: 'Promote', ar: 'ترفيع'),
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final r = await sl<StudentRepository>().promote(fromGrade: all ? null : _from);
      if (mounted) {
        setState(() {
          _busy = false;
          _result = r;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, StudentRepository.messageFor(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final details = (_result?['details'] as Map?) ?? const {};
    final promoted = (details['promoted'] as List? ?? const []).cast<Map>();
    final skipped = (details['skipped'] as List? ?? const []).cast<Map>();
    final numericGrades = schoolGrades.where((g) => int.tryParse(g) != null).toList();

    return SchoolPage(
      title: context.tr(en: 'End-of-year promotion', ar: 'الترفيع في نهاية العام'),
      onBack: () => context.pop(_result != null),
      bottomBar: BottomAction(
        label: context.tr(en: 'Promote', ar: 'ترفيع'),
        icon: LucideIcons.arrowUpCircle,
        busy: _busy,
        onPressed: _promote,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SchooKeepCard(
              color: SchooKeepColors.amberBg,
              borderColor: SchooKeepColors.warning.withAlpha(80),
              child: Text(
                context.tr(
                  en: 'Promotion adds one to each numeric grade (4 becomes 5). Kindergarten and other grades written in letters are skipped and listed, so you can change them by hand.',
                  ar: 'يضيف الترفيع واحداً إلى كل صف رقمي (الرابع يصبح الخامس). تُتخطّى صفوف الروضة والصفوف المكتوبة بالحروف وتظهر في القائمة لتعديلها يدوياً.',
                ),
                style: const TextStyle(fontSize: 13, color: SchooKeepColors.amberText),
              ),
            ),
            const SizedBox(height: 16),
            LabeledDropdown<String>(
              label: context.tr(en: 'Which students', ar: 'أي طلاب'),
              value: _from,
              items: [
                DropdownMenuItem(value: 'all', child: Text(context.tr(en: 'All grades', ar: 'كل الصفوف'))),
                for (final g in numericGrades) DropdownMenuItem(value: g, child: Text(gradeLabel(context, g))),
              ],
              onChanged: (v) => setState(() => _from = v ?? 'all'),
            ),
            if (_result != null) ...[
              Row(
                children: [
                  StatusPill(
                    label: context.tr(en: 'Promoted: ${_result!['promoted_count'] ?? 0}', ar: 'تم ترفيعهم: ${_result!['promoted_count'] ?? 0}'),
                    color: SchooKeepColors.accent,
                  ),
                  const SizedBox(width: 8),
                  StatusPill(
                    label: context.tr(en: 'Skipped: ${_result!['skipped_count'] ?? 0}', ar: 'تم تخطّيهم: ${_result!['skipped_count'] ?? 0}'),
                    color: SchooKeepColors.warning,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final p in promoted)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('${p['name']}: ${p['from_grade']} → ${p['to_grade']}', style: const TextStyle(fontSize: 13)),
                ),
              if (skipped.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(context.tr(en: 'Skipped', ar: 'تم تخطّيهم'),
                    style: const TextStyle(fontWeight: FontWeight.w700, color: SchooKeepColors.warning)),
                for (final s in skipped)
                  Text('${s['name']}: ${s['grade'] ?? '—'}', style: const TextStyle(fontSize: 13, color: SchooKeepColors.textSecondary)),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
