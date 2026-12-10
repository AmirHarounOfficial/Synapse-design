import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/repositories/analytics_repository.dart';
import '../cubit/load_cubit.dart';
import '../widgets/school_widgets.dart';

typedef _Analytics = ({Map<String, dynamic> overview, Map<String, dynamic> health, Map<String, dynamic> annual});

int _int(Object? v) => (v as num?)?.toInt() ?? 0;

Map<String, int> _counts(Object? v) =>
    v is Map ? {for (final e in v.entries) e.key.toString(): _int(e.value)} : const <String, int>{};

/// Words for the status and severity keys the server uses.
String analyticsKeyLabel(BuildContext context, String key) => switch (key) {
      'low' => context.tr(en: 'Low', ar: 'منخفضة'),
      'medium' => context.tr(en: 'Medium', ar: 'متوسطة'),
      'high' => context.tr(en: 'High', ar: 'عالية'),
      'critical' => context.tr(en: 'Critical', ar: 'حرجة'),
      'approved' => context.tr(en: 'Approved', ar: 'معتمد'),
      'pending' => context.tr(en: 'Pending', ar: 'قيد الانتظار'),
      'declined' || 'rejected' => context.tr(en: 'Declined', ar: 'مرفوض'),
      'suspended' => context.tr(en: 'Suspended', ar: 'موقوف'),
      'authorized' => context.tr(en: 'Authorised by parent', ar: 'بموافقة ولي الأمر'),
      'given' => context.tr(en: 'Given', ar: 'أُعطيت'),
      'missed' => context.tr(en: 'Missed', ar: 'فائتة'),
      'refused' => context.tr(en: 'Refused', ar: 'رفضها الطالب'),
      'held' => context.tr(en: 'Held', ar: 'مؤجلة'),
      'expired' => context.tr(en: 'Expired', ar: 'منتهية'),
      _ => key,
    };

/// `/nurse/school/analytics`: health analytics and the annual report.
class SchoolAnalyticsScreen extends StatefulWidget {
  const SchoolAnalyticsScreen({super.key});

  @override
  State<SchoolAnalyticsScreen> createState() => _SchoolAnalyticsScreenState();
}

class _SchoolAnalyticsScreenState extends State<SchoolAnalyticsScreen> {
  int _year = DateTime.now().year;
  late final _cubit = LoadCubit<_Analytics>(() async {
    final repo = sl<AnalyticsRepository>();
    final r = await Future.wait([repo.overview(), repo.health(), repo.annualReport(year: _year)]);
    return (overview: r[0], health: r[1], annual: r[2]);
  });

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final thisYear = DateTime.now().year;
    return BlocProvider.value(
      value: _cubit,
      child: SchoolPage(
        title: context.tr(en: 'Analytics and annual report', ar: 'التحليلات والتقرير السنوي'),
        actions: [
          BarAction(icon: LucideIcons.refreshCw, tooltip: context.tr(en: 'Refresh', ar: 'تحديث'), onPressed: () => _cubit.load(quiet: true)),
        ],
        body: LoadView<_Analytics>(
          builder: (context, a) {
            final o = a.overview;
            final h = a.health;
            final y = a.annual;
            return Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionLabel(context.tr(en: 'Today', ar: 'اليوم')),
                  _StatGrid(stats: [
                    (context.tr(en: 'Students', ar: 'الطلاب'), _int(o['total_students']), LucideIcons.graduationCap),
                    (context.tr(en: 'Clinic visits today', ar: 'زيارات العيادة اليوم'), _int(o['clinic_visits_today']), LucideIcons.stethoscope),
                    (context.tr(en: 'Visits this week', ar: 'زيارات هذا الأسبوع'), _int(o['clinic_visits_this_week']), LucideIcons.calendar),
                    (context.tr(en: 'Active medications', ar: 'أدوية فعّالة'), _int(o['active_medications']), LucideIcons.pill),
                    (context.tr(en: 'Documents to review', ar: 'وثائق للمراجعة'), _int(o['pending_documents']), LucideIcons.fileText),
                    (context.tr(en: 'Open emergency consents', ar: 'موافقات طارئة مفتوحة'), _int(o['open_emergency_consents']), LucideIcons.siren),
                    (context.tr(en: 'Low medication supply', ar: 'أدوية قاربت على النفاد'), _int(o['low_supply_medications']), LucideIcons.alertTriangle),
                    (context.tr(en: 'Students with allergies', ar: 'طلاب لديهم حساسية'), _int(h['students_with_allergens']), LucideIcons.shieldAlert),
                  ]),
                  _Breakdown(title: context.tr(en: 'Clinic visits by severity', ar: 'زيارات العيادة حسب الخطورة'), counts: _counts(h['clinic_visits_by_severity'])),
                  _Breakdown(
                    title: context.tr(en: 'Clinic visits by reason', ar: 'زيارات العيادة حسب السبب'),
                    counts: _counts(h['clinic_visits_by_category']),
                    translate: false,
                  ),
                  _Breakdown(title: context.tr(en: 'Medications by status', ar: 'الأدوية حسب الحالة'), counts: _counts(h['medications_by_status'])),
                  _Breakdown(title: context.tr(en: 'Doses by status', ar: 'الجرعات حسب الحالة'), counts: _counts(h['doses_by_status'])),
                  SectionLabel(
                    context.tr(en: 'Annual report', ar: 'التقرير السنوي'),
                    trailing: DropdownButton<int>(
                      value: _year,
                      underline: const SizedBox.shrink(),
                      items: [for (var yr = thisYear; yr >= thisYear - 4; yr--) DropdownMenuItem(value: yr, child: Text('$yr'))],
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() => _year = v);
                        _cubit.load(quiet: true);
                      },
                    ),
                  ),
                  _StatGrid(stats: [
                    (context.tr(en: 'Clinic visits', ar: 'زيارات العيادة'), _int(y['total_clinic_visits']), LucideIcons.stethoscope),
                    (context.tr(en: 'Doses given', ar: 'الجرعات المعطاة'), _int(y['total_doses_administered']), LucideIcons.pill),
                    (context.tr(en: 'Emergency consents', ar: 'الموافقات الطارئة'), _int(y['total_emergency_consents']), LucideIcons.siren),
                    (
                      context.tr(en: 'Documents processed', ar: 'الوثائق المعالجة'),
                      _counts(y['documents_processed']).values.fold<int>(0, (s, v) => s + v),
                      LucideIcons.fileCheck
                    ),
                  ]),
                  _Breakdown(title: context.tr(en: 'Visits by severity', ar: 'الزيارات حسب الخطورة'), counts: _counts(y['clinic_visits_by_severity'])),
                  _Breakdown(title: context.tr(en: 'Doses by status', ar: 'الجرعات حسب الحالة'), counts: _counts(y['doses_by_status'])),
                  _Breakdown(
                      title: context.tr(en: 'Emergency consents by answer', ar: 'الموافقات الطارئة حسب الرد'),
                      counts: _counts(y['emergency_consents_by_status'])),
                  _Breakdown(title: context.tr(en: 'Documents by result', ar: 'الوثائق حسب النتيجة'), counts: _counts(y['documents_processed'])),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.stats});

  final List<(String, int, IconData)> stats;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: LayoutBuilder(
          builder: (context, c) {
            final w = (c.maxWidth - 10) / 2;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final (label, value, icon) in stats)
                  SizedBox(
                    width: w,
                    child: SchooKeepCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(icon, size: 18, color: SchooKeepColors.primary),
                          const SizedBox(height: 8),
                          Text('$value', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                          Text(label, style: const TextStyle(fontSize: 11, color: SchooKeepColors.textSecondary)),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      );
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.title, required this.counts, this.translate = true});

  final String title;
  final Map<String, int> counts;
  final bool translate;

  @override
  Widget build(BuildContext context) {
    final total = counts.values.fold<int>(0, (s, v) => s + v);
    final entries = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return SchooKeepCard(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          const SizedBox(height: 10),
          if (entries.isEmpty)
            Text(context.tr(en: 'No data for this period.', ar: 'لا توجد بيانات لهذه الفترة.'),
                style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary)),
          for (final e in entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(child: Text(translate ? analyticsKeyLabel(context, e.key) : e.key, style: const TextStyle(fontSize: 12))),
                    Text('${e.value}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  ]),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: total == 0 ? 0 : e.value / total,
                      minHeight: 6,
                      color: SchooKeepColors.primary,
                      backgroundColor: SchooKeepColors.border,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
