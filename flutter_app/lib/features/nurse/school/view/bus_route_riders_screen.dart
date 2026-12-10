import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/models/bus_route.dart';
import '../../../../data/repositories/bus_repository.dart';
import '../widgets/school_widgets.dart';
import '../widgets/student_picker.dart';
import 'bus_routes_screen.dart';

class _Rider {
  _Rider({required this.studentId, required this.name, this.grade, String? stop, int? order})
      : stop = TextEditingController(text: stop ?? ''),
        order = TextEditingController(text: order?.toString() ?? '');

  final int studentId;
  final String name;
  final String? grade;
  final TextEditingController stop;
  final TextEditingController order;

  void dispose() {
    stop.dispose();
    order.dispose();
  }
}

/// `/nurse/school/bus-routes/:id/riders`: who rides the route and where they
/// get on or off. Pops `true` when saved.
class SchoolBusRouteRidersScreen extends StatefulWidget {
  const SchoolBusRouteRidersScreen({super.key, required this.routeId});

  final int routeId;

  @override
  State<SchoolBusRouteRidersScreen> createState() => _SchoolBusRouteRidersScreenState();
}

class _SchoolBusRouteRidersScreenState extends State<SchoolBusRouteRidersScreen> {
  BusRoute? _route;
  final List<_Rider> _riders = [];
  bool _loading = true;
  String? _error;
  bool _saving = false;
  bool _dirty = false;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final r in _riders) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final route = await sl<BusRepository>().show(widget.routeId);
      if (!mounted) return;
      final students = [...route.students]..sort((a, b) => (a.stopOrder ?? 999).compareTo(b.stopOrder ?? 999));
      for (final r in _riders) {
        r.dispose();
      }
      _riders
        ..clear()
        ..addAll(students.map((s) => _Rider(studentId: s.id, name: s.name, grade: s.grade, stop: s.stopName, order: s.stopOrder)));
      setState(() {
        _route = route;
        _loading = false;
        _dirty = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = BusRepository.messageFor(e);
        });
      }
    }
  }

  Future<void> _add() async {
    final s = await pickStudent(context, exclude: _riders.map((r) => r.studentId).toSet());
    if (s == null || !mounted) return;
    final lastOrder = _riders.map((r) => int.tryParse(r.order.text) ?? 0).fold<int>(0, (a, b) => a > b ? a : b);
    setState(() {
      _riders.add(_Rider(studentId: s.id, name: s.name, grade: s.grade, order: lastOrder + 1));
      _dirty = true;
    });
  }

  void _remove(_Rider r) {
    setState(() {
      _riders.remove(r);
      _dirty = true;
    });
    r.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final route = await sl<BusRepository>().setStudents(widget.routeId, [
        for (final r in _riders)
          {
            'student_id': r.studentId,
            'stop_name': r.stop.text.trim().isEmpty ? null : r.stop.text.trim(),
            'stop_order': int.tryParse(r.order.text.trim()),
          },
      ]);
      if (!mounted) return;
      _saved = true;
      showSnack(context, context.trRead(en: 'Riders saved', ar: 'تم حفظ الركّاب'));
      setState(() {
        _route = route;
        _saving = false;
        _dirty = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, BusRepository.messageFor(e), error: true);
      }
    }
  }

  Future<void> _back() async {
    if (_dirty) {
      final leave = await confirmAction(
        context,
        title: context.trRead(en: 'Leave without saving?', ar: 'المغادرة دون حفظ؟'),
        message: context.trRead(en: 'Your changes to the riders will be lost.', ar: 'ستضيع التعديلات على قائمة الركّاب.'),
        confirmLabel: context.trRead(en: 'Leave', ar: 'مغادرة'),
        danger: true,
      );
      if (!leave || !mounted) return;
    }
    context.pop(_saved);
  }

  @override
  Widget build(BuildContext context) {
    final title = context.tr(en: 'Riders and stops', ar: 'الركّاب والمحطات');
    if (_loading) return SchoolPage(title: title, onBack: () => context.pop(_saved), body: const LoadingBox());
    if (_error != null) {
      return SchoolPage(title: title, onBack: () => context.pop(_saved), body: ErrorBox(message: _error!, onRetry: _load));
    }
    final route = _route!;

    return SchoolPage(
      title: title,
      onBack: _back,
      actions: [
        BarAction(icon: LucideIcons.userPlus, tooltip: context.tr(en: 'Add rider', ar: 'إضافة راكب'), onPressed: _add),
      ],
      bottomBar: BottomAction(
        label: context.tr(en: 'Save riders', ar: 'حفظ الركّاب'),
        icon: LucideIcons.check,
        busy: _saving,
        onPressed: _dirty ? _save : null,
      ),
      body: Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListCard(
              icon: LucideIcons.bus,
              iconColor: SchooKeepColors.warning,
              title: route.name,
              subtitle: [
                if (route.busNumber != null) context.tr(en: 'Bus ${route.busNumber}', ar: 'حافلة ${route.busNumber}'),
                periodLabel(context, route.period),
                route.driverName ?? context.tr(en: 'No driver', ar: 'بلا سائق'),
              ].join(' · '),
            ).withTopPadding(16),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(
                context.tr(
                  en: 'The driver sees the riders in stop order. Children on the same stop share the same number.',
                  ar: 'يرى السائق الركّاب حسب ترتيب المحطات. الأطفال في المحطة نفسها لهم الرقم نفسه.',
                ),
                style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
              ),
            ),
            if (_riders.isEmpty)
              EmptyBox(
                icon: LucideIcons.users,
                title: context.tr(en: 'No riders yet', ar: 'لا يوجد ركّاب بعد'),
                action: SchooKeepButton(
                  label: context.tr(en: 'Add rider', ar: 'إضافة راكب'),
                  icon: LucideIcons.userPlus,
                  fullWidth: false,
                  height: 44,
                  onPressed: _add,
                ),
              ),
            for (final r in _riders)
              SchooKeepCard(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('${r.name} · ${gradeLabel(context, r.grade)}',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                        ),
                        IconButton(
                          icon: const Icon(LucideIcons.x, size: 18, color: SchooKeepColors.error),
                          tooltip: context.tr(en: 'Remove', ar: 'إزالة'),
                          onPressed: () => _remove(r),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller: r.stop,
                            onChanged: (_) => setState(() => _dirty = true),
                            decoration: fieldDecoration(context.tr(en: 'Stop name', ar: 'اسم المحطة'),
                                prefixIcon: const Icon(LucideIcons.mapPin, size: 16)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: r.order,
                            keyboardType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            onChanged: (_) => setState(() => _dirty = true),
                            decoration: fieldDecoration(context.tr(en: 'Order', ar: 'الترتيب')),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

extension on Widget {
  Widget withTopPadding(double top) => Padding(padding: EdgeInsets.only(top: top), child: this);
}
