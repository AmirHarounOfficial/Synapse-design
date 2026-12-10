import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/data_state.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/app_notification.dart';
import '../../../data/repositories/notification_repository.dart';
import '../cubit/load_cubit.dart';
import '../widgets/bus_widgets.dart';

/// The driver's notifications (early dismissals, messages, advisories, ...).
class BusNotificationsScreen extends StatelessWidget {
  const BusNotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LoadCubit<List<AppNotification>>(() async => (await sl<NotificationRepository>().list()).items,
          messageFor: NotificationRepository.messageFor),
      child: Builder(builder: (context) {
        final cubit = context.read<LoadCubit<List<AppNotification>>>();
        Future<void> markAll() async {
          try {
            await sl<NotificationRepository>().markAllRead();
            await cubit.load(silent: true);
          } catch (e) {
            if (context.mounted) showBusSnack(context, NotificationRepository.messageFor(e), error: true);
          }
        }

        return SchooKeepScaffold(
          showAiButton: false,
          scrollable: false,
          appBar: SchooKeepAppBar(
            title: context.tr(en: 'Notifications', ar: 'الإشعارات'),
            onBack: () => context.safeBack('/bus/route'),
            actions: [
              TextButton(
                onPressed: markAll,
                child: Text(context.tr(en: 'Mark all read', ar: 'قراءة الكل'), style: const TextStyle(fontSize: 15)),
              ),
            ],
          ),
          body: BlocBuilder<LoadCubit<List<AppNotification>>, DataState<List<AppNotification>>>(
            builder: (context, state) => RefreshIndicator(
              onRefresh: () => cubit.load(silent: true),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  BusDataView<List<AppNotification>>(
                    state: state,
                    onRetry: cubit.load,
                    builder: (items) => items.isEmpty
                        ? BusEmptyView(
                            icon: LucideIcons.bellOff,
                            text: context.tr(en: 'No notifications.', ar: 'لا توجد إشعارات.'),
                          )
                        : Column(children: [for (final n in items) _NotificationTile(item: n)]),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.item});
  final AppNotification item;

  @override
  Widget build(BuildContext context) {
    return SchooKeepCard(
      margin: const EdgeInsets.only(bottom: 10),
      borderColor: item.isUnread ? SchooKeepColors.primary : SchooKeepColors.border,
      onTap: item.isUnread
          ? () async {
              try {
                await sl<NotificationRepository>().markRead(item.id);
                if (context.mounted) await context.read<LoadCubit<List<AppNotification>>>().load(silent: true);
              } catch (e) {
                if (context.mounted) showBusSnack(context, NotificationRepository.messageFor(e), error: true);
              }
            }
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(item.isUnread ? LucideIcons.bellRing : LucideIcons.bell,
              color: item.isUnread ? SchooKeepColors.primary : SchooKeepColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title ?? '',
                    style: TextStyle(fontSize: 16, fontWeight: item.isUnread ? FontWeight.w800 : FontWeight.w600)),
                if (item.body?.isNotEmpty ?? false)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(item.body!, style: const TextStyle(fontSize: 15)),
                  ),
                const SizedBox(height: 4),
                Text('${fmtDate(item.createdAt?.toLocal())} ${fmtTime(item.createdAt?.toLocal())}',
                    style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary)),
              ],
            ),
          ),
          if (item.isUnread)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 8),
              child: Text(context.tr(en: 'Tap to mark read', ar: 'اضغط للتعليم كمقروء'),
                  style: const TextStyle(fontSize: 11, color: SchooKeepColors.primary)),
            ),
        ],
      ),
    );
  }
}
