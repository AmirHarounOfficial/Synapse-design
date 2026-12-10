import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/staff.dart';
import '../../../../data/repositories/bus_repository.dart';
import '../../../../data/repositories/staff_repository.dart';
import '../widgets/school_widgets.dart';
import 'bus_routes_screen.dart';

/// `/nurse/school/bus-routes/new` and `/nurse/school/bus-routes/:id/edit`.
/// Pops `true` when saved or deleted, or the new route's id when created.
class SchoolBusRouteFormScreen extends StatefulWidget {
  const SchoolBusRouteFormScreen({super.key, this.routeId});

  final int? routeId;

  @override
  State<SchoolBusRouteFormScreen> createState() => _SchoolBusRouteFormScreenState();
}

class _SchoolBusRouteFormScreenState extends State<SchoolBusRouteFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _bus = TextEditingController();
  String _period = 'morning';
  int? _driverId;
  List<Staff> _drivers = const [];
  bool _loading = true;
  String? _loadError;
  bool _saving = false;

  bool get _editing => widget.routeId != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _bus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final drivers = (await sl<StaffRepository>().list(role: 'bus_driver')).items.where((s) => s.isActive).toList();
      if (_editing) {
        final r = await sl<BusRepository>().show(widget.routeId!);
        _name.text = r.name;
        _bus.text = r.busNumber ?? '';
        _period = r.period == 'afternoon' ? 'afternoon' : 'morning';
        _driverId = r.driverId;
      }
      if (!mounted) return;
      setState(() {
        _drivers = drivers;
        if (_driverId != null && !drivers.any((d) => d.id == _driverId)) _driverId = null;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = BusRepository.messageFor(e);
        });
      }
    }
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final repo = sl<BusRepository>();
    try {
      if (_editing) {
        await repo.update(widget.routeId!, {
          'name': _name.text.trim(),
          'bus_number': _bus.text.trim().isEmpty ? null : _bus.text.trim(),
          'period': _period,
          'driver_id': _driverId,
        });
        if (!mounted) return;
        showSnack(context, context.trRead(en: 'Route saved', ar: 'تم حفظ الخط'));
        context.pop(true);
      } else {
        final r = await repo.create(
          name: _name.text.trim(),
          busNumber: _bus.text.trim().isEmpty ? null : _bus.text.trim(),
          period: _period,
          driverId: _driverId,
        );
        if (!mounted) return;
        showSnack(context, context.trRead(en: 'Route created. Now add the riders.', ar: 'تم إنشاء الخط. أضف الركّاب الآن.'));
        // The list opens the riders of the new route next.
        context.pop(r.id);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, BusRepository.messageFor(e), error: true);
      }
    }
  }

  Future<void> _delete() async {
    final ok = await confirmAction(
      context,
      title: context.trRead(en: 'Delete route?', ar: 'حذف الخط؟'),
      message: context.trRead(
        en: 'The route and its list of riders will be removed. Parents will no longer see it.',
        ar: 'سيُحذف الخط وقائمة ركّابه، ولن يراه أولياء الأمور بعد الآن.',
      ),
      confirmLabel: context.trRead(en: 'Delete', ar: 'حذف'),
      danger: true,
    );
    if (!ok || !mounted) return;
    try {
      await sl<BusRepository>().delete(widget.routeId!);
      if (!mounted) return;
      showSnack(context, context.trRead(en: 'Route deleted', ar: 'تم حذف الخط'));
      context.pop(true);
    } catch (e) {
      if (mounted) showSnack(context, BusRepository.messageFor(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _editing ? context.tr(en: 'Edit route', ar: 'تعديل الخط') : context.tr(en: 'New route', ar: 'خط جديد');
    if (_loading) return SchoolPage(title: title, body: const LoadingBox());
    if (_loadError != null) return SchoolPage(title: title, body: ErrorBox(message: _loadError!, onRetry: _load));

    return SchoolPage(
      title: title,
      actions: [
        if (_editing) BarAction(icon: LucideIcons.trash2, tooltip: context.tr(en: 'Delete', ar: 'حذف'), onPressed: _saving ? null : _delete),
      ],
      bottomBar: BottomAction(label: context.tr(en: 'Save', ar: 'حفظ'), icon: LucideIcons.check, busy: _saving, onPressed: _save),
      body: Form(
        key: _form,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LabeledField(
                label: context.tr(en: 'Route name', ar: 'اسم الخط'),
                controller: _name,
                hint: context.tr(en: 'For example: Route 3 (neighbourhood)', ar: 'مثال: الخط 3 (اسم الحي)'),
                validator: (v) => (v == null || v.trim().isEmpty) ? context.trRead(en: 'Enter a name', ar: 'أدخل الاسم') : null,
              ),
              LabeledField(
                label: context.tr(en: 'Bus number', ar: 'رقم الحافلة'),
                controller: _bus,
                textDirection: TextDirection.ltr,
              ),
              Text(context.tr(en: 'Trip', ar: 'الرحلة'),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: SchooKeepColors.textPrimary)),
              const SizedBox(height: 8),
              ChoiceRow<String>(
                options: [('morning', periodLabel(context, 'morning')), ('afternoon', periodLabel(context, 'afternoon'))],
                selected: _period,
                onSelected: (v) => setState(() => _period = v),
              ),
              const SizedBox(height: 16),
              LabeledDropdown<int?>(
                label: context.tr(en: 'Driver', ar: 'السائق'),
                value: _driverId,
                items: [
                  DropdownMenuItem<int?>(value: null, child: Text(context.tr(en: 'No driver yet', ar: 'بلا سائق حالياً'))),
                  for (final d in _drivers) DropdownMenuItem<int?>(value: d.id, child: Text(d.name)),
                ],
                onChanged: (v) => setState(() => _driverId = v),
              ),
              if (_drivers.isEmpty)
                Text(
                  context.tr(
                    en: 'There are no active bus drivers. Add one under Staff.',
                    ar: 'لا يوجد سائقو حافلات فعّالون. أضف سائقاً من قسم الموظفين.',
                  ),
                  style: const TextStyle(fontSize: 12, color: SchooKeepColors.warning),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
