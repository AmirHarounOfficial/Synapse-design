import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/repositories/analytics_repository.dart';
import '../widgets/nurse_ui.dart';

/// Health figures for the school from the analytics API (overview + health).
class NurseReportsScreen extends StatefulWidget {
  const NurseReportsScreen({super.key});

  @override
  State<NurseReportsScreen> createState() => _NurseReportsScreenState();
}

class _NurseReportsScreenState extends State<NurseReportsScreen> {
  Map<String, dynamic>? _overview;
  Map<String, dynamic>? _health;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _overview = null;
    });
    try {
      final repo = sl<AnalyticsRepository>();
      final overview = await repo.overview();
      final health = await repo.health();
      if (mounted) {
        setState(() {
          _overview = overview;
          _health = health;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = AnalyticsRepository.messageFor(e));
    }
  }

  String _key(BuildContext context, String k) => switch (k) {
        'low' => context.tr(en: 'Low', ar: 'منخفضة'),
        'medium' => context.tr(en: 'Medium', ar: 'متوسطة'),
        'high' => context.tr(en: 'High', ar: 'عالية'),
        'critical' => context.tr(en: 'Critical', ar: 'حرجة'),
        'approved' || 'active' => context.tr(en: 'Active', ar: 'فعّالة'),
        'pending' => context.tr(en: 'Waiting', ar: 'بالانتظار'),
        'suspended' => context.tr(en: 'Paused', ar: 'موقوفة'),
        'declined' => context.tr(en: 'Declined', ar: 'مرفوضة'),
        'given' => context.tr(en: 'Given', ar: 'أُعطيت'),
        'missed' => context.tr(en: 'Missed', ar: 'فائتة'),
        'refused' => context.tr(en: 'Refused', ar: 'مرفوضة'),
        'conflict' => context.tr(en: 'Held back', ar: 'لم تُعطَ'),
        _ => k,
      };

  Widget _breakdown(BuildContext context, String title, Object? data) {
    final map = data is Map ? data.cast<String, dynamic>() : const <String, dynamic>{};
    final total = map.values.fold<num>(0, (a, b) => a + ((b as num?) ?? 0));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NurseSectionTitle(title),
        if (map.isEmpty)
          NurseEmpty(message: context.tr(en: 'No data yet.', ar: 'لا توجد بيانات بعد.'))
        else
          SchooKeepCard(
            child: Column(
              children: [
                for (final e in map.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        SizedBox(width: 120, child: Text(_key(context, e.key), style: const TextStyle(fontSize: 13))),
                        Expanded(
                          child: LinearProgressIndicator(
                            value: total == 0 ? 0 : ((e.value as num?) ?? 0) / total,
                            minHeight: 8,
                            borderRadius: BorderRadius.circular(4),
                            backgroundColor: SchooKeepColors.border,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text('${e.value}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final o = _overview;
    final h = _health ?? const <String, dynamic>{};
    Widget stat(String label, Object? v) => Expanded(
          child: SchooKeepCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Text('${v ?? '—'}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: SchooKeepColors.primary)),
                Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: SchooKeepColors.textSecondary)),
              ],
            ),
          ),
        );
    return SchooKeepScaffold(
      roleContext: 'nurse',
      title: context.tr(en: 'Health reports', ar: 'التقارير الصحية'),
      onBack: () => context.safeBack('/nurse/dashboard'),
      actions: [IconButton(icon: const Icon(LucideIcons.refreshCw, size: 18), onPressed: _load)],
      body: _error != null
          ? NurseError(message: _error!, onRetry: _load)
          : o == null
              ? const NurseLoading()
              : Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        stat(context.tr(en: 'Students', ar: 'الطلاب'), o['total_students']),
                        const SizedBox(width: 8),
                        stat(context.tr(en: 'Visits this week', ar: 'زيارات هذا الأسبوع'), o['clinic_visits_this_week']),
                        const SizedBox(width: 8),
                        stat(context.tr(en: 'With allergies', ar: 'لديهم حساسية'), h['students_with_allergens']),
                      ]),
                      _breakdown(context, context.tr(en: 'Clinic visits by severity', ar: 'الزيارات حسب الشدة'), h['clinic_visits_by_severity']),
                      _breakdown(context, context.tr(en: 'Clinic visits by reason', ar: 'الزيارات حسب السبب'), h['clinic_visits_by_category']),
                      _breakdown(context, context.tr(en: 'Medications by status', ar: 'الأدوية حسب الحالة'), h['medications_by_status']),
                      _breakdown(context, context.tr(en: 'Doses by result', ar: 'الجرعات حسب النتيجة'), h['doses_by_status']),
                    ],
                  ),
                ),
    );
  }
}
