import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/auth/session.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/auth_user.dart';
import '../../../data/models/bus_route.dart';
import '../../../data/repositories/care_repository.dart';
import '../../../data/repositories/clinic_repository.dart';
import '../../../data/repositories/document_repository.dart';
import '../../../data/repositories/medication_repository.dart';
import '../../../data/repositories/notification_repository.dart';
import '../widgets/labels.dart';
import '../widgets/load_cubit.dart';
import '../widgets/parent_data.dart';
import '../widgets/parent_ui.dart';

/// What the home screen shows for one child.
class _HomeData {
  const _HomeData({
    required this.medsToApprove,
    required this.pendingConsents,
    required this.restrictionsToAck,
    required this.dismissalsToAck,
    required this.documentAlerts,
    required this.unread,
    required this.routes,
  });

  final int medsToApprove;
  final int pendingConsents;
  final int restrictionsToAck;
  final int dismissalsToAck;
  final int documentAlerts;
  final int unread;
  final List<BusRoute> routes;

  int get total => medsToApprove + pendingConsents + restrictionsToAck + dismissalsToAck + documentAlerts;
}

Future<_HomeData> _loadHome(int childId) async {
  final care = sl<CareRepository>();
  final (meds, consents, restrictions, dismissals, docs, unread, routes) = await (
    sl<MedicationRepository>().list(studentId: childId),
    sl<ClinicRepository>().listConsents(status: 'pending', studentId: childId),
    care.restrictions(studentId: childId, active: true),
    care.earlyDismissals(studentId: childId),
    sl<DocumentRepository>().list(studentId: childId),
    sl<NotificationRepository>().unreadCount(),
    routesForChild(childId),
  ).wait;
  return _HomeData(
    medsToApprove: meds.items.where((m) => m.awaitsParent).length,
    pendingConsents: consents.items.where((c) => c.isPending).length,
    restrictionsToAck: restrictions.items.where((r) => r.parentAcknowledgedAt == null).length,
    dismissalsToAck: dismissals.items.where((d) => d.status == 'pending' && d.parentAcknowledgedAt == null).length,
    documentAlerts: docs.items.where((d) {
      final days = daysToExpiry(d);
      return d.status == 'rejected' || (days != null && days <= 30);
    }).length,
    unread: unread,
    routes: routes,
  );
}

/// `/parent/app/home`: the selected child, what needs the parent's answer,
/// the bus today and shortcuts.
class ParentHomeScreen extends StatelessWidget {
  const ParentHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = Session.user;
    final first = ((context.isRTL ? user?.nameAr : null) ?? user?.name ?? '').split(' ').first;
    return SchooKeepScaffold(
      scrollable: false,
      reserveBottomNav: true,
      roleContext: 'parent',
      appBar: SchooKeepAppBar(
        titleWidget: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr(en: 'Hello, $first', ar: 'مرحباً، $first'),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            if (user?.schoolName != null)
              Text(
                context.isRTL ? (user!.schoolNameAr ?? user.schoolName!) : user!.schoolName!,
                style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: context.tr(en: 'Notifications', ar: 'الإشعارات'),
            onPressed: () => context.push('/parent/app/notifications'),
            icon: const Icon(LucideIcons.bell),
          ),
          IconButton(
            tooltip: context.tr(en: 'Profile and settings', ar: 'الملف الشخصي والإعدادات'),
            onPressed: () => context.push('/parent/app/profile'),
            icon: const Icon(LucideIcons.userCircle),
          ),
        ],
      ),
      body: ChildScope(
        builder: (context, child) => LoadView<_HomeData>(
          load: () => _loadHome(child.id),
          builder: (context, data, reload) => RefreshIndicator(
            onRefresh: reload,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
              children: [
                _ChildCard(child: child),
                if (data.unread > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: NoticeBox(
                      icon: LucideIcons.bell,
                      text: context.tr(
                        en: 'You have ${data.unread} unread notification${data.unread == 1 ? '' : 's'}.',
                        ar: 'لديك ${data.unread} إشعارات غير مقروءة.',
                      ),
                      action: _LinkButton(
                        label: context.tr(en: 'Open notifications', ar: 'فتح الإشعارات'),
                        onTap: () => context.push('/parent/app/notifications').then((_) => reload()),
                      ),
                    ),
                  ),
                SectionTitle(context.tr(en: 'Needs your attention', ar: 'يحتاج إلى انتباهك')),
                if (data.total == 0)
                  SchooKeepCard(
                    child: Row(
                      children: [
                        const Icon(LucideIcons.checkCircle, color: SchooKeepColors.accent),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(context.tr(
                            en: 'Nothing is waiting for you about ${firstName(context, child)}.',
                            ar: 'لا يوجد ما ينتظر ردك بخصوص ${firstName(context, child)}.',
                          )),
                        ),
                      ],
                    ),
                  )
                else ...[
                  if (data.pendingConsents > 0)
                    _AttentionTile(
                      icon: LucideIcons.siren,
                      color: SchooKeepColors.error,
                      text: context.tr(
                        en: 'Emergency consent requested (${data.pendingConsents})',
                        ar: 'طلب موافقة طارئة (${data.pendingConsents})',
                      ),
                      onTap: () => context.go('/parent/app/health?tab=consents'),
                    ),
                  if (data.medsToApprove > 0)
                    _AttentionTile(
                      icon: LucideIcons.pill,
                      color: SchooKeepColors.warning,
                      text: context.tr(
                        en: 'Medication needs your approval (${data.medsToApprove})',
                        ar: 'دواء بانتظار موافقتك (${data.medsToApprove})',
                      ),
                      onTap: () => context.go('/parent/app/medications'),
                    ),
                  if (data.dismissalsToAck > 0)
                    _AttentionTile(
                      icon: LucideIcons.logOut,
                      color: SchooKeepColors.warning,
                      text: context.tr(
                        en: 'Sent home early: please acknowledge (${data.dismissalsToAck})',
                        ar: 'انصراف مبكر: يرجى التأكيد (${data.dismissalsToAck})',
                      ),
                      onTap: () => context.go('/parent/app/health?tab=dismissals'),
                    ),
                  if (data.restrictionsToAck > 0)
                    _AttentionTile(
                      icon: LucideIcons.ban,
                      color: SchooKeepColors.warning,
                      text: context.tr(
                        en: 'New activity restriction (${data.restrictionsToAck})',
                        ar: 'قيد نشاط جديد (${data.restrictionsToAck})',
                      ),
                      onTap: () => context.go('/parent/app/health?tab=restrictions'),
                    ),
                  if (data.documentAlerts > 0)
                    _AttentionTile(
                      icon: LucideIcons.fileWarning,
                      color: SchooKeepColors.warning,
                      text: context.tr(
                        en: 'Document expiring or rejected (${data.documentAlerts})',
                        ar: 'مستند ينتهي قريباً أو مرفوض (${data.documentAlerts})',
                      ),
                      onTap: () => context.go('/parent/app/health?tab=documents'),
                    ),
                ],
                SectionTitle(context.tr(en: 'School bus', ar: 'حافلة المدرسة')),
                _BusSummary(child: child, routes: data.routes),
                SectionTitle(context.tr(en: 'Quick actions', ar: 'إجراءات سريعة')),
                const _QuickActions(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChildCard extends StatelessWidget {
  const _ChildCard({required this.child});

  final ChildSummary child;

  @override
  Widget build(BuildContext context) {
    final grade = [
      if (child.grade != null) context.tr(en: 'Grade ${child.grade}', ar: 'الصف ${child.grade}'),
      ?child.section,
    ].join(' · ');
    return SchooKeepCard(
      child: Row(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: SchooKeepColors.brandGreenLight,
            child: Text(childName(context, child).characters.first,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: SchooKeepColors.primary)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(childName(context, child), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                if (grade.isNotEmpty)
                  Text(grade, style: const TextStyle(color: SchooKeepColors.textSecondary)),
              ],
            ),
          ),
          TextButton(
            onPressed: () => context.go('/parent/app/health'),
            child: Text(context.tr(en: 'Health record', ar: 'السجل الصحي')),
          ),
        ],
      ),
    );
  }
}

class _AttentionTile extends StatelessWidget {
  const _AttentionTile({required this.icon, required this.color, required this.text, required this.onTap});

  final IconData icon;
  final Color color;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SchooKeepCard(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: onTap,
        child: Row(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600))),
            const RtlIcon(Icons.chevron_right, color: SchooKeepColors.textSecondary),
          ],
        ),
      );
}

class _BusSummary extends StatelessWidget {
  const _BusSummary({required this.child, required this.routes});

  final ChildSummary child;
  final List<BusRoute> routes;

  @override
  Widget build(BuildContext context) {
    if (routes.isEmpty) {
      return SchooKeepCard(
        child: Text(
          context.tr(
            en: '${firstName(context, child)} is not on a school bus route.',
            ar: '${firstName(context, child)} غير مسجّل في خط حافلة مدرسية.',
          ),
          style: const TextStyle(color: SchooKeepColors.textSecondary),
        ),
      );
    }
    return Column(
      children: [
        for (final r in routes)
          SchooKeepCard(
            margin: const EdgeInsets.only(bottom: 8),
            onTap: () => context.push('/parent/app/bus'),
            child: Builder(builder: (context) {
              final status = busRouteStatus(context, r);
              final last = r.lastEventFor(child.id);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(LucideIcons.bus, color: SchooKeepColors.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(busPeriod(context, r.period), style: const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                      StatusChip(status.text, status.color),
                    ],
                  ),
                  InfoLine(
                    LucideIcons.activity,
                    last == null
                        ? context.tr(en: 'No boarding recorded today yet', ar: 'لم يُسجّل صعود اليوم بعد')
                        : '${busEvent(context, last).text} · ${fmtTime(last.occurredAtDate)}${last.stopName != null ? ' · ${last.stopName}' : ''}',
                  ),
                ],
              );
            }),
          ),
      ],
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final actions = [
      (LucideIcons.clock, context.tr(en: 'Report a home dose', ar: 'الإبلاغ عن جرعة منزلية'), '/parent/app/report-home-dose'),
      (LucideIcons.pill, context.tr(en: 'Add a medication', ar: 'إضافة دواء'), '/parent/app/medications/new'),
      (LucideIcons.qrCode, context.tr(en: 'Pickup QR codes', ar: 'رموز الاستلام'), '/parent/app/pickups'),
      (LucideIcons.bus, context.tr(en: 'Bus today', ar: 'الحافلة اليوم'), '/parent/app/bus'),
      (LucideIcons.upload, context.tr(en: 'Upload a document', ar: 'رفع مستند'), '/parent/app/documents/upload'),
      (LucideIcons.messageSquare, context.tr(en: 'Message the nurse', ar: 'مراسلة الممرضة'), '/parent/app/chat/new-message'),
      (LucideIcons.shieldAlert, context.tr(en: 'Report a concern', ar: 'الإبلاغ عن مشكلة'), '/parent/app/concerns'),
      (LucideIcons.sparkles, context.tr(en: 'AI assistant', ar: 'المساعد الذكي'), '/parent/app/chatbot-assistant'),
    ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 2.6,
      children: [
        for (final (icon, label, route) in actions)
          SchooKeepCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            onTap: () => context.push(route),
            child: Row(
              children: [
                Icon(icon, size: 20, color: SchooKeepColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _LinkButton extends StatelessWidget {
  const _LinkButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Text(label,
            style: const TextStyle(color: SchooKeepColors.primary, fontWeight: FontWeight.w600, fontSize: 13)),
      );
}
