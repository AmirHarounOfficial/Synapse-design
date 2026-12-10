import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/auth/session.dart';
import '../../../core/constants/jo_tokens.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/emergency_consent.dart';
import '../../../data/repositories/clinic_repository.dart';
import '../widgets/system_page.dart';

/// `/system/consent-pending`: emergency consents that are waiting for a
/// parent's answer. A parent answers here; the nurse sees which are still open.
class SysConsentPendingScreen extends StatefulWidget {
  const SysConsentPendingScreen({super.key});

  @override
  State<SysConsentPendingScreen> createState() => _SysConsentPendingScreenState();
}

class _SysConsentPendingScreenState extends State<SysConsentPendingScreen> {
  List<EmergencyConsent>? _items;
  String? _error;
  final Set<int> _busy = {};

  bool get _isParent => Session.user?.role == 'parent';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _items = null;
      _error = null;
    });
    try {
      final page = await sl<ClinicRepository>().listConsents(status: 'pending');
      if (mounted) setState(() => _items = page.items.where((c) => c.isPending).toList());
    } catch (e) {
      if (mounted) setState(() => _error = ClinicRepository.messageFor(e));
    }
  }

  Future<void> _respond(EmergencyConsent c, String status) async {
    final approve = status == 'approved';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(approve
            ? context.trRead(en: 'Give consent?', ar: 'منح الموافقة؟')
            : context.trRead(en: 'Decline?', ar: 'رفض الطلب؟')),
        content: Text(approve
            ? context.trRead(
                en: 'The school nurse may go ahead with the care described for ${c.studentName ?? 'your child'}.',
                ar: 'يمكن لممرض المدرسة المضي في الرعاية الموصوفة لـ ${c.studentName ?? 'طفلك'}.',
              )
            : context.trRead(
                en: 'The nurse will be told that you do not consent. In a life-threatening emergency the school still calls ${JoTokens.emergencyNumber}.',
                ar: 'سيُبلَّغ الممرض بعدم موافقتك. وفي الحالات المهددة للحياة تتصل المدرسة بـ ${JoTokens.emergencyNumber} في كل الأحوال.',
              )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(context.trRead(en: 'Cancel', ar: 'إلغاء'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              approve ? context.trRead(en: 'Give consent', ar: 'موافقة') : context.trRead(en: 'Decline', ar: 'رفض'),
              style: TextStyle(color: approve ? SchooKeepColors.primary : SchooKeepColors.error),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy.add(c.id));
    try {
      await sl<ClinicRepository>().respondConsent(c.id, status);
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
        content: Text(context.trRead(en: 'Your answer was sent to the nurse', ar: 'تم إرسال ردك إلى الممرض')),
      ));
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(ClinicRepository.messageFor(e)), backgroundColor: SchooKeepColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(c.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('dd/MM/yyyy HH:mm');
    final Widget body;
    if (_error != null) {
      body = SystemMessage(
        icon: LucideIcons.alertCircle,
        color: SchooKeepColors.error,
        title: context.tr(en: 'Could not load consents', ar: 'تعذّر تحميل طلبات الموافقة'),
        text: _error,
        onRetry: _load,
      );
    } else if (_items == null) {
      body = const SystemLoading();
    } else if (_items!.isEmpty) {
      body = SystemMessage(
        icon: LucideIcons.checkCircle2,
        color: SchooKeepColors.accent,
        title: context.tr(en: 'Nothing waiting', ar: 'لا شيء بانتظار الرد'),
        text: _isParent
            ? context.tr(en: 'There is no consent request for your children.', ar: 'لا توجد طلبات موافقة لأبنائك.')
            : context.tr(en: 'Every emergency consent has an answer.', ar: 'تمّ الرد على كل طلبات الموافقة الطارئة.'),
      );
    } else {
      body = Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _isParent
                  ? context.tr(
                      en: 'The school nurse needs your answer about your child\'s care.',
                      ar: 'يحتاج ممرض المدرسة إلى ردّك بشأن رعاية طفلك.',
                    )
                  : context.tr(en: 'Waiting for the parent\'s answer.', ar: 'بانتظار رد ولي الأمر.'),
              style: const TextStyle(fontSize: 13, color: SchooKeepColors.textSecondary),
            ),
            const SizedBox(height: 12),
            for (final c in _items!)
              SchooKeepCard(
                margin: const EdgeInsets.only(bottom: 12),
                color: SchooKeepColors.amberBg,
                borderColor: SchooKeepColors.warning.withAlpha(90),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      const Icon(LucideIcons.siren, size: 18, color: SchooKeepColors.warning),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(c.studentName ?? '—',
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: SchooKeepColors.amberText)),
                      ),
                      if (c.createdAt != null)
                        Text(fmt.format(c.createdAt!.toLocal()), style: const TextStyle(fontSize: 11, color: SchooKeepColors.textSecondary)),
                    ]),
                    const SizedBox(height: 8),
                    Text(c.details ?? '', style: const TextStyle(fontSize: 14, height: 1.5)),
                    if (_isParent) ...[
                      const SizedBox(height: 12),
                      if (_busy.contains(c.id))
                        const Center(child: CircularProgressIndicator(color: SchooKeepColors.primary))
                      else
                        Row(children: [
                          Expanded(
                            child: SchooKeepButton(
                              label: context.tr(en: 'Decline', ar: 'رفض'),
                              variant: SchooKeepButtonVariant.outline,
                              height: 44,
                              onPressed: () => _respond(c, 'declined'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SchooKeepButton(
                              label: context.tr(en: 'Give consent', ar: 'موافقة'),
                              icon: LucideIcons.check,
                              height: 44,
                              onPressed: () => _respond(c, 'approved'),
                            ),
                          ),
                        ]),
                    ],
                  ],
                ),
              ),
          ],
        ),
      );
    }

    return SystemPage(title: context.tr(en: 'Consent needed', ar: 'مطلوب موافقة'), body: body);
  }
}
