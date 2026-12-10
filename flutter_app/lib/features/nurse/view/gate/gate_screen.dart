import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/router/safe_back.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/models/pickup.dart';
import '../../../../data/repositories/pickup_repository.dart';
import '../../widgets/nurse_ui.dart';

/// Colour and label of a pickup's status.
({String label, Color color}) pickupStatus(BuildContext context, Pickup p) => switch (p.status) {
      'released' => (label: context.tr(en: 'Released', ar: 'تم التسليم'), color: SchooKeepColors.accent),
      'denied' => (label: context.tr(en: 'Refused', ar: 'مرفوض'), color: SchooKeepColors.error),
      'verified' => (label: context.tr(en: 'Checked, not released', ar: 'تم التحقق، لم يُسلَّم'), color: SchooKeepColors.warning),
      'no_show' => (label: context.tr(en: 'Nobody came', ar: 'لم يحضر أحد'), color: SchooKeepColors.textSecondary),
      _ => (label: context.tr(en: 'Pending', ar: 'قيد الانتظار'), color: SchooKeepColors.warning),
    };

/// School gate: scan the authorised person's QR, release by hand, and today's history.
class GateScreen extends StatefulWidget {
  const GateScreen({super.key});

  @override
  State<GateScreen> createState() => _GateScreenState();
}

class _GateScreenState extends State<GateScreen> {
  List<Pickup>? _items;
  String? _error;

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
      final page = await sl<PickupRepository>().list(location: 'gate', date: nurseToday());
      if (mounted) setState(() => _items = page.items);
    } catch (e) {
      if (mounted) setState(() => _error = PickupRepository.messageFor(e));
    }
  }

  Future<void> _open(String path) async {
    await context.push(path);
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return SchooKeepScaffold(
      roleContext: 'nurse',
      title: context.tr(en: 'School gate', ar: 'بوابة المدرسة'),
      onBack: () => context.safeBack('/nurse/dashboard'),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SchooKeepButton(
              label: context.tr(en: 'Scan QR code', ar: 'مسح رمز QR'),
              icon: LucideIcons.scanLine,
              onPressed: () => _open('/nurse/gate/scan'),
            ),
            const SizedBox(height: 8),
            SchooKeepButton(
              label: context.tr(en: 'Release without QR', ar: 'تسليم بدون رمز QR'),
              icon: LucideIcons.keyboard,
              variant: SchooKeepButtonVariant.outline,
              onPressed: () => _open('/nurse/gate/manual'),
            ),
            const SizedBox(height: 8),
            NurseBanner(
              text: context.tr(
                en: 'Only people the parents added in their app can collect a child. The parents are told about every release or refusal.',
                ar: 'لا يستلم الطفل إلا من أضافهم أولياء الأمور في تطبيقهم. يُبلَّغ ولي الأمر بكل تسليم أو رفض.',
              ),
            ),
            NurseSectionTitle(
              context.tr(en: 'Today at the gate', ar: 'اليوم عند البوابة'),
              count: items?.length,
              trailing: IconButton(icon: const Icon(LucideIcons.refreshCw, size: 18), onPressed: _load),
            ),
            if (_error != null)
              NurseError(message: _error!, onRetry: _load)
            else if (items == null)
              const NurseLoading()
            else if (items.isEmpty)
              NurseEmpty(message: context.tr(en: 'No pickups at the gate today.', ar: 'لا يوجد استلام عند البوابة اليوم.'), icon: LucideIcons.doorOpen)
            else
              for (final p in items) _tile(p),
          ],
        ),
      ),
    );
  }

  Widget _tile(Pickup p) {
    final st = pickupStatus(context, p);
    final s = p.student;
    final who = p.authorizedPerson?.name;
    return NurseTile(
      leading: Icon(p.isQr ? LucideIcons.qrCode : LucideIcons.keyboard, color: st.color),
      title: s == null ? '#${p.studentId}' : nurseName(context, s.name, s.nameAr),
      subtitle: [
        nurseTime(nurseParse(p.releasedAt ?? p.createdAt)),
        ?who,
        if ((p.notes ?? '').isNotEmpty) p.notes!,
        if (p.handlerName != null) p.handlerName!,
      ].join(' · '),
      trailing: NurseChip(st.label, color: st.color),
      onTap: p.isVerified ? () => _open('/nurse/gate/pickup/${p.id}') : null,
    );
  }
}
