import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/data_state.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/bias_incident.dart';
import '../../../data/repositories/bias_incident_repository.dart';
import '../cubit/load_cubit.dart';
import '../widgets/bus_widgets.dart';

/// Labels for the concern categories the driver can choose.
const busConcernCategories = <(String, String, String)>[
  ('bullying', 'Bullying', 'تنمّر'),
  ('verbal', 'Verbal abuse', 'إساءة لفظية'),
  ('physical', 'Physical fight or hitting', 'شجار أو ضرب'),
  ('harassment', 'Harassment', 'تحرّش أو مضايقة'),
  ('exclusion', 'Exclusion or discrimination', 'إقصاء أو تمييز'),
  ('safety', 'Unsafe behaviour on the bus', 'سلوك غير آمن في الحافلة'),
  ('other', 'Other', 'أخرى'),
];

String concernCategoryLabel(BuildContext context, String id) {
  for (final c in busConcernCategories) {
    if (c.$1 == id) return context.trRead(en: c.$2, ar: c.$3);
  }
  return id;
}

/// The driver's own concern reports and their status (the nurse follows up).
class BusReportsScreen extends StatelessWidget {
  const BusReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LoadCubit<List<BiasIncident>>(() => sl<BiasIncidentRepository>().list(),
          messageFor: BiasIncidentRepository.messageFor),
      child: Builder(builder: (context) {
        final cubit = context.read<LoadCubit<List<BiasIncident>>>();
        return SchooKeepScaffold(
          showAiButton: false,
          scrollable: false,
          appBar: SchooKeepAppBar(
            title: context.tr(en: 'My concern reports', ar: 'بلاغاتي'),
            onBack: () => context.safeBack('/bus/route'),
          ),
          bottomBar: Container(
            color: SchooKeepColors.surface,
            padding: const EdgeInsets.all(16),
            child: SchooKeepButton(
              label: context.tr(en: 'New report', ar: 'بلاغ جديد'),
              icon: LucideIcons.plus,
              height: 60,
              onPressed: () async {
                final created = await context.push<bool>('/bus/reports/new');
                if (created == true) await cubit.load(silent: true);
              },
            ),
          ),
          body: BlocBuilder<LoadCubit<List<BiasIncident>>, DataState<List<BiasIncident>>>(
            builder: (context, state) => RefreshIndicator(
              onRefresh: () => cubit.load(silent: true),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  Text(
                    context.tr(
                      en: 'Reports go to the school nurse, who follows up. Only you and the nurse see your reports.',
                      ar: 'تصل البلاغات إلى ممرضة المدرسة لمتابعتها. لا يرى بلاغاتك إلا أنت والممرضة.',
                    ),
                    style: const TextStyle(fontSize: 14, color: SchooKeepColors.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  BusDataView<List<BiasIncident>>(
                    state: state,
                    onRetry: cubit.load,
                    builder: (items) => items.isEmpty
                        ? BusEmptyView(
                            icon: LucideIcons.shieldCheck,
                            text: context.tr(en: 'You have not sent any reports.', ar: 'لم ترسل أي بلاغ بعد.'),
                          )
                        : Column(children: [for (final r in items) _ReportCard(report: r)]),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report});
  final BiasIncident report;

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg) = switch (report.status) {
      'under_review' => (context.tr(en: 'Being reviewed', ar: 'قيد المراجعة'), const Color(0xFFDBEAFE), const Color(0xFF1D4ED8)),
      'action_plan_active' => (context.tr(en: 'Action under way', ar: 'قيد المعالجة'), SchooKeepColors.amberChipBg, SchooKeepColors.amberText),
      'resolved' => (context.tr(en: 'Resolved', ar: 'تمت المعالجة'), SchooKeepColors.greenChipBg, SchooKeepColors.greenChipText),
      _ => (context.tr(en: 'Sent', ar: 'مُرسَل'), SchooKeepColors.border, SchooKeepColors.textSecondary),
    };
    final where = report.location == 'bus_stop'
        ? context.tr(en: 'At the bus stop', ar: 'عند موقف الحافلة')
        : context.tr(en: 'On the bus', ar: 'في الحافلة');
    return SchooKeepCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(report.studentName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              ),
              SchooKeepBadge(label: label, background: bg, foreground: fg, fontSize: 13),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              concernCategoryLabel(context, report.category),
              where,
              ?report.busRouteNumber,
              fmtDate(report.createdAt.toLocal()),
            ].join(' · '),
            style: const TextStyle(fontSize: 14, color: SchooKeepColors.textSecondary),
          ),
          const SizedBox(height: 8),
          Text(report.description, style: const TextStyle(fontSize: 15)),
        ],
      ),
    );
  }
}
