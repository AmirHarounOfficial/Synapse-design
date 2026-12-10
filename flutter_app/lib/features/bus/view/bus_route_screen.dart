import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/auth/session.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/data_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/bus_route.dart';
import '../../../data/models/early_dismissal.dart';
import '../../../data/models/student.dart';
import '../../../data/repositories/care_repository.dart';
import '../../../data/repositories/notification_repository.dart';
import '../cubit/bus_day_cubit.dart';
import '../cubit/load_cubit.dart';
import '../widgets/bus_widgets.dart';

/// The driver's home: the current route, start / finish, and marking each
/// rider at their stop (morning) or at school (afternoon).
class BusRouteScreen extends StatefulWidget {
  const BusRouteScreen({super.key});

  @override
  State<BusRouteScreen> createState() => _BusRouteScreenState();
}

class _BusRouteScreenState extends State<BusRouteScreen> {
  final Set<int> _busyRiders = {};
  bool _routeBusy = false;

  BusDayCubit get _cubit => context.read<BusDayCubit>();

  Future<void> _start(BusRoute route) async {
    setState(() => _routeBusy = true);
    final error = await _cubit.start(route.id);
    if (!mounted) return;
    setState(() => _routeBusy = false);
    showBusSnack(
      context,
      error ??
          context.trRead(
            en: 'Route started. Parents were told the bus is on its way.',
            ar: 'بدأت الرحلة. أُبلغ أولياء الأمور أن الحافلة في الطريق.',
          ),
      error: error != null,
    );
  }

  Future<void> _finish(BusRoute route, BusDay day) async {
    final onBoard = day.stillOnBoard;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(onBoard.isEmpty ? LucideIcons.flag : LucideIcons.alertTriangle,
            size: 36, color: onBoard.isEmpty ? SchooKeepColors.primary : SchooKeepColors.error),
        title: Text(onBoard.isEmpty
            ? context.tr(en: 'Finish the route?', ar: 'إنهاء الرحلة؟')
            : context.tr(en: 'Children are still on the bus', ar: 'ما زال أطفال في الحافلة')),
        content: Text(onBoard.isEmpty
            ? context.tr(en: 'Parents will be told the trip has finished.', ar: 'سيُبلَّغ أولياء الأمور بانتهاء الرحلة.')
            : context.tr(
                en: 'These children are still recorded on the bus:\n${onBoard.map((s) => s.name).join('\n')}\n\n'
                    'Check the bus. If you finish now, the school nurses are alerted at once.',
                ar: 'هؤلاء الأطفال ما زالوا مسجّلين في الحافلة:\n${onBoard.map((s) => studentName(context, s)).join('\n')}\n\n'
                    'افحص الحافلة. إذا أنهيت الرحلة الآن، تُنبَّه ممرضات المدرسة فوراً.',
              )),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(context.tr(en: 'Go back', ar: 'رجوع'), style: const TextStyle(fontSize: 16)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: onBoard.isEmpty ? SchooKeepColors.primary : SchooKeepColors.error,
              minimumSize: const Size(120, 48),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(onBoard.isEmpty
                ? context.tr(en: 'Finish', ar: 'إنهاء')
                : context.tr(en: 'Finish anyway', ar: 'إنهاء على أي حال')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _routeBusy = true);
    final error = await _cubit.finish(route.id);
    if (!mounted) return;
    setState(() => _routeBusy = false);
    if (error != null) {
      showBusSnack(context, error, error: true);
      return;
    }
    showBusSnack(
      context,
      onBoard.isEmpty
          ? context.trRead(en: 'Route finished. Parents were told.', ar: 'انتهت الرحلة. أُبلغ أولياء الأمور.')
          : context.trRead(
              en: 'Route finished. The school nurses were alerted that ${onBoard.length} child(ren) are still recorded on the bus.',
              ar: 'انتهت الرحلة. نُبّهت ممرضات المدرسة إلى أن ${onBoard.length} من الأطفال ما زالوا مسجّلين في الحافلة.',
            ),
      error: onBoard.isNotEmpty,
    );
  }

  Future<void> _mark(BusRoute route, Student s, String status) async {
    setState(() => _busyRiders.add(s.id));
    final atSchool = route.period == 'afternoon';
    final error = await _cubit.recordEvent(
      routeId: route.id,
      student: s,
      status: status,
      stopName: atSchool ? (Session.user?.schoolName ?? s.stopName) : s.stopName,
    );
    if (!mounted) return;
    setState(() => _busyRiders.remove(s.id));
    showBusSnack(
      context,
      error ??
          (status == 'absent'
              ? context.trRead(
                  en: '${studentName(context, s)}: absent. The parents were notified.',
                  ar: '${studentName(context, s)}: غائب. أُبلغ ولي الأمر.')
              : context.trRead(
                  en: '${studentName(context, s)}: on the bus. The parents were notified.',
                  ar: '${studentName(context, s)}: في الحافلة. أُبلغ ولي الأمر.')),
      error: error != null,
    );
  }

  Future<void> _allOff(BusRoute route, BusDay day) async {
    final onBoard = day.stillOnBoard;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr(en: 'Arrived at school?', ar: 'وصلت إلى المدرسة؟')),
        content: Text(context.tr(
          en: 'Record that ${onBoard.length} child(ren) got off at school. Parents are notified.',
          ar: 'تسجيل نزول ${onBoard.length} من الأطفال في المدرسة. يُبلَّغ أولياء الأمور.',
        )),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(context.tr(en: 'Cancel', ar: 'إلغاء'))),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(context.tr(en: 'All got off', ar: 'نزل الجميع')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _routeBusy = true);
    final error = await _cubit.allOffAtSchool(routeId: route.id, students: onBoard, stopName: Session.user?.schoolName);
    if (!mounted) return;
    setState(() => _routeBusy = false);
    showBusSnack(
      context,
      error ?? context.trRead(en: 'Recorded. Parents were notified.', ar: 'تم التسجيل. أُبلغ أولياء الأمور.'),
      error: error != null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SchooKeepScaffold(
      showAiButton: false,
      scrollable: false,
      appBar: SchooKeepAppBar(
        title: context.tr(en: 'My route', ar: 'مساري'),
        actions: const [_NotificationBell()],
      ),
      body: BlocBuilder<BusDayCubit, DataState<BusDay>>(
        builder: (context, state) {
          return RefreshIndicator(
            onRefresh: () => _cubit.load(silent: true),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                const BusAdvisoryBanner(),
                BusDataView<BusDay>(
                  state: state,
                  onRetry: _cubit.load,
                  builder: (day) => _content(context, day),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _content(BuildContext context, BusDay day) {
    final route = day.current;
    if (route == null) {
      return Column(
        children: [
          BusEmptyView(
            icon: LucideIcons.bus,
            text: context.tr(
              en: 'No route is assigned to you yet. The school nurse sets up routes.',
              ar: 'لم يُسند إليك أي مسار بعد. تتولى ممرضة المدرسة إعداد المسارات.',
            ),
          ),
          const BusEmergencyButton(),
        ],
      );
    }
    final morning = route.period != 'afternoon';
    final canMark = morning ? route.inProgress : !route.completed;
    final riders = day.riders;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RouteSwitcher(day: day),
        if (day.routes.length > 1) const SizedBox(height: 8),
        _RouteCard(
          route: route,
          day: day,
          busy: _routeBusy,
          onStart: () => _start(route),
          onFinish: () => _finish(route, day),
        ),
        const SizedBox(height: 12),
        const _DismissalsLink(),
        if (morning && route.inProgress && day.stillOnBoard.isNotEmpty) ...[
          SchooKeepButton(
            label: context.tr(en: 'Arrived at school: all got off', ar: 'الوصول إلى المدرسة: نزل الجميع'),
            icon: LucideIcons.school,
            variant: SchooKeepButtonVariant.secondary,
            height: 60,
            enabled: !_routeBusy,
            onPressed: () => _allOff(route, day),
          ),
          const SizedBox(height: 12),
        ],
        _Hint(
          text: morning
              ? (route.inProgress
                  ? context.tr(
                      en: 'At each stop, mark every child Boarded or Absent. Parents are notified by the app.',
                      ar: 'عند كل موقف، سجّل كل طفل: صعد أو غائب. يُبلَّغ ولي الأمر عبر التطبيق.')
                  : context.tr(
                      en: 'Start the route to mark the children at their stops.',
                      ar: 'ابدأ الرحلة لتسجيل الأطفال عند مواقفهم.'))
              : context.tr(
                  en: 'At school, mark who got on the bus. At each stop, hand the child over in the Hand-over tab.',
                  ar: 'في المدرسة، سجّل من صعد إلى الحافلة. وعند كل موقف، سلّم الطفل من تبويب التسليم.'),
        ),
        const SizedBox(height: 8),
        if (riders.isEmpty)
          BusEmptyView(
            icon: LucideIcons.users,
            text: context.tr(en: 'No children are on this route yet.', ar: 'لا يوجد أطفال على هذا المسار بعد.'),
          )
        else
          ..._ridersByStop(context, route, day, riders, canMark, morning),
        const SizedBox(height: 16),
        BusLinkTile(
          icon: LucideIcons.history,
          title: context.tr(en: 'Route history', ar: 'سجل الرحلات'),
          onTap: () => context.go('/bus/history'),
        ),
        BusLinkTile(
          icon: LucideIcons.shieldAlert,
          title: context.tr(en: 'Report a concern', ar: 'الإبلاغ عن مشكلة'),
          subtitle: context.tr(en: 'Bullying or an incident on the bus', ar: 'تنمّر أو حادثة في الحافلة'),
          onTap: () => context.go('/bus/reports'),
        ),
        const SizedBox(height: 8),
        const BusEmergencyButton(),
      ],
    );
  }

  List<Widget> _ridersByStop(
      BuildContext context, BusRoute route, BusDay day, List<Student> riders, bool canMark, bool morning) {
    final out = <Widget>[];
    String? lastStop;
    for (final s in riders) {
      final stop = s.stopName ?? context.tr(en: 'No stop set', ar: 'لا يوجد موقف');
      if (stop != lastStop) {
        out.add(BusSectionTitle(s.stopOrder != null ? '${s.stopOrder} · $stop' : stop));
        lastStop = stop;
      }
      out.add(_RiderCard(
        student: s,
        status: day.statusOf(s.id),
        lastTime: parseTime(route.lastEventFor(s.id)?.occurredAt),
        handedTo: day.lastPickupFor(s.id)?.authorizedPerson?.name,
        canMark: canMark,
        busy: _busyRiders.contains(s.id),
        morning: morning,
        onMark: (status) => _mark(route, s, status),
      ));
    }
    return out;
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(LucideIcons.info, size: 18, color: SchooKeepColors.textSecondary),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 14, color: SchooKeepColors.textSecondary))),
      ],
    );
  }
}

class _RouteCard extends StatelessWidget {
  const _RouteCard({required this.route, required this.day, required this.busy, required this.onStart, required this.onFinish});

  final BusRoute route;
  final BusDay day;
  final bool busy;
  final VoidCallback onStart;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final (statusBg, statusFg) = switch (route.status) {
      'in_progress' => (const Color(0xFFDBEAFE), const Color(0xFF1D4ED8)),
      'completed' => (SchooKeepColors.greenChipBg, SchooKeepColors.greenChipText),
      _ => (SchooKeepColors.border, SchooKeepColors.textSecondary),
    };
    return SchooKeepCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: SchooKeepColors.brandGreenLight, borderRadius: BorderRadius.circular(12)),
                child: const Icon(LucideIcons.bus, color: SchooKeepColors.primary, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(route.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(
                      [
                        periodLabel(context, route.period),
                        if (route.busNumber != null) context.tr(en: 'Bus ${route.busNumber}', ar: 'حافلة ${route.busNumber}'),
                      ].join(' · '),
                      style: const TextStyle(fontSize: 14, color: SchooKeepColors.textSecondary),
                    ),
                  ],
                ),
              ),
              SchooKeepBadge(label: routeStatusLabel(context, route), background: statusBg, foreground: statusFg, fontSize: 13),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _Count(label: context.tr(en: 'On bus', ar: 'في الحافلة'), value: day.count(RiderStatus.onBoard), color: const Color(0xFF1D4ED8)),
              _Count(label: context.tr(en: 'Off', ar: 'نزلوا'), value: day.count(RiderStatus.droppedOff), color: SchooKeepColors.greenChipText),
              _Count(label: context.tr(en: 'Absent', ar: 'غائب'), value: day.count(RiderStatus.absent), color: SchooKeepColors.amberText),
              _Count(label: context.tr(en: 'Not marked', ar: 'لم يُسجَّل'), value: day.count(RiderStatus.waiting), color: SchooKeepColors.textSecondary),
            ],
          ),
          const SizedBox(height: 14),
          if (busy)
            const SizedBox(height: 60, child: Center(child: CircularProgressIndicator()))
          else if (route.inProgress)
            SchooKeepButton(
              label: context.tr(en: 'Finish route', ar: 'إنهاء الرحلة'),
              icon: LucideIcons.flag,
              variant: SchooKeepButtonVariant.danger,
              height: 60,
              onPressed: onFinish,
            )
          else if (!route.completed)
            SchooKeepButton(
              label: context.tr(en: 'Start route', ar: 'بدء الرحلة'),
              icon: LucideIcons.play,
              height: 60,
              onPressed: onStart,
            )
          else
            Text(
              context.tr(en: 'This route has finished for today.', ar: 'انتهت رحلة هذا المسار لليوم.'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: SchooKeepColors.textSecondary),
            ),
        ],
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.label, required this.value, required this.color});
  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text('$value', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary)),
        ],
      ),
    );
  }
}

class _RiderCard extends StatelessWidget {
  const _RiderCard({
    required this.student,
    required this.status,
    required this.lastTime,
    required this.handedTo,
    required this.canMark,
    required this.busy,
    required this.morning,
    required this.onMark,
  });

  final Student student;
  final RiderStatus status;
  final DateTime? lastTime;
  final String? handedTo;
  final bool canMark;
  final bool busy;
  final bool morning;
  final ValueChanged<String> onMark;

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg) = riderStatusStyle(context, status);
    final showButtons = canMark && status != RiderStatus.droppedOff;
    return SchooKeepCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PersonAvatar(photoUrl: student.photoUrl, initials: student.initials, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(studentName(context, student), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                    if (student.classLabel.isNotEmpty)
                      Text(context.tr(en: 'Class ${student.classLabel}', ar: 'الصف ${student.classLabel}'),
                          style: const TextStyle(fontSize: 13, color: SchooKeepColors.textSecondary)),
                    if (student.hasSevereAllergy) SevereAllergyNote(student: student),
                    if (status == RiderStatus.droppedOff && handedTo != null)
                      Text(context.tr(en: 'Handed to $handedTo', ar: 'سُلّم إلى $handedTo'),
                          style: const TextStyle(fontSize: 13, color: SchooKeepColors.greenChipText)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  SchooKeepBadge(label: label, background: bg, foreground: fg, fontSize: 13),
                  if (lastTime != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(fmtTime(lastTime), style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary)),
                    ),
                ],
              ),
            ],
          ),
          if (showButtons) ...[
            const SizedBox(height: 12),
            if (busy)
              const SizedBox(height: 56, child: Center(child: CircularProgressIndicator()))
            else
              Row(
                children: [
                  Expanded(
                    child: _MarkButton(
                      label: morning ? context.tr(en: 'Boarded', ar: 'صعد') : context.tr(en: 'On the bus', ar: 'في الحافلة'),
                      icon: LucideIcons.checkCircle,
                      color: SchooKeepColors.primary,
                      selected: status == RiderStatus.onBoard,
                      onTap: () => onMark('boarded'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MarkButton(
                      label: context.tr(en: 'Absent', ar: 'غائب'),
                      icon: LucideIcons.userX,
                      color: SchooKeepColors.warning,
                      selected: status == RiderStatus.absent,
                      onTap: () => onMark('absent'),
                    ),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}

class _MarkButton extends StatelessWidget {
  const _MarkButton({required this.label, required this.icon, required this.color, required this.selected, required this.onTap});

  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Material(
        color: selected ? color : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: color, width: 2)),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          // Re-marking the same status would notify the parents twice.
          onTap: selected ? null : onTap,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 22, color: selected ? Colors.white : color),
              const SizedBox(width: 8),
              Flexible(
                child: Text(label,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: selected ? Colors.white : color)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Link to early dismissals with the number still waiting for the driver.
class _DismissalsLink extends StatelessWidget {
  const _DismissalsLink();

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LoadCubit<List<EarlyDismissal>>(
        () async => (await sl<CareRepository>().earlyDismissals()).items,
        messageFor: CareRepository.messageFor,
      ),
      child: BlocBuilder<LoadCubit<List<EarlyDismissal>>, DataState<List<EarlyDismissal>>>(
        builder: (context, state) {
          final waiting = state is DataLoaded<List<EarlyDismissal>>
              ? state.data.where((d) => d.pickupMethod == 'bus' && d.isOpen && d.driverAcknowledgedAt == null).length
              : 0;
          return BusLinkTile(
            icon: LucideIcons.clock,
            title: context.tr(en: 'Early dismissals', ar: 'الانصراف المبكر'),
            subtitle: waiting > 0
                ? context.tr(en: '$waiting waiting for you', ar: '$waiting بانتظارك')
                : context.tr(en: 'Children the nurse sends home by bus', ar: 'أطفال ترسلهم الممرضة إلى البيت بالحافلة'),
            badge: waiting,
            onTap: () async {
              await context.push('/bus/early-dismissal');
              if (context.mounted) context.read<LoadCubit<List<EarlyDismissal>>>().load(silent: true);
            },
          );
        },
      ),
    );
  }
}

class _NotificationBell extends StatelessWidget {
  const _NotificationBell();

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LoadCubit<int>(() => sl<NotificationRepository>().unreadCount()),
      child: BlocBuilder<LoadCubit<int>, DataState<int>>(
        builder: (context, state) {
          final count = state is DataLoaded<int> ? state.data : 0;
          return IconButton(
            iconSize: 26,
            tooltip: context.tr(en: 'Notifications', ar: 'الإشعارات'),
            onPressed: () async {
              await context.push('/bus/notifications');
              if (context.mounted) context.read<LoadCubit<int>>().load(silent: true);
            },
            icon: Badge(
              isLabelVisible: count > 0,
              label: Text('$count'),
              child: const Icon(LucideIcons.bell),
            ),
          );
        },
      ),
    );
  }
}
