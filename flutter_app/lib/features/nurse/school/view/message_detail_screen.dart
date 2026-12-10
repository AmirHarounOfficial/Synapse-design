import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/auth/session.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/models/message.dart';
import '../../../../data/repositories/message_repository.dart';
import '../cubit/load_cubit.dart';
import '../widgets/school_widgets.dart';
import 'messages_screen.dart';

/// `/nurse/school/messages/:id`: a message with its replies, and a reply box.
class SchoolMessageDetailScreen extends StatefulWidget {
  const SchoolMessageDetailScreen({super.key, required this.messageId});

  final int messageId;

  @override
  State<SchoolMessageDetailScreen> createState() => _SchoolMessageDetailScreenState();
}

class _SchoolMessageDetailScreenState extends State<SchoolMessageDetailScreen> {
  final _reply = TextEditingController();
  bool _sending = false;
  late final _cubit = LoadCubit<Message>(_loadAndMarkRead);

  Future<Message> _loadAndMarkRead() async {
    final repo = sl<MessageRepository>();
    final m = await repo.show(widget.messageId);
    final me = Session.user?.id;
    if (m.status == 'unread' && m.senderId != me) {
      try {
        await repo.markRead(m.id);
      } catch (_) {
        // Not being able to mark it read does not stop the nurse reading it.
      }
    }
    return m;
  }

  @override
  void dispose() {
    _reply.dispose();
    _cubit.close();
    super.dispose();
  }

  Future<void> _send() async {
    final body = _reply.text.trim();
    if (body.isEmpty) return;
    setState(() => _sending = true);
    try {
      await sl<MessageRepository>().reply(widget.messageId, body);
      _reply.clear();
      await _cubit.load(quiet: true);
      if (mounted) showSnack(context, context.trRead(en: 'Reply sent', ar: 'تم إرسال الرد'));
    } catch (e) {
      if (mounted) showSnack(context, MessageRepository.messageFor(e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = Session.user?.id;
    return BlocProvider.value(
      value: _cubit,
      child: SchoolPage(
        title: context.tr(en: 'Message', ar: 'الرسالة'),
        bottomBar: Container(
          color: SchooKeepColors.surface,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _reply,
                  minLines: 1,
                  maxLines: 4,
                  decoration: fieldDecoration(context.tr(en: 'Write a reply', ar: 'اكتب رداً')),
                ),
              ),
              const SizedBox(width: 8),
              _sending
                  ? const SizedBox(width: 40, height: 40, child: Padding(padding: EdgeInsets.all(10), child: CircularProgressIndicator(strokeWidth: 2)))
                  : IconButton.filled(
                      style: IconButton.styleFrom(backgroundColor: SchooKeepColors.primary),
                      icon: const RtlIcon(LucideIcons.send, size: 18, color: Colors.white),
                      tooltip: context.tr(en: 'Send', ar: 'إرسال'),
                      onPressed: _send,
                    ),
            ],
          ),
        ),
        body: LoadView<Message>(
          builder: (context, m) => Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(spacing: 6, runSpacing: 6, children: [
                  StatusPill(label: messageCategoryLabel(context, m.category), color: messageCategoryColor(m.category)),
                  StatusPill(label: audienceLabel(context, m), color: SchooKeepColors.secondary, icon: LucideIcons.users),
                ]),
                const SizedBox(height: 10),
                Text(m.subject ?? '—', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                _Bubble(message: m, mine: m.senderId == me),
                if (m.replies.isNotEmpty) SectionLabel(context.tr(en: 'Replies', ar: 'الردود')),
                for (final r in m.replies) _Bubble(message: r, mine: r.senderId == me),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.mine});

  final Message message;
  final bool mine;

  @override
  Widget build(BuildContext context) => SchooKeepCard(
        margin: EdgeInsetsDirectional.only(bottom: 10, start: mine ? 32 : 0, end: mine ? 0 : 32),
        color: mine ? SchooKeepColors.brandGreenLight : SchooKeepColors.surface,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${mine ? context.tr(en: 'You', ar: 'أنت') : (message.senderName ?? '—')} · ${fmtDate(context, message.createdAt, withTime: true)}',
              style: const TextStyle(fontSize: 11, color: SchooKeepColors.textSecondary, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(message.body ?? '', style: const TextStyle(fontSize: 14, height: 1.4)),
          ],
        ),
      );
}
