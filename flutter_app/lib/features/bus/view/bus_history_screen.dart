import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/jo_tokens.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/data_state.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/bus_boarding_event.dart';
import '../../../data/models/bus_route.dart';
import '../../../data/models/pickup.dart';
import '../../../data/repositories/bus_repository.dart';
import '../../../data/repositories/pickup_repository.dart';
import '../cubit/load_cubit.dart';
import '../widgets/bus_widgets.dart';

class _DayLog {
  const _DayLog({required this.events, required this.pickups});

  final List<({BusBoardingEvent event, BusRoute route})> events;
  final List<({Pickup pickup, BusRoute? route})> pickups;
}

/// Past days on the driver's routes: boarding / drop-off events and
/// hand-overs at the stops.
class BusHistoryScreen extends StatefulWidget {
  const BusHistoryScreen({super.key});

  @override
  State<BusHistoryScreen> createState() => _BusHistoryScreenState();
}

class _BusHistoryScreenState extends State<BusHistoryScreen> {
  late final List<DateTime> _days = _schoolDays();
  late DateTime _day = _days.first;

  static List<DateTime> _schoolDays() {
    final out = <DateTime>[];
    var d = DateTime.now();
    d = DateTime(d.year, d.month, d.day);
    while (out.length < 10) {
      if (JoTokens.schoolDays.contains(d.weekday)) out.add(d);
      d = d.subtract(const Duration(days: 1));
    }
    return out;
  }

  static Future<_DayLog> _load(DateTime day) async {
    final date = DateFormat('yyyy-MM-dd').format(day);
    final buses = sl<BusRepository>();
    final routes = (await buses.list()).items;
    final (full, page) = await (
      Future.wait(routes.map((r) => buses.showOn(r.id, date))),
      sl<PickupRepository>().list(date: date, location: 'bus_stop'),
    ).wait;
    final byId = {for (final r in full) r.id: r};
    final events = [
      for (final r in full)
        for (final e in r.events) (event: e, route: r),
    ]..sort((a, b) => (b.event.occurredAt ?? '').compareTo(a.event.occurredAt ?? ''));
    final pickups = [
      for (final p in page.items)
        if (p.busRouteId == null || byId.containsKey(p.busRouteId)) (pickup: p, route: byId[p.busRouteId]),
    ];
    return _DayLog(events: events, pickups: pickups);
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      key: ValueKey(_day),
      create: (_) => LoadCubit<_DayLog>(() => _load(_day), messageFor: BusRepository.messageFor),
      child: SchooKeepScaffold(
        showAiButton: false,
        scrollable: false,
        appBar: SchooKeepAppBar(
          title: context.tr(en: 'Route history', ar: 'سجل الرحلات'),
          onBack: () => context.safeBack('/bus/route'),
        ),
        body: Column(
          children: [
            SizedBox(
              height: 64,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                scrollDirection: Axis.horizontal,
                itemCount: _days.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final d = _days[i];
                  final selected = d == _day;
                  return ChoiceChip(
                    selected: selected,
                    showCheckmark: false,
                    label: Text(i == 0 ? context.tr(en: 'Today', ar: 'اليوم') : fmtDate(d),
                        style: TextStyle(fontSize: 15, color: selected ? Colors.white : SchooKeepColors.textPrimary)),
                    selectedColor: SchooKeepColors.primary,
                    onSelected: (_) => setState(() => _day = d),
                  );
                },
              ),
            ),
            Expanded(
              child: BlocBuilder<LoadCubit<_DayLog>, DataState<_DayLog>>(
                builder: (context, state) {
                  final cubit = context.read<LoadCubit<_DayLog>>();
                  return RefreshIndicator(
                    onRefresh: () => cubit.load(silent: true),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                      children: [
                        BusDataView<_DayLog>(
                          state: state,
                          onRetry: cubit.load,
                          builder: (log) => _content(context, log),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context, _DayLog log) {
    if (log.events.isEmpty && log.pickups.isEmpty) {
      return BusEmptyView(
        icon: LucideIcons.history,
        text: context.tr(en: 'Nothing was recorded on your routes this day.', ar: 'لم يُسجَّل شيء على مساراتك في هذا اليوم.'),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (log.pickups.isNotEmpty) ...[
          BusSectionTitle(context.tr(en: 'Hand-overs at the stops', ar: 'التسليم عند المواقف')),
          for (final p in log.pickups) _PickupRow(pickup: p.pickup, route: p.route),
        ],
        if (log.events.isNotEmpty) ...[
          BusSectionTitle(context.tr(en: 'Boarding and drop-off', ar: 'الصعود والنزول')),
          for (final e in log.events) _EventRow(event: e.event, route: e.route),
        ],
      ],
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event, required this.route});
  final BusBoardingEvent event;
  final BusRoute route;

  @override
  Widget build(BuildContext context) {
    final s = event.student ?? route.students.where((x) => x.id == event.studentId).firstOrNull;
    final name = s != null ? studentName(context, s) : '#${event.studentId}';
    final (label, icon, color) = switch (event.status) {
      'boarded' => (context.tr(en: 'Got on', ar: 'صعد'), LucideIcons.logIn, const Color(0xFF1D4ED8)),
      'deboarded' => (context.tr(en: 'Got off', ar: 'نزل'), LucideIcons.logOut, SchooKeepColors.greenChipText),
      'absent' => (context.tr(en: 'Absent', ar: 'غائب'), LucideIcons.userX, SchooKeepColors.amberText),
      _ => (event.status, LucideIcons.circle, SchooKeepColors.textSecondary),
    };
    return SchooKeepCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$name · $label', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                Text(
                  [?event.stopName, route.busNumber ?? route.name].join(' · '),
                  style: const TextStyle(fontSize: 13, color: SchooKeepColors.textSecondary),
                ),
              ],
            ),
          ),
          Text(fmtTime(parseTime(event.occurredAt)), style: const TextStyle(fontSize: 14, color: SchooKeepColors.textSecondary)),
        ],
      ),
    );
  }
}

class _PickupRow extends StatelessWidget {
  const _PickupRow({required this.pickup, required this.route});
  final Pickup pickup;
  final BusRoute? route;

  @override
  Widget build(BuildContext context) {
    final s = pickup.student;
    final name = s != null ? studentName(context, s) : '#${pickup.studentId}';
    final person = pickup.authorizedPerson;
    final (label, icon, color) = switch (pickup.status) {
      'released' => (
          person != null
              ? context.tr(en: 'Handed to ${person.name} (${relationshipLabel(context, person.relationship)})',
                  ar: 'سُلّم إلى ${person.name} (${relationshipLabel(context, person.relationship)})')
              : context.tr(en: 'Handed over', ar: 'تم التسليم'),
          LucideIcons.checkCircle2,
          SchooKeepColors.greenChipText
        ),
      'denied' => (
          context.tr(en: 'Refused: ${pickup.notes ?? ''}', ar: 'رُفض: ${pickup.notes ?? ''}'),
          LucideIcons.shieldClose,
          SchooKeepColors.error
        ),
      'no_show' => (context.tr(en: 'Nobody came; stayed on the bus', ar: 'لم يحضر أحد؛ بقي في الحافلة'), LucideIcons.userX, SchooKeepColors.amberText),
      _ => (context.tr(en: 'Code checked, not completed', ar: 'تم التحقق من الرمز ولم يكتمل'), LucideIcons.qrCode, SchooKeepColors.textSecondary),
    };
    return SchooKeepCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                Text(label, style: TextStyle(fontSize: 14, color: color)),
                Text([?pickup.stopName, ?(route?.busNumber ?? route?.name)].join(' · '),
                    style: const TextStyle(fontSize: 13, color: SchooKeepColors.textSecondary)),
              ],
            ),
          ),
          Text(fmtTime(parseTime(pickup.releasedAt ?? pickup.createdAt)),
              style: const TextStyle(fontSize: 14, color: SchooKeepColors.textSecondary)),
        ],
      ),
    );
  }
}
