import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/bus_route.dart';
import '../../../../data/repositories/bus_repository.dart';
import '../cubit/load_cubit.dart';
import '../widgets/school_widgets.dart';

String periodLabel(BuildContext context, String? p) => p == 'afternoon'
    ? context.tr(en: 'Afternoon (home)', ar: 'بعد الظهر (العودة)')
    : context.tr(en: 'Morning (to school)', ar: 'صباحاً (إلى المدرسة)');

String routeStatusLabel(BuildContext context, String? s) => switch (s) {
      'in_progress' => context.tr(en: 'On the road', ar: 'في الطريق'),
      'completed' => context.tr(en: 'Finished', ar: 'انتهت'),
      _ => context.tr(en: 'Scheduled', ar: 'مجدولة'),
    };

/// `/nurse/school/bus-routes`: route setup.
class SchoolBusRoutesScreen extends StatefulWidget {
  const SchoolBusRoutesScreen({super.key});

  @override
  State<SchoolBusRoutesScreen> createState() => _SchoolBusRoutesScreenState();
}

class _SchoolBusRoutesScreenState extends State<SchoolBusRoutesScreen> {
  final _cubit = LoadCubit<List<BusRoute>>(() async => (await sl<BusRepository>().list()).items);

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _open(String path) async {
    final result = await context.push<Object?>(path);
    if (result == true || result is int) _cubit.load(quiet: true);
    if (result is int && mounted) _open('/nurse/school/bus-routes/$result/riders');
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: SchoolPage(
        title: context.tr(en: 'Bus routes', ar: 'خطوط الحافلات'),
        actions: [
          BarAction(
            icon: LucideIcons.plus,
            tooltip: context.tr(en: 'New route', ar: 'خط جديد'),
            onPressed: () => _open('/nurse/school/bus-routes/new'),
          ),
        ],
        body: Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 24),
          child: LoadView<List<BusRoute>>(
            isEmpty: (l) => l.isEmpty,
            emptyIcon: LucideIcons.bus,
            emptyTitle: context.tr(en: 'No bus routes yet', ar: 'لا توجد خطوط حافلات بعد'),
            emptyText: context.tr(
              en: 'Create a route, choose its driver and add the students who ride it.',
              ar: 'أنشئ خطاً واختر سائقه وأضف الطلاب الذين يركبونه.',
            ),
            builder: (context, routes) => Column(
              children: [
                for (final r in routes)
                  ListCard(
                    icon: LucideIcons.bus,
                    iconColor: SchooKeepColors.warning,
                    title: r.name,
                    subtitle: [
                      if (r.busNumber != null) context.tr(en: 'Bus ${r.busNumber}', ar: 'حافلة ${r.busNumber}'),
                      periodLabel(context, r.period),
                      r.driverName ?? context.tr(en: 'No driver', ar: 'بلا سائق'),
                    ].join(' · '),
                    extra: Wrap(spacing: 6, runSpacing: 6, children: [
                      StatusPill(
                        label: context.tr(en: '${r.studentsCount ?? r.students.length} riders', ar: '${r.studentsCount ?? r.students.length} راكب'),
                        color: SchooKeepColors.primary,
                        icon: LucideIcons.users,
                      ),
                      StatusPill(
                        label: routeStatusLabel(context, r.status),
                        color: r.inProgress ? SchooKeepColors.secondary : SchooKeepColors.textSecondary,
                      ),
                    ]),
                    onTap: () => _open('/nurse/school/bus-routes/${r.id}/riders'),
                    trailing: PopupMenuButton<String>(
                      icon: const Icon(LucideIcons.moreHorizontal, size: 18, color: SchooKeepColors.textSecondary),
                      onSelected: (v) => _open(v == 'edit' ? '/nurse/school/bus-routes/${r.id}/edit' : '/nurse/school/bus-routes/${r.id}/riders'),
                      itemBuilder: (ctx) => [
                        PopupMenuItem(value: 'edit', child: Text(context.tr(en: 'Edit route', ar: 'تعديل الخط'))),
                        PopupMenuItem(value: 'riders', child: Text(context.tr(en: 'Riders and stops', ar: 'الركّاب والمحطات'))),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
