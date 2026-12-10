import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/auth/session.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/data_state.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/message.dart';
import '../../../data/repositories/message_repository.dart';
import '../cubit/load_cubit.dart';
import '../widgets/bus_widgets.dart';

String _categoryLabel(BuildContext context, String? c) => switch (c) {
      'transport' => context.trRead(en: 'Transport', ar: 'النقل'),
      'urgent' => context.trRead(en: 'Urgent', ar: 'عاجل'),
      'health' => context.trRead(en: 'Health', ar: 'صحة'),
      'attendance' => context.trRead(en: 'Attendance', ar: 'الحضور'),
      _ => context.trRead(en: 'General', ar: 'عام'),
    };

/// Messages between the driver and the school nurses.
class BusMessagesScreen extends StatelessWidget {
  const BusMessagesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LoadCubit<List<Message>>(() async => (await sl<MessageRepository>().list()).items,
          messageFor: MessageRepository.messageFor),
      child: Builder(builder: (context) {
        final cubit = context.read<LoadCubit<List<Message>>>();
        return SchooKeepScaffold(
          showAiButton: false,
          scrollable: false,
          appBar: SchooKeepAppBar(
            title: context.tr(en: 'Messages', ar: 'الرسائل'),
            actions: [
              IconButton(
                iconSize: 26,
                tooltip: context.tr(en: 'Notifications', ar: 'الإشعارات'),
                icon: const Icon(LucideIcons.bell),
                onPressed: () => context.push('/bus/notifications'),
              ),
            ],
          ),
          bottomBar: Container(
            color: SchooKeepColors.surface,
            padding: const EdgeInsets.all(16),
            child: SchooKeepButton(
              label: context.tr(en: 'Message the nurse', ar: 'مراسلة الممرضة'),
              icon: LucideIcons.send,
              height: 60,
              onPressed: () async {
                final sent = await context.push<bool>('/bus/messages/new');
                if (sent == true) await cubit.load(silent: true);
              },
            ),
          ),
          body: BlocBuilder<LoadCubit<List<Message>>, DataState<List<Message>>>(
            builder: (context, state) => RefreshIndicator(
              onRefresh: () => cubit.load(silent: true),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  BusDataView<List<Message>>(
                    state: state,
                    onRetry: cubit.load,
                    builder: (items) => items.isEmpty
                        ? BusEmptyView(
                            icon: LucideIcons.messageSquare,
                            text: context.tr(en: 'No messages yet.', ar: 'لا توجد رسائل بعد.'),
                          )
                        : Column(children: [for (final m in items) _MessageTile(message: m)]),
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

class _MessageTile extends StatelessWidget {
  const _MessageTile({required this.message});
  final Message message;

  @override
  Widget build(BuildContext context) {
    final mine = message.senderId == Session.user?.id;
    final unread = !mine && message.readAt == null && message.status != 'read';
    return SchooKeepCard(
      margin: const EdgeInsets.only(bottom: 10),
      borderColor: unread ? SchooKeepColors.primary : SchooKeepColors.border,
      onTap: () async {
        await context.push('/bus/messages/${message.id}');
        if (context.mounted) await context.read<LoadCubit<List<Message>>>().load(silent: true);
      },
      child: Row(
        children: [
          Icon(mine ? LucideIcons.send : LucideIcons.mail, color: unread ? SchooKeepColors.primary : SchooKeepColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(message.subject ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 16, fontWeight: unread ? FontWeight.w800 : FontWeight.w600)),
                Text(
                  [
                    mine ? context.tr(en: 'To the nurses', ar: 'إلى الممرضات') : (message.senderName ?? ''),
                    _categoryLabel(context, message.category),
                    if (message.repliesCount > 0) context.tr(en: '${message.repliesCount} replies', ar: '${message.repliesCount} ردود'),
                  ].join(' · '),
                  style: const TextStyle(fontSize: 13, color: SchooKeepColors.textSecondary),
                ),
              ],
            ),
          ),
          Text(
            '${fmtDate(message.createdAt?.toLocal())}\n${fmtTime(message.createdAt?.toLocal())}',
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// One message with its replies, and a reply box.
class BusMessageDetailScreen extends StatelessWidget {
  const BusMessageDetailScreen({super.key, required this.id});
  final int id;

  static Future<Message> _load(int id) async {
    final repo = sl<MessageRepository>();
    final m = await repo.show(id);
    if (m.senderId != Session.user?.id && m.readAt == null) {
      try {
        await repo.markRead(id);
      } catch (_) {
        // Marking as read is not essential to showing the message.
      }
    }
    return m;
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LoadCubit<Message>(() => _load(id), messageFor: MessageRepository.messageFor),
      child: SchooKeepScaffold(
        showAiButton: false,
        appBar: SchooKeepAppBar(
          title: context.tr(en: 'Message', ar: 'رسالة'),
          onBack: () => context.safeBack('/bus/messages'),
        ),
        body: BlocBuilder<LoadCubit<Message>, DataState<Message>>(
          builder: (context, state) => BusDataView<Message>(
            state: state,
            onRetry: context.read<LoadCubit<Message>>().load,
            builder: (m) => _Thread(message: m),
          ),
        ),
      ),
    );
  }
}

class _Thread extends StatefulWidget {
  const _Thread({required this.message});
  final Message message;

  @override
  State<_Thread> createState() => _ThreadState();
}

class _ThreadState extends State<_Thread> {
  final _reply = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _reply.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      await sl<MessageRepository>().reply(widget.message.id, text);
      if (!mounted) return;
      _reply.clear();
      showBusSnack(context, context.trRead(en: 'Reply sent.', ar: 'أُرسل الرد.'));
      await context.read<LoadCubit<Message>>().load(silent: true);
    } catch (e) {
      if (mounted) showBusSnack(context, MessageRepository.messageFor(e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _bubble(BuildContext context, Message m) {
    final mine = m.senderId == Session.user?.id;
    return Align(
      alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 320),
        decoration: BoxDecoration(
          color: mine ? SchooKeepColors.brandGreenLight : SchooKeepColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: SchooKeepColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(mine ? context.tr(en: 'You', ar: 'أنت') : (m.senderName ?? ''),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: SchooKeepColors.textSecondary)),
            const SizedBox(height: 4),
            Text(m.body ?? '', style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 4),
            Text('${fmtDate(m.createdAt?.toLocal())} ${fmtTime(m.createdAt?.toLocal())}',
                style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.message;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(m.subject ?? '', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          Text(_categoryLabel(context, m.category), style: const TextStyle(fontSize: 13, color: SchooKeepColors.textSecondary)),
          const SizedBox(height: 12),
          _bubble(context, m),
          for (final r in m.replies) _bubble(context, r),
          const SizedBox(height: 12),
          TextField(
            controller: _reply,
            minLines: 2,
            maxLines: 5,
            style: const TextStyle(fontSize: 16),
            decoration: InputDecoration(
              labelText: context.tr(en: 'Write a reply', ar: 'اكتب رداً'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          if (_sending)
            const SizedBox(height: 56, child: Center(child: CircularProgressIndicator()))
          else
            SchooKeepButton(
              label: context.tr(en: 'Send reply', ar: 'إرسال الرد'),
              icon: LucideIcons.send,
              height: 56,
              onPressed: _send,
            ),
        ],
      ),
    );
  }
}

/// New message to the school nurses.
class BusComposeMessageScreen extends StatefulWidget {
  const BusComposeMessageScreen({super.key});

  @override
  State<BusComposeMessageScreen> createState() => _BusComposeMessageScreenState();
}

class _BusComposeMessageScreenState extends State<BusComposeMessageScreen> {
  final _formKey = GlobalKey<FormState>();
  final _subject = TextEditingController();
  final _body = TextEditingController();
  String _category = 'transport';
  bool _sending = false;

  @override
  void dispose() {
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _sending = true);
    try {
      await sl<MessageRepository>().sendToNurses(subject: _subject.text.trim(), body: _body.text.trim(), category: _category);
      if (!mounted) return;
      showBusSnack(context, context.trRead(en: 'Message sent to the school nurses.', ar: 'أُرسلت الرسالة إلى ممرضات المدرسة.'));
      if (context.canPop()) {
        context.pop(true);
      } else {
        context.go('/bus/messages');
      }
    } catch (e) {
      if (mounted) showBusSnack(context, MessageRepository.messageFor(e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    String? required(String? v) =>
        (v == null || v.trim().isEmpty) ? context.trRead(en: 'Required', ar: 'مطلوب') : null;
    return SchooKeepScaffold(
      showAiButton: false,
      appBar: SchooKeepAppBar(
        title: context.tr(en: 'Message the nurse', ar: 'مراسلة الممرضة'),
        onBack: () => context.safeBack('/bus/messages'),
      ),
      body: Form(
        key: _formKey,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in const ['transport', 'general', 'urgent'])
                    ChoiceChip(
                      label: Text(_categoryLabel(context, c), style: const TextStyle(fontSize: 15)),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      selected: _category == c,
                      onSelected: (_) => setState(() => _category = c),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _subject,
                maxLength: 255,
                style: const TextStyle(fontSize: 16),
                decoration: InputDecoration(labelText: context.tr(en: 'Subject', ar: 'الموضوع'), border: const OutlineInputBorder()),
                validator: required,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _body,
                minLines: 5,
                maxLines: 10,
                style: const TextStyle(fontSize: 16),
                decoration: InputDecoration(labelText: context.tr(en: 'Message', ar: 'الرسالة'), border: const OutlineInputBorder()),
                validator: required,
              ),
              const SizedBox(height: 20),
              if (_sending)
                const SizedBox(height: 60, child: Center(child: CircularProgressIndicator()))
              else
                SchooKeepButton(
                  label: context.tr(en: 'Send', ar: 'إرسال'),
                  icon: LucideIcons.send,
                  height: 60,
                  onPressed: _send,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
