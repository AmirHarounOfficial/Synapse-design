import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/data_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/bus_route.dart';
import '../../../data/models/pickup.dart';
import '../../../data/models/student.dart';
import '../cubit/bus_day_cubit.dart';
import '../widgets/bus_widgets.dart';

/// Afternoon hand-over at the stops. Every hand-over is by the authorised
/// person's QR code, or recorded as "nobody came" (the child stays on the bus).
class BusHandoverScreen extends StatefulWidget {
  const BusHandoverScreen({super.key});

  @override
  State<BusHandoverScreen> createState() => _BusHandoverScreenState();
}

class _BusHandoverScreenState extends State<BusHandoverScreen> {
  final Set<int> _busy = {};

  BusDayCubit get _cubit => context.read<BusDayCubit>();

  Future<void> _scan(BusRoute route, Student? student) async {
    await context.push('/bus/handover/scan', extra: {
      'routeId': route.id,
      'stopName': ?student?.stopName,
      'studentId': ?student?.id,
      'studentName': ?(student == null ? null : studentName(context, student)),
    });
    if (mounted) await _cubit.load(silent: true);
  }

  Future<void> _noShow(BusRoute route, Student s) async {
    final name = studentName(context, s);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(LucideIcons.userX, size: 36, color: SchooKeepColors.warning),
        title: Text(context.tr(en: 'Nobody came for $name?', ar: 'لم يحضر أحد لاستلام $name؟')),
        content: Text(context.tr(
          en: '$name stays on the bus. The school nurse and the parents are told at once.',
          ar: 'سيبقى $name في الحافلة. تُبلَّغ ممرضة المدرسة وأولياء الأمور فوراً.',
        )),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(context.tr(en: 'Cancel', ar: 'إلغاء'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: SchooKeepColors.warning, minimumSize: const Size(120, 48)),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(context.tr(en: 'Record no-show', ar: 'تسجيل عدم الحضور')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy.add(s.id));
    final error = await _cubit.noShow(routeId: route.id, student: s);
    if (!mounted) return;
    setState(() => _busy.remove(s.id));
    showBusSnack(
      context,
      error ??
          context.trRead(
            en: 'Recorded. $name stays on the bus; the nurse and the parents were told.',
            ar: 'تم التسجيل. يبقى $name في الحافلة، وأُبلغت الممرضة وأولياء الأمور.',
          ),
      error: error != null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SchooKeepScaffold(
      showAiButton: false,
      scrollable: false,
      appBar: SchooKeepAppBar(title: context.tr(en: 'Hand-over at the stop', ar: 'التسليم عند الموقف')),
      body: BlocBuilder<BusDayCubit, DataState<BusDay>>(
        builder: (context, state) => RefreshIndicator(
          onRefresh: () => _cubit.load(silent: true),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              BusDataView<BusDay>(state: state, onRetry: _cubit.load, builder: (day) => _content(context, day)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, BusDay day) {
    final route = day.current;
    if (route == null) {
      return BusEmptyView(
        icon: LucideIcons.bus,
        text: context.tr(en: 'No route is assigned to you yet.', ar: 'لم يُسند إليك أي مسار بعد.'),
      );
    }
    if (route.period != 'afternoon') {
      return Column(
        children: [
          RouteSwitcher(day: day),
          BusEmptyView(
            icon: LucideIcons.qrCode,
            text: context.tr(
              en: 'Hand-over at the stop is for the afternoon route. Choose your afternoon route above.',
              ar: 'التسليم عند الموقف خاص بالمسار المسائي. اختر مسارك المسائي في الأعلى.',
            ),
          ),
        ],
      );
    }

    final riders = day.riders;
    final toHandOver = riders.where((s) => day.statusOf(s.id) == RiderStatus.onBoard).toList();
    final handedOver = riders.where((s) => day.statusOf(s.id) == RiderStatus.droppedOff).toList();
    final notOnBus = riders.where((s) {
      final st = day.statusOf(s.id);
      return st == RiderStatus.absent || st == RiderStatus.waiting;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RouteSwitcher(day: day),
        Text('${route.name}${route.busNumber != null ? ' · ${route.busNumber}' : ''}',
            style: const TextStyle(fontSize: 15, color: SchooKeepColors.textSecondary)),
        const SizedBox(height: 12),
        SchooKeepButton(
          label: context.tr(en: 'Scan QR code', ar: 'مسح رمز QR'),
          icon: LucideIcons.scanLine,
          height: 64,
          onPressed: () => _scan(route, null),
        ),
        const SizedBox(height: 8),
        Text(
          context.tr(
            en: 'Ask the person collecting the child to show their QR code from the SchooKeep app. Release the child only after the app confirms.',
            ar: 'اطلب من الشخص المستلم إظهار رمز QR من تطبيق SchooKeep. لا تسلّم الطفل إلا بعد تأكيد التطبيق.',
          ),
          style: const TextStyle(fontSize: 14, color: SchooKeepColors.textSecondary),
        ),
        const SizedBox(height: 12),
        BusSectionTitle(context.tr(en: 'To hand over (${toHandOver.length})', ar: 'بانتظار التسليم (${toHandOver.length})')),
        if (toHandOver.isEmpty)
          BusEmptyView(
            icon: LucideIcons.checkCircle,
            text: riders.isEmpty
                ? context.tr(en: 'No children are on this route yet.', ar: 'لا يوجد أطفال على هذا المسار بعد.')
                : context.tr(
                    en: 'No child is recorded on the bus. Mark the children who got on at school in the Route tab.',
                    ar: 'لا يوجد طفل مسجّل في الحافلة. سجّل من صعد في المدرسة من تبويب المسار.',
                  ),
          )
        else
          for (final s in toHandOver)
            _HandoverCard(
              student: s,
              lastPickup: day.lastPickupFor(s.id),
              busy: _busy.contains(s.id),
              onScan: () => _scan(route, s),
              onNoShow: () => _noShow(route, s),
            ),
        if (handedOver.isNotEmpty) ...[
          BusSectionTitle(context.tr(en: 'Handed over (${handedOver.length})', ar: 'تم التسليم (${handedOver.length})')),
          for (final s in handedOver) _DoneTile(student: s, pickup: day.lastPickupFor(s.id), route: route),
        ],
        if (notOnBus.isNotEmpty) ...[
          BusSectionTitle(context.tr(en: 'Not on the bus (${notOnBus.length})', ar: 'ليسوا في الحافلة (${notOnBus.length})')),
          for (final s in notOnBus)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '${studentName(context, s)} · ${riderStatusStyle(context, day.statusOf(s.id)).$1}',
                style: const TextStyle(fontSize: 15, color: SchooKeepColors.textSecondary),
              ),
            ),
        ],
      ],
    );
  }
}

class _HandoverCard extends StatelessWidget {
  const _HandoverCard({
    required this.student,
    required this.lastPickup,
    required this.busy,
    required this.onScan,
    required this.onNoShow,
  });

  final Student student;
  final Pickup? lastPickup;
  final bool busy;
  final VoidCallback onScan;
  final VoidCallback onNoShow;

  @override
  Widget build(BuildContext context) {
    final p = lastPickup;
    final note = switch (p?.status) {
      'no_show' => context.tr(
          en: 'Nobody came at ${fmtTime(parseTime(p!.createdAt))}. Stays on the bus.',
          ar: 'لم يحضر أحد الساعة ${fmtTime(parseTime(p.createdAt))}. يبقى في الحافلة.'),
      'denied' => context.tr(
          en: 'Hand-over refused: ${p!.notes ?? ''}',
          ar: 'رُفض التسليم: ${p.notes ?? ''}'),
      _ => null,
    };
    return SchooKeepCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PersonAvatar(photoUrl: student.photoUrl, initials: student.initials),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(studentName(context, student), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                    Text(
                      [
                        if (student.stopName != null) student.stopName!,
                        if (student.classLabel.isNotEmpty) context.tr(en: 'Class ${student.classLabel}', ar: 'الصف ${student.classLabel}'),
                      ].join(' · '),
                      style: const TextStyle(fontSize: 14, color: SchooKeepColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (note != null) ...[
            const SizedBox(height: 8),
            Text(note, style: const TextStyle(fontSize: 14, color: SchooKeepColors.amberText, fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: 12),
          if (busy)
            const SizedBox(height: 56, child: Center(child: CircularProgressIndicator()))
          else
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: SchooKeepButton(
                    label: context.tr(en: 'Scan QR', ar: 'مسح QR'),
                    icon: LucideIcons.scanLine,
                    height: 56,
                    onPressed: onScan,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: SchooKeepButton(
                    label: context.tr(en: 'Nobody came', ar: 'لم يحضر أحد'),
                    variant: SchooKeepButtonVariant.outline,
                    height: 56,
                    onPressed: onNoShow,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DoneTile extends StatelessWidget {
  const _DoneTile({required this.student, required this.pickup, required this.route});

  final Student student;
  final Pickup? pickup;
  final BusRoute route;

  @override
  Widget build(BuildContext context) {
    final person = pickup?.authorizedPerson;
    final time = parseTime(pickup?.releasedAt) ?? parseTime(route.lastEventFor(student.id)?.occurredAt);
    return SchooKeepCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          const Icon(LucideIcons.checkCircle2, color: SchooKeepColors.accent, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(studentName(context, student), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                if (person != null)
                  Text(
                    context.tr(
                      en: 'To ${person.name} (${relationshipLabel(context, person.relationship)})',
                      ar: 'إلى ${person.name} (${relationshipLabel(context, person.relationship)})',
                    ),
                    style: const TextStyle(fontSize: 14, color: SchooKeepColors.textSecondary),
                  ),
              ],
            ),
          ),
          Text(fmtTime(time), style: const TextStyle(fontSize: 14, color: SchooKeepColors.textSecondary)),
        ],
      ),
    );
  }
}
