import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/bus_route.dart';
import '../../../data/models/student.dart';
import '../../../data/repositories/bus_repository.dart';
import '../../../data/repositories/care_repository.dart';
import 'nurse_ui.dart';

/// Sends a student home early ([CareRepository.dismissEarly]). The server
/// tells the parents, and the driver when the child goes home by bus.
/// Returns true when the dismissal was created.
Future<bool> showEarlyDismissalSheet(BuildContext context, Student student, {String? reason}) async {
  final created = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: SchooKeepColors.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (_) => _EarlyDismissalSheet(student: student, reason: reason),
  );
  return created ?? false;
}

class _EarlyDismissalSheet extends StatefulWidget {
  const _EarlyDismissalSheet({required this.student, this.reason});

  final Student student;
  final String? reason;

  @override
  State<_EarlyDismissalSheet> createState() => _EarlyDismissalSheetState();
}

class _EarlyDismissalSheetState extends State<_EarlyDismissalSheet> {
  late final TextEditingController _reason = TextEditingController(text: widget.reason ?? '');
  String _method = 'parent';
  TimeOfDay _time = TimeOfDay.fromDateTime(DateTime.now().add(const Duration(minutes: 30)));
  List<BusRoute>? _routes; // the routes this student rides
  String? _routesError;
  int? _routeId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadRoutes();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _loadRoutes() async {
    try {
      final repo = sl<BusRepository>();
      final all = (await repo.list()).items;
      final mine = <BusRoute>[];
      for (final r in all) {
        final full = await repo.show(r.id);
        if (full.students.any((s) => s.id == widget.student.id)) mine.add(full);
      }
      if (!mounted) return;
      setState(() {
        _routes = mine;
        _routeId = mine.isEmpty ? null : mine.first.id;
      });
    } catch (e) {
      if (mounted) setState(() => _routesError = BusRepository.messageFor(e));
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final now = DateTime.now();
    try {
      await sl<CareRepository>().dismissEarly(
        studentId: widget.student.id,
        reason: _reason.text.trim(),
        dismissAt: DateTime(now.year, now.month, now.day, _time.hour, _time.minute),
        pickupMethod: _method,
        busRouteId: _method == 'bus' ? _routeId : null,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      nurseSnack(context, CareRepository.messageFor(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.student;
    final canSave = !_saving && _reason.text.trim().isNotEmpty && (_method != 'bus' || _routeId != null);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.tr(en: 'Send home early', ar: 'انصراف مبكر'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            Text(nurseName(context, s.name, s.nameAr), style: const TextStyle(color: SchooKeepColors.textSecondary)),
            const SizedBox(height: 12),
            TextField(
              controller: _reason,
              maxLines: 2,
              onChanged: (_) => setState(() {}),
              decoration: nurseInput(context.tr(en: 'Reason (sent to the parent)', ar: 'السبب (يُرسل إلى ولي الأمر)')),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(LucideIcons.clock, size: 16),
              label: Text(context.tr(en: 'Leaves at ${_time.format(context)}', ar: 'يغادر الساعة ${_time.format(context)}')),
              onPressed: () async {
                final t = await showTimePicker(context: context, initialTime: _time);
                if (t != null) setState(() => _time = t);
              },
            ),
            const SizedBox(height: 12),
            Text(context.tr(en: 'Who takes the student home', ar: 'من يأخذ الطالب إلى المنزل'),
                style: const TextStyle(fontWeight: FontWeight.w600)),
            RadioGroup<String>(
              groupValue: _method,
              onChanged: (v) => setState(() => _method = v ?? 'parent'),
              child: Column(
                children: [
                  RadioListTile<String>(
                    value: 'parent',
                    contentPadding: EdgeInsets.zero,
                    title: Text(context.tr(en: 'A parent collects at the gate', ar: 'ولي الأمر يستلمه من البوابة')),
                  ),
                  RadioListTile<String>(
                    value: 'authorized_person',
                    contentPadding: EdgeInsets.zero,
                    title: Text(context.tr(en: 'An authorised person (QR code)', ar: 'شخص مفوض (رمز QR)')),
                  ),
                  RadioListTile<String>(
                    value: 'bus',
                    contentPadding: EdgeInsets.zero,
                    title: Text(context.tr(en: 'School bus', ar: 'حافلة المدرسة')),
                  ),
                ],
              ),
            ),
            if (_method == 'bus') ...[
              if (_routesError != null)
                NurseBanner(text: _routesError!, color: SchooKeepColors.error)
              else if (_routes == null)
                const LinearProgressIndicator()
              else if (_routes!.isEmpty)
                NurseBanner(
                  color: SchooKeepColors.warning,
                  text: context.tr(en: 'This student is not on any bus route.', ar: 'هذا الطالب غير مسجل في أي مسار حافلة.'),
                )
              else
                DropdownButtonFormField<int>(
                  initialValue: _routeId,
                  decoration: nurseInput(context.tr(en: 'Bus route', ar: 'مسار الحافلة')),
                  items: [
                    for (final r in _routes!)
                      DropdownMenuItem(value: r.id, child: Text('${r.name}${r.busNumber == null ? '' : ' · ${r.busNumber}'}')),
                  ],
                  onChanged: (v) => setState(() => _routeId = v),
                ),
            ],
            const SizedBox(height: 12),
            NurseBanner(
              text: context.tr(
                en: 'The parents are notified by the server, and the driver too when the student goes by bus.',
                ar: 'يُرسل الخادم إشعاراً إلى ولي الأمر، وإلى السائق أيضاً إذا عاد الطالب بالحافلة.',
              ),
            ),
            const SizedBox(height: 12),
            SchooKeepButton(
              label: context.tr(en: 'Send home', ar: 'تأكيد الانصراف'),
              icon: LucideIcons.doorOpen,
              onPressed: canSave ? _save : null,
            ),
          ],
        ),
      ),
    );
  }
}
