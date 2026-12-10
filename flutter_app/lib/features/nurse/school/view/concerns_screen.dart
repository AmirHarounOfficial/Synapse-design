import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/bias_incident.dart';
import '../../../../data/repositories/bias_incident_repository.dart';
import '../cubit/load_cubit.dart';
import '../widgets/school_widgets.dart';

// ── Labels for concern reports ───────────────────────────────────────────────

String concernStatusLabel(BuildContext context, String s) => switch (s) {
      'under_review' => context.tr(en: 'Under review', ar: 'قيد المراجعة'),
      'action_plan_active' => context.tr(en: 'Action plan active', ar: 'خطة متابعة جارية'),
      'resolved' => context.tr(en: 'Resolved', ar: 'مغلق'),
      _ => context.tr(en: 'New', ar: 'جديد'),
    };

Color concernStatusColor(String s) => switch (s) {
      'under_review' => SchooKeepColors.secondary,
      'action_plan_active' => const Color(0xFF7C3AED),
      'resolved' => SchooKeepColors.accent,
      _ => SchooKeepColors.warning,
    };

String concernSeverityLabel(BuildContext context, String s) => switch (s) {
      'low' => context.tr(en: 'Low', ar: 'منخفضة'),
      'high' => context.tr(en: 'High', ar: 'عالية'),
      'critical' => context.tr(en: 'Critical', ar: 'حرجة'),
      _ => context.tr(en: 'Medium', ar: 'متوسطة'),
    };

Color concernSeverityColor(String s) => switch (s) {
      'low' => SchooKeepColors.accent,
      'high' => const Color(0xFFEA580C),
      'critical' => SchooKeepColors.error,
      _ => SchooKeepColors.warning,
    };

/// Reports are free-text categories on the server; known ones get a label.
String concernCategoryLabel(BuildContext context, String c) => switch (c) {
      'bullying' => context.tr(en: 'Bullying', ar: 'تنمّر'),
      'verbal' || 'verbal_slur' => context.tr(en: 'Verbal abuse', ar: 'إساءة لفظية'),
      'physical' => context.tr(en: 'Physical', ar: 'اعتداء جسدي'),
      'exclusion' => context.tr(en: 'Exclusion', ar: 'إقصاء'),
      'harassment' => context.tr(en: 'Harassment', ar: 'تحرّش'),
      'discrimination' || 'religious_ethnic_bias' => context.tr(en: 'Discrimination', ar: 'تمييز'),
      'cyberbullying' || 'online' => context.tr(en: 'Online bullying', ar: 'تنمّر إلكتروني'),
      'symbol_graffiti' => context.tr(en: 'Offensive writing or symbols', ar: 'كتابات أو رموز مسيئة'),
      'other' => context.tr(en: 'Other', ar: 'أخرى'),
      _ => c,
    };

String concernLocationLabel(BuildContext context, String l) => switch (l) {
      'classroom' => context.tr(en: 'Classroom', ar: 'الصف'),
      'hallway' => context.tr(en: 'Hallway', ar: 'الممر'),
      'playground' => context.tr(en: 'Playground', ar: 'الساحة'),
      'bus' => context.tr(en: 'Bus', ar: 'الحافلة'),
      'bus_stop' => context.tr(en: 'Bus stop', ar: 'موقف الحافلة'),
      'online' => context.tr(en: 'Online', ar: 'عبر الإنترنت'),
      'outside_school' => context.tr(en: 'Outside school', ar: 'خارج المدرسة'),
      _ => context.tr(en: 'Other', ar: 'أخرى'),
    };

String reporterRoleLabel(BuildContext context, String r) => switch (r) {
      'bus_driver' => context.tr(en: 'Bus driver', ar: 'سائق الحافلة'),
      'parent' => context.tr(en: 'Parent', ar: 'ولي الأمر'),
      'nurse' => context.tr(en: 'Nurse', ar: 'الممرض/ة'),
      'anonymous' => context.tr(en: 'Anonymous', ar: 'مجهول'),
      _ => context.tr(en: 'Staff', ar: 'أحد الموظفين'),
    };

/// `/nurse/school/concerns`: concern reports (bullying, discrimination,
/// harassment) from bus drivers and parents.
class SchoolConcernsScreen extends StatefulWidget {
  const SchoolConcernsScreen({super.key});

  @override
  State<SchoolConcernsScreen> createState() => _SchoolConcernsScreenState();
}

class _SchoolConcernsScreenState extends State<SchoolConcernsScreen> {
  String _status = 'open';
  String _severity = 'all';
  late final _cubit = LoadCubit<List<BiasIncident>>(() async {
    final list = await sl<BiasIncidentRepository>().list(
      status: _status == 'open' ? null : _status,
      severity: _severity == 'all' ? null : _severity,
    );
    return _status == 'open' ? list.where((i) => i.status != 'resolved').toList() : list;
  });

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: SchoolPage(
        title: context.tr(en: 'Concern reports', ar: 'بلاغات المخاوف'),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(
                context.tr(
                  en: 'Bullying, discrimination and harassment reported by bus drivers and parents. Only nurses see these reports.',
                  ar: 'حالات التنمّر والتمييز والتحرّش التي يبلّغ عنها سائقو الحافلات وأولياء الأمور. لا يطّلع عليها إلا الممرضون.',
                ),
                style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: ChoiceRow<String>(
                options: [
                  ('open', context.tr(en: 'Open', ar: 'مفتوحة')),
                  ('submitted', concernStatusLabel(context, 'submitted')),
                  ('under_review', concernStatusLabel(context, 'under_review')),
                  ('action_plan_active', concernStatusLabel(context, 'action_plan_active')),
                  ('resolved', concernStatusLabel(context, 'resolved')),
                  ('all', context.tr(en: 'All', ar: 'الكل')),
                ],
                selected: _status,
                onSelected: (v) {
                  setState(() => _status = v);
                  _cubit.load(quiet: true);
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: ChoiceRow<String>(
                options: [
                  ('all', context.tr(en: 'Any severity', ar: 'كل الدرجات')),
                  for (final s in ['low', 'medium', 'high', 'critical']) (s, concernSeverityLabel(context, s)),
                ],
                selected: _severity,
                onSelected: (v) {
                  setState(() => _severity = v);
                  _cubit.load(quiet: true);
                },
              ),
            ),
            LoadView<List<BiasIncident>>(
              isEmpty: (l) => l.isEmpty,
              emptyIcon: LucideIcons.shieldCheck,
              emptyTitle: context.tr(en: 'No concern reports', ar: 'لا توجد بلاغات'),
              builder: (context, list) => Column(
                children: [
                  for (final i in list)
                    ListCard(
                      icon: LucideIcons.shieldAlert,
                      iconColor: concernSeverityColor(i.severity),
                      title: '${i.studentName} · ${concernCategoryLabel(context, i.category)}',
                      subtitle: [
                        concernLocationLabel(context, i.location),
                        '${reporterRoleLabel(context, i.reporterRole)}: ${i.reporterName}',
                        fmtDate(context, i.createdAt),
                      ].join(' · '),
                      extra: Wrap(spacing: 6, runSpacing: 6, children: [
                        StatusPill(label: concernStatusLabel(context, i.status), color: concernStatusColor(i.status)),
                        StatusPill(label: concernSeverityLabel(context, i.severity), color: concernSeverityColor(i.severity)),
                      ]),
                      onTap: () async {
                        final changed = await context.push<bool>('/nurse/school/concerns/${i.id}');
                        if (changed == true) _cubit.load(quiet: true);
                      },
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
