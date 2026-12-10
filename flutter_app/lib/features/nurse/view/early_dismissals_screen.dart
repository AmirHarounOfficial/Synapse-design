import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/early_dismissal.dart';
import '../../../data/repositories/care_repository.dart';
import '../widgets/early_dismissal_sheet.dart';
import '../widgets/nurse_ui.dart';
import '../widgets/student_picker.dart';

/// Today's early dismissals with Complete / Cancel.
class EarlyDismissalsScreen extends StatefulWidget {
  const EarlyDismissalsScreen({super.key});

  @override
  State<EarlyDismissalsScreen> createState() => _EarlyDismissalsScreenState();
}

class _EarlyDismissalsScreenState extends State<EarlyDismissalsScreen> {
  final _repo = sl<CareRepository>();
  List<EarlyDismissal>? _items;
  String? _error;
  int? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _items = null;
    });
    try {
      final page = await _repo.earlyDismissals(date: nurseToday());
      if (mounted) setState(() => _items = page.items);
    } catch (e) {
      if (mounted) setState(() => _error = CareRepository.messageFor(e));
    }
  }

  Future<void> _act(EarlyDismissal d, bool complete) async {
    if (!complete) {
      final ok = await nurseConfirm(
        context,
        title: context.tr(en: 'Cancel early dismissal?', ar: 'إلغاء الانصراف المبكر؟'),
        message: context.tr(en: 'The student stays at school. The parents are told.', ar: 'يبقى الطالب في المدرسة. سيتم إبلاغ ولي الأمر.'),
        confirmColor: SchooKeepColors.error,
      );
      if (!ok || !mounted) return;
    }
    setState(() => _busyId = d.id);
    try {
      complete ? await _repo.completeDismissal(d.id) : await _repo.cancelDismissal(d.id);
      if (!mounted) return;
      nurseSnack(context, complete ? context.tr(en: 'Marked as left school.', ar: 'تم تسجيل مغادرة الطالب.') : context.tr(en: 'Cancelled.', ar: 'تم الإلغاء.'));
      await _load();
    } catch (e) {
      if (mounted) nurseSnack(context, CareRepository.messageFor(e), error: true);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _new() async {
    final s = await pickStudent(context);
    if (s == null || !mounted) return;
    if (await showEarlyDismissalSheet(context, s)) {
      if (!mounted) return;
      nurseSnack(context, context.tr(en: 'Early dismissal sent. The parents are notified.', ar: 'تم إرسال الانصراف المبكر وإشعار ولي الأمر.'));
      _load();
    }
  }

  String _method(EarlyDismissal d) => switch (d.pickupMethod) {
        'bus' => context.tr(en: 'Bus${d.busRouteName == null ? '' : ' · ${d.busRouteName}'}', ar: 'الحافلة${d.busRouteName == null ? '' : ' · ${d.busRouteName}'}'),
        'authorized_person' => context.tr(en: 'Authorised person', ar: 'شخص مفوض'),
        _ => context.tr(en: 'Parent', ar: 'ولي الأمر'),
      };

  ({String label, Color color}) _status(EarlyDismissal d) => switch (d.status) {
        'acknowledged' => (label: context.tr(en: 'Parent informed', ar: 'اطلع ولي الأمر'), color: SchooKeepColors.secondary),
        'completed' => (label: context.tr(en: 'Left school', ar: 'غادر المدرسة'), color: SchooKeepColors.accent),
        'cancelled' => (label: context.tr(en: 'Cancelled', ar: 'ملغى'), color: SchooKeepColors.textSecondary),
        _ => (label: context.tr(en: 'Waiting', ar: 'بالانتظار'), color: SchooKeepColors.warning),
      };

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return SchooKeepScaffold(
      roleContext: 'nurse',
      title: context.tr(en: 'Early dismissals today', ar: 'الانصراف المبكر اليوم'),
      onBack: () => context.safeBack('/nurse/students'),
      bottomBar: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SchooKeepButton(label: context.tr(en: 'Send a student home', ar: 'صرف طالب مبكراً'), icon: LucideIcons.doorOpen, onPressed: _new),
      ),
      body: _error != null
          ? NurseError(message: _error!, onRetry: _load)
          : items == null
              ? const NurseLoading()
              : Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (items.isEmpty)
                        NurseEmpty(message: context.tr(en: 'No early dismissals today.', ar: 'لا يوجد انصراف مبكر اليوم.'), icon: LucideIcons.doorOpen),
                      for (final d in items) _tile(d),
                    ],
                  ),
                ),
    );
  }

  Widget _tile(EarlyDismissal d) {
    final st = _status(d);
    return SchooKeepCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => context.push('/nurse/students/${d.studentId}'),
                  child: Text(nurseName(context, d.studentName, d.studentNameAr),
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
              NurseChip(st.label, color: st.color),
            ],
          ),
          const SizedBox(height: 4),
          Text('${nurseTime(d.dismissAt)} · ${_method(d)}', style: const TextStyle(fontSize: 13, color: SchooKeepColors.textSecondary)),
          Text(d.reason, style: const TextStyle(fontSize: 13)),
          if (d.parentAcknowledgedAt != null || d.driverAcknowledgedAt != null)
            Text(
              [
                if (d.parentAcknowledgedAt != null) context.tr(en: 'Parent saw it ${nurseTime(d.parentAcknowledgedAt)}', ar: 'اطلع ولي الأمر ${nurseTime(d.parentAcknowledgedAt)}'),
                if (d.driverAcknowledgedAt != null) context.tr(en: 'Driver saw it ${nurseTime(d.driverAcknowledgedAt)}', ar: 'اطلع السائق ${nurseTime(d.driverAcknowledgedAt)}'),
              ].join(' · '),
              style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
            ),
          if (d.isOpen) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: _busyId == null ? () => _act(d, true) : null,
                    child: Text(context.tr(en: 'Complete', ar: 'تمت المغادرة')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busyId == null ? () => _act(d, false) : null,
                    child: Text(context.tr(en: 'Cancel', ar: 'إلغاء')),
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
