import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/app_notification.dart';
import '../../../data/repositories/notification_repository.dart';
import '../widgets/load_cubit.dart';
import '../widgets/parent_ui.dart';

/// Where a notification leads in the parent app, from its type and data.
String? notificationRoute(AppNotification n) {
  final type = n.type ?? '';
  final medId = n.data['medication_id'];
  if (type.startsWith('medication') || type.startsWith('dose')) {
    return medId is num ? '/parent/app/medications/${medId.toInt()}' : '/parent/app/medications';
  }
  if (type.startsWith('emergency_consent')) return '/parent/app/health?tab=consents';
  if (type.startsWith('activity_restriction')) return '/parent/app/health?tab=restrictions';
  if (type.startsWith('early_dismissal')) return '/parent/app/health?tab=dismissals';
  if (type.startsWith('document')) return '/parent/app/health?tab=documents';
  if (type.startsWith('clinic') || type.startsWith('emergency')) return '/parent/app/health?tab=visits';
  if (type.startsWith('home_dose')) return '/parent/app/report-home-dose';
  if (type.startsWith('bus')) return '/parent/app/bus';
  if (type.startsWith('pickup') || type.startsWith('authorized_person')) return '/parent/app/pickups';
  if (type.startsWith('concern')) return '/parent/app/concerns';
  if (type.startsWith('chat')) {
    final id = n.data['conversation_id'];
    return id is num ? '/parent/app/chat/questions/${id.toInt()}' : '/parent/app/chat';
  }
  if (type.startsWith('message')) {
    final id = n.data['message_id'];
    return id is num ? '/parent/app/chat/messages/${id.toInt()}' : '/parent/app/chat';
  }
  return null;
}

IconData _icon(String? type) {
  final t = type ?? '';
  if (t.startsWith('medication') || t.startsWith('dose') || t.startsWith('home_dose')) return LucideIcons.pill;
  if (t.startsWith('emergency')) return LucideIcons.siren;
  if (t.startsWith('bus')) return LucideIcons.bus;
  if (t.startsWith('pickup') || t.startsWith('authorized')) return LucideIcons.qrCode;
  if (t.startsWith('document')) return LucideIcons.fileText;
  if (t.startsWith('early_dismissal')) return LucideIcons.logOut;
  if (t.startsWith('activity')) return LucideIcons.activity;
  if (t.startsWith('message') || t.startsWith('chat')) return LucideIcons.messageCircle;
  if (t.startsWith('concern')) return LucideIcons.shieldAlert;
  if (t.startsWith('weather')) return LucideIcons.cloudSun;
  return LucideIcons.bell;
}

/// `/parent/app/notifications`: notifications with mark read / all read.
class ParentNotificationsScreen extends StatelessWidget {
  const ParentNotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = sl<NotificationRepository>();
    return ParentPage(
      title: context.tr(en: 'Notifications', ar: 'الإشعارات'),
      onBack: () => context.safeBack('/parent/app/home'),
      body: LoadView<List<AppNotification>>(
        load: () async => (await repo.list()).items,
        isEmpty: (l) => l.isEmpty,
        empty: EmptyState(
          icon: LucideIcons.bellOff,
          title: context.tr(en: 'No notifications', ar: 'لا توجد إشعارات'),
          message: context.tr(
            en: 'You are told here when the nurse needs your answer, a dose is given or the bus picks up your child.',
            ar: 'تصلك هنا الإشعارات عندما تحتاج الممرضة ردك أو تُعطى جرعة أو تقلّ الحافلة طفلك.',
          ),
        ),
        builder: (context, items, reload) {
          final unread = items.where((n) => n.isUnread).length;
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
              children: [
                if (unread > 0)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      onPressed: () async {
                        await runAction(context, repo.markAllRead);
                        await reload();
                      },
                      icon: const Icon(LucideIcons.checkCheck, size: 16),
                      label: Text(context.tr(en: 'Mark all as read ($unread)', ar: 'تعليم الكل كمقروء ($unread)')),
                    ),
                  ),
                for (final n in items)
                  SchooKeepCard(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    color: n.isUnread ? SchooKeepColors.brandGreenLight : SchooKeepColors.surface,
                    onTap: () async {
                      if (n.isUnread) {
                        try {
                          await repo.markRead(n.id);
                        } catch (_) {
                          // Opening still works if marking fails.
                        }
                      }
                      final studentId = n.data['student_id'];
                      if (studentId is num && ParentChildren.byId(studentId.toInt()) != null) {
                        ParentChildren.select(studentId.toInt());
                      }
                      final route = notificationRoute(n);
                      if (!context.mounted) return;
                      if (route != null) {
                        await context.push(route);
                      }
                      await reload();
                    },
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(_icon(n.type), size: 20, color: n.isUnread ? SchooKeepColors.primary : SchooKeepColors.textSecondary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(n.title ?? '',
                                  style: TextStyle(fontWeight: n.isUnread ? FontWeight.w800 : FontWeight.w600)),
                              if (n.body?.isNotEmpty ?? false) Text(n.body!, style: const TextStyle(fontSize: 13)),
                              const SizedBox(height: 4),
                              Text(fmtDateTime(n.createdAt),
                                  style: const TextStyle(fontSize: 11, color: SchooKeepColors.textSecondary)),
                            ],
                          ),
                        ),
                        if (n.isUnread)
                          IconButton(
                            tooltip: context.tr(en: 'Mark as read', ar: 'تعليم كمقروء'),
                            onPressed: () async {
                              await runAction(context, () => repo.markRead(n.id));
                              await reload();
                            },
                            icon: const Icon(LucideIcons.check, size: 18),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
