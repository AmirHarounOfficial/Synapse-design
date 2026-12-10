import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/data_state.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/app_notification.dart';
import '../../../data/repositories/notification_repository.dart';
import '../cubit/notifications_cubit.dart';
import '../widgets/nurse_ui.dart';

/// The nurse's notifications, newest first, with "mark all read".
class NurseNotificationsScreen extends StatelessWidget {
  const NurseNotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
        create: (_) => NotificationsCubit(sl<NotificationRepository>()),
        child: const _View(),
      );
}

/// Where a notification leads, from the ids the server puts in its data.
String? nurseNotificationTarget(AppNotification n) {
  int? id(String k) => (n.data[k] as num?)?.toInt();
  final type = n.type ?? '';
  if (id('medication_id') != null) return '/nurse/medications/${id('medication_id')}';
  if (id('home_dose_report_id') != null || type.startsWith('home_dose')) return '/nurse/daily-doses';
  if (id('early_dismissal_id') != null) return '/nurse/early-dismissals';
  if (id('emergency_consent_id') != null) return '/nurse/clinic/emergency-consent';
  if (id('document_id') != null) return '/nurse/documents/review/${id('document_id')}';
  if (id('pickup_id') != null) return '/nurse/gate';
  if (id('bias_incident_id') != null || id('concern_id') != null || type.contains('concern') || type.contains('bias')) {
    return '/nurse/school/concerns';
  }
  if (id('clinic_visit_id') != null) return '/nurse/clinic/visit/${id('clinic_visit_id')}';
  if (id('student_id') != null) return '/nurse/students/${id('student_id')}';
  return null;
}

class _View extends StatelessWidget {
  const _View();

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<NotificationsCubit>();
    return SchooKeepScaffold(
      roleContext: 'nurse',
      title: context.tr(en: 'Notifications', ar: 'الإشعارات'),
      onBack: () => context.safeBack('/nurse/dashboard'),
      actions: [
        TextButton(
          onPressed: () async {
            final error = await cubit.markAllRead();
            if (context.mounted) {
              nurseSnack(context, error ?? context.tr(en: 'All marked as read.', ar: 'تم تعليم الكل كمقروء.'), error: error != null);
            }
          },
          child: Text(context.tr(en: 'Mark all read', ar: 'تعليم الكل كمقروء')),
        ),
      ],
      body: BlocBuilder<NotificationsCubit, DataState<List<AppNotification>>>(
        builder: (context, state) => NurseAsync<List<AppNotification>>(
          state: state,
          onRetry: cubit.load,
          builder: (items) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (items.isEmpty) NurseEmpty(message: context.tr(en: 'No notifications.', ar: 'لا توجد إشعارات.'), icon: LucideIcons.bell),
                for (final n in items)
                  NurseTile(
                    accent: n.isUnread ? SchooKeepColors.primary : null,
                    leading: Icon(n.isUnread ? LucideIcons.bellRing : LucideIcons.bell,
                        color: n.isUnread ? SchooKeepColors.primary : SchooKeepColors.textSecondary),
                    title: n.title ?? '',
                    subtitle: [if ((n.body ?? '').isNotEmpty) n.body!, nurseDateTime(n.createdAt?.toLocal())].join('\n'),
                    onTap: () async {
                      if (n.isUnread) await cubit.markRead(n.id);
                      final target = nurseNotificationTarget(n);
                      if (target != null && context.mounted) context.push(target);
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
