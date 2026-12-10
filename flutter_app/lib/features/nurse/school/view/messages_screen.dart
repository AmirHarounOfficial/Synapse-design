import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/message.dart';
import '../../../../data/repositories/message_repository.dart';
import '../cubit/load_cubit.dart';
import '../widgets/school_widgets.dart';

/// Who a message went to, in words.
String audienceLabel(BuildContext context, Message m) {
  if (m.recipientType == 'nurses') return context.tr(en: 'To the nurses', ar: 'إلى الممرضين');
  if (m.recipientType == 'sector') {
    final s = m.targetSector ?? '';
    if (s == 'all_parents') return context.tr(en: 'All parents', ar: 'كل أولياء الأمور');
    if (s == 'all_drivers') return context.tr(en: 'All bus drivers', ar: 'كل سائقي الحافلات');
    if (s == 'all_school') return context.tr(en: 'Everyone', ar: 'الجميع');
    if (s.startsWith('grade_')) {
      final g = s.substring(6);
      return context.tr(en: 'Parents of grade $g', ar: 'أولياء أمور الصف $g');
    }
  }
  if (m.recipientType == 'multi') return context.tr(en: 'Several people', ar: 'عدة أشخاص');
  return context.tr(en: 'One person', ar: 'شخص واحد');
}

/// `/nurse/school/messages`: inbox and sent messages.
class SchoolMessagesScreen extends StatefulWidget {
  const SchoolMessagesScreen({super.key});

  @override
  State<SchoolMessagesScreen> createState() => _SchoolMessagesScreenState();
}

class _SchoolMessagesScreenState extends State<SchoolMessagesScreen> {
  String _box = 'inbox';
  String _category = 'all';
  late final _cubit = LoadCubit<List<Message>>(
    () async => (await sl<MessageRepository>().list(box: _box, category: _category == 'all' ? null : _category)).items,
  );

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _open(String path) async {
    final changed = await context.push<bool>(path);
    if (changed == true || path.contains('/messages/')) _cubit.load(quiet: true);
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: SchoolPage(
        title: context.tr(en: 'Messages', ar: 'الرسائل'),
        actions: [
          BarAction(
            icon: LucideIcons.edit,
            tooltip: context.tr(en: 'New message', ar: 'رسالة جديدة'),
            onPressed: () => _open('/nurse/school/messages/compose'),
          ),
        ],
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: ChoiceRow<String>(
                options: [('inbox', context.tr(en: 'Inbox', ar: 'الوارد')), ('sent', context.tr(en: 'Sent', ar: 'المرسل'))],
                selected: _box,
                onSelected: (v) {
                  setState(() => _box = v);
                  _cubit.load();
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: ChoiceRow<String>(
                options: [
                  ('all', context.tr(en: 'All', ar: 'الكل')),
                  for (final c in ['general', 'health', 'attendance', 'transport', 'urgent']) (c, messageCategoryLabel(context, c)),
                ],
                selected: _category,
                onSelected: (v) {
                  setState(() => _category = v);
                  _cubit.load(quiet: true);
                },
              ),
            ),
            LoadView<List<Message>>(
              isEmpty: (l) => l.isEmpty,
              emptyIcon: LucideIcons.mail,
              emptyTitle: _box == 'inbox'
                  ? context.tr(en: 'No messages', ar: 'لا توجد رسائل')
                  : context.tr(en: 'You have not sent any messages', ar: 'لم ترسل أي رسالة بعد'),
              builder: (context, messages) => Column(
                children: [
                  for (final m in messages)
                    ListCard(
                      icon: m.category == 'urgent' ? LucideIcons.alertTriangle : LucideIcons.mail,
                      iconColor: messageCategoryColor(m.category),
                      title: m.subject ?? '—',
                      subtitle: [
                        if (_box == 'inbox') m.senderName ?? '—' else audienceLabel(context, m),
                        fmtDate(context, m.createdAt, withTime: true),
                      ].join(' · '),
                      extra: Wrap(spacing: 6, runSpacing: 6, children: [
                        StatusPill(label: messageCategoryLabel(context, m.category), color: messageCategoryColor(m.category)),
                        if (_box == 'inbox' && m.status == 'unread')
                          StatusPill(label: context.tr(en: 'New', ar: 'جديد'), color: SchooKeepColors.error),
                        if (m.repliesCount > 0)
                          StatusPill(
                            label: context.tr(en: '${m.repliesCount} replies', ar: '${m.repliesCount} ردود'),
                            color: SchooKeepColors.textSecondary,
                            icon: LucideIcons.messageCircle,
                          ),
                      ]),
                      onTap: () => _open('/nurse/school/messages/${m.id}'),
                    ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
