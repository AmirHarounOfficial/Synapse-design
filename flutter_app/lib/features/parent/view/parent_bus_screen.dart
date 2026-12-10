import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/localization/l10n_ext.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/launch.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/auth_user.dart';
import '../../../data/models/bus_route.dart';
import '../widgets/labels.dart';
import '../widgets/load_cubit.dart';
import '../widgets/parent_data.dart';
import '../widgets/parent_ui.dart';

/// `/parent/app/bus`: the child's bus route(s), the driver, the child's stop
/// and today's boarding and drop-off events as the driver records them.
///
/// There is no GPS feed, so no live map or bus position is shown; the status
/// comes from the driver starting and finishing the route and marking each
/// child. While a trip is under way the screen refreshes every 30 seconds.
class ParentBusScreen extends StatelessWidget {
  const ParentBusScreen({super.key});

  @override
  Widget build(BuildContext context) => ParentPage(
        title: context.tr(en: 'School bus', ar: 'حافلة المدرسة'),
        onBack: () => context.safeBack('/parent/app/home'),
        body: ChildScope(
          builder: (context, child) => LoadView<List<BusRoute>>(
            load: () => routesForChild(child.id),
            isEmpty: (l) => l.isEmpty,
            empty: EmptyState(
              icon: LucideIcons.bus,
              title: context.tr(en: 'Not on a bus route', ar: 'غير مسجّل في خط حافلة'),
              message: context.tr(
                en: '${firstName(context, child)} is not on a school bus route. If this is wrong, message the school nurse.',
                ar: '${firstName(context, child)} غير مسجّل في خط حافلة مدرسية. إذا كان هذا خطأ فراسل ممرضة المدرسة.',
              ),
            ),
            builder: (context, routes, reload) => _AutoRefresh(
              active: routes.any((r) => r.inProgress),
              reload: reload,
              child: RefreshIndicator(
                onRefresh: reload,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                  children: [for (final r in routes) _RouteCard(route: r, child: child)],
                ),
              ),
            ),
          ),
        ),
      );
}

class _AutoRefresh extends StatefulWidget {
  const _AutoRefresh({required this.active, required this.reload, required this.child});

  final bool active;
  final Future<void> Function() reload;
  final Widget child;

  @override
  State<_AutoRefresh> createState() => _AutoRefreshState();
}

class _AutoRefreshState extends State<_AutoRefresh> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_AutoRefresh old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.active && _timer == null) {
      _timer = Timer.periodic(const Duration(seconds: 30), (_) => widget.reload());
    } else if (!widget.active) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _RouteCard extends StatelessWidget {
  const _RouteCard({required this.route, required this.child});

  final BusRoute route;
  final ChildSummary child;

  @override
  Widget build(BuildContext context) {
    final r = route;
    final status = busRouteStatus(context, r);
    final rider = r.students.where((s) => s.id == child.id).firstOrNull;
    final events = r.events.where((e) => e.studentId == child.id).toList()
      ..sort((a, b) => (a.occurredAt ?? '').compareTo(b.occurredAt ?? ''));
    return SchooKeepCard(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.bus, color: SchooKeepColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(busPeriod(context, r.period), style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                      [r.name, if (r.busNumber != null) context.tr(en: 'Bus ${r.busNumber}', ar: 'الحافلة ${r.busNumber}')]
                          .join(' · '),
                      style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
                    ),
                  ],
                ),
              ),
              StatusChip(status.text, status.color),
            ],
          ),
          const Divider(height: 24),
          if (rider?.stopName != null)
            InfoLine(LucideIcons.mapPin, context.tr(en: 'Stop: ${rider!.stopName}', ar: 'الموقف: ${rider.stopName}')),
          if (r.driverName != null)
            InfoLine(LucideIcons.user, context.tr(en: 'Driver: ${r.driverName}', ar: 'السائق: ${r.driverName}')),
          if (r.driverPhone != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: InkWell(
                onTap: () async {
                  if (await Launch.call(r.driverPhone!)) return;
                  await Clipboard.setData(ClipboardData(text: r.driverPhone!));
                  if (context.mounted) showSnack(context, context.trRead(en: 'Number copied.', ar: 'تم نسخ الرقم.'));
                },
                child: Row(
                  children: [
                    const Icon(LucideIcons.phone, size: 14, color: SchooKeepColors.primary),
                    const SizedBox(width: 6),
                    Text(r.driverPhone!,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(fontSize: 13, color: SchooKeepColors.primary, fontWeight: FontWeight.w600)),
                    const SizedBox(width: 6),
                    const Icon(LucideIcons.phoneCall, size: 12, color: SchooKeepColors.textSecondary),
                  ],
                ),
              ),
            ),
          SectionTitle(context.tr(en: 'Today', ar: 'اليوم')),
          if (events.isEmpty)
            Text(
              r.inProgress
                  ? context.tr(
                      en: 'The bus is on its way. Nothing recorded for ${firstName(context, child)} yet.',
                      ar: 'الحافلة في الطريق. لم يُسجّل شيء لـ ${firstName(context, child)} بعد.',
                    )
                  : context.tr(en: 'Nothing recorded yet today.', ar: 'لم يُسجّل شيء اليوم بعد.'),
              style: const TextStyle(color: SchooKeepColors.textSecondary),
            )
          else
            for (final e in events)
              Builder(builder: (context) {
                final l = busEvent(context, e);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Icon(LucideIcons.circleDot, size: 16, color: l.color),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          [l.text, ?e.stopName].join(' · '),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(fmtTime(e.occurredAtDate), style: const TextStyle(color: SchooKeepColors.textSecondary)),
                    ],
                  ),
                );
              }),
          if (r.inProgress)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                context.tr(en: 'Updates every 30 seconds while the trip is under way.', ar: 'يتحدّث كل 30 ثانية أثناء الرحلة.'),
                style: const TextStyle(fontSize: 11, color: SchooKeepColors.textSecondary),
              ),
            ),
        ],
      ),
    );
  }
}
