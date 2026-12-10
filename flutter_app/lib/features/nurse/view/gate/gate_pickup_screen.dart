import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/router/safe_back.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/models/pickup.dart';
import '../../../../data/repositories/pickup_repository.dart';
import '../../widgets/nurse_ui.dart';
import 'gate_screen.dart';

/// After a QR scan: shows the authorised person and the child, then Release
/// or Refuse (with a reason). The parents are told either way.
class GatePickupScreen extends StatefulWidget {
  const GatePickupScreen({super.key, required this.id});

  final String id;

  @override
  State<GatePickupScreen> createState() => _GatePickupScreenState();
}

class _GatePickupScreenState extends State<GatePickupScreen> {
  final _repo = sl<PickupRepository>();
  Pickup? _pickup;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final p = await _repo.show(int.tryParse(widget.id) ?? 0);
      if (mounted) setState(() => _pickup = p);
    } catch (e) {
      if (mounted) setState(() => _error = PickupRepository.messageFor(e));
    }
  }

  Future<void> _release() async {
    setState(() => _busy = true);
    try {
      final p = await _repo.release(_pickup!.id);
      if (!mounted) return;
      setState(() => _pickup = p);
      nurseSnack(context, context.tr(en: 'Released. The parents are told.', ar: 'تم التسليم وإبلاغ ولي الأمر.'));
    } catch (e) {
      if (mounted) nurseSnack(context, PickupRepository.messageFor(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deny() async {
    final reason = await nursePromptText(
      context,
      title: context.tr(en: 'Refuse pickup', ar: 'رفض التسليم'),
      label: context.tr(en: 'Reason (sent to the parents)', ar: 'السبب (يُرسل إلى ولي الأمر)'),
      confirmColor: SchooKeepColors.error,
    );
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final p = await _repo.deny(_pickup!.id, reason);
      if (!mounted) return;
      setState(() => _pickup = p);
      nurseSnack(context, context.tr(en: 'Refused. The parents are told.', ar: 'تم الرفض وإبلاغ ولي الأمر.'));
    } catch (e) {
      if (mounted) nurseSnack(context, PickupRepository.messageFor(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _pickup;
    return SchooKeepScaffold(
      roleContext: 'nurse',
      showAiButton: false,
      title: context.tr(en: 'Check pickup', ar: 'التحقق من الاستلام'),
      onBack: () => context.safeBack('/nurse/gate'),
      body: _error != null
          ? NurseError(message: _error!, onRetry: _load)
          : p == null
              ? const NurseLoading()
              : Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _personCard(context, p),
                      const SizedBox(height: 12),
                      _childCard(context, p),
                      const SizedBox(height: 16),
                      if (p.isVerified || p.isPending) ...[
                        NurseBanner(
                          color: SchooKeepColors.warning,
                          icon: LucideIcons.contact,
                          text: context.tr(
                            en: 'Compare the person with the photo. If in doubt, check their ID or refuse.',
                            ar: 'قارني الشخص بالصورة. عند الشك، تحققي من هويته أو ارفضي التسليم.',
                          ),
                        ),
                        const SizedBox(height: 12),
                        SchooKeepButton(
                          label: context.tr(en: 'Release the child', ar: 'تسليم الطفل'),
                          icon: LucideIcons.userCheck,
                          onPressed: _busy ? null : _release,
                        ),
                        const SizedBox(height: 8),
                        SchooKeepButton(
                          label: context.tr(en: 'Refuse', ar: 'رفض'),
                          icon: LucideIcons.userX,
                          variant: SchooKeepButtonVariant.danger,
                          onPressed: _busy ? null : _deny,
                        ),
                      ] else ...[
                        Builder(builder: (context) {
                          final st = pickupStatus(context, p);
                          return NurseBanner(text: st.label, color: st.color, icon: p.isReleased ? LucideIcons.checkCircle : LucideIcons.xCircle);
                        }),
                        const SizedBox(height: 12),
                        SchooKeepButton(
                          label: context.tr(en: 'Back to the gate', ar: 'العودة إلى البوابة'),
                          variant: SchooKeepButtonVariant.outline,
                          onPressed: () => context.safeBack('/nurse/gate'),
                        ),
                      ],
                    ],
                  ),
                ),
    );
  }

  Widget _personCard(BuildContext context, Pickup p) {
    final a = p.authorizedPerson;
    return SchooKeepCard(
      child: Column(
        children: [
          Text(context.tr(en: 'Person collecting', ar: 'الشخص المستلِم'),
              style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary)),
          const SizedBox(height: 8),
          NurseAvatar(a?.initials ?? '?', size: 96, photoUrl: a?.photoUrl, color: SchooKeepColors.accent),
          const SizedBox(height: 8),
          Text(a?.name ?? context.tr(en: 'Unknown', ar: 'غير معروف'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          if (a?.relationship != null) Text(a!.relationship!, style: const TextStyle(color: SchooKeepColors.textSecondary)),
          if (a?.phone != null) Text(a!.phone!, style: const TextStyle(color: SchooKeepColors.textSecondary)),
          if (a != null && (a.photoUrl == null || a.photoUrl!.isEmpty))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: NurseChip(context.tr(en: 'No photo: check their ID', ar: 'لا توجد صورة: تحققي من الهوية'), color: SchooKeepColors.warning),
            ),
        ],
      ),
    );
  }

  Widget _childCard(BuildContext context, Pickup p) {
    final s = p.student;
    return SchooKeepCard(
      child: Row(
        children: [
          NurseAvatar(s?.initials ?? '?', size: 48, photoUrl: s?.photoUrl),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr(en: 'Child', ar: 'الطفل'), style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary)),
                Text(s == null ? '#${p.studentId}' : nurseName(context, s.name, s.nameAr),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                if (s != null && s.classLabel.isNotEmpty) Text(context.tr(en: 'Class ${s.classLabel}', ar: 'الصف ${s.classLabel}')),
                if (s != null && s.allergens.isNotEmpty)
                  Text(
                    context.tr(
                      en: 'Allergies: ${s.allergens.map((x) => x.allergen).join(', ')}',
                      ar: 'الحساسية: ${s.allergens.map((x) => x.allergenAr ?? x.allergen).join('، ')}',
                    ),
                    style: const TextStyle(fontSize: 12, color: SchooKeepColors.error),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
