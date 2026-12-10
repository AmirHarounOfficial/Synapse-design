import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/auth/session.dart';
import '../../../core/constants/jo_tokens.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/api_error.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/chatbot.dart';
import '../../../data/models/message.dart';
import '../../../data/repositories/chatbot_repository.dart';
import '../../../data/repositories/message_repository.dart';
import '../widgets/load_cubit.dart';
import '../widgets/parent_ui.dart';

/// `/parent/app/chat`: messages with the school nurse, questions to the nurse
/// and the AI assistant.
class ParentChatScreen extends StatelessWidget {
  const ParentChatScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: ParentPage(
        title: context.tr(en: 'Chat with the school', ar: 'التواصل مع المدرسة'),
        inShell: true,
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: SchooKeepCard(
                onTap: () => context.push('/parent/app/chatbot-assistant'),
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(LucideIcons.sparkles, color: SchooKeepColors.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.tr(en: 'AI assistant', ar: 'المساعد الذكي'),
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(
                            context.tr(
                              en: 'Quick answers about using SchooKeep. Not medical advice.',
                              ar: 'إجابات سريعة عن استخدام سكوكيب. لا يُعد استشارة طبية.',
                            ),
                            style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const RtlIcon(Icons.chevron_right, color: SchooKeepColors.textSecondary),
                  ],
                ),
              ),
            ),
            Material(
              color: SchooKeepColors.background,
              child: TabBar(
                labelColor: SchooKeepColors.primary,
                indicatorColor: SchooKeepColors.primary,
                unselectedLabelColor: SchooKeepColors.textSecondary,
                tabs: [
                  Tab(text: context.tr(en: 'Messages', ar: 'الرسائل')),
                  Tab(text: context.tr(en: 'Questions to the nurse', ar: 'أسئلة للممرضة')),
                ],
              ),
            ),
            const Expanded(child: TabBarView(children: [_Messages(), _Questions()])),
          ],
        ),
      ),
    );
  }
}

class _Messages extends StatelessWidget {
  const _Messages();

  @override
  Widget build(BuildContext context) {
    final me = Session.user?.id;
    return LoadView<List<Message>>(
      load: () async => (await sl<MessageRepository>().list()).items,
      builder: (context, messages, reload) => RefreshIndicator(
        onRefresh: reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
          children: [
            SchooKeepButton(
              label: context.tr(en: 'Message the nurse', ar: 'مراسلة الممرضة'),
              icon: LucideIcons.edit,
              onPressed: () async {
                await context.push('/parent/app/chat/new-message');
                await reload();
              },
            ),
            const SizedBox(height: 12),
            if (messages.isEmpty)
              EmptyState(
                icon: LucideIcons.mail,
                title: context.tr(en: 'No messages', ar: 'لا توجد رسائل'),
                message: context.tr(
                  en: 'Messages and announcements from the school nurse appear here.',
                  ar: 'تظهر هنا رسائل وإعلانات ممرضة المدرسة.',
                ),
              )
            else
              for (final m in messages)
                Builder(builder: (context) {
                  final mine = m.senderId == me;
                  final unread = !mine && m.status == 'unread';
                  return SchooKeepCard(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    onTap: () async {
                      await context.push('/parent/app/chat/messages/${m.id}');
                      await reload();
                    },
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          mine ? LucideIcons.send : (m.recipientType == 'sector' ? LucideIcons.megaphone : LucideIcons.mail),
                          size: 20,
                          color: unread ? SchooKeepColors.primary : SchooKeepColors.textSecondary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.subject ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontWeight: unread ? FontWeight.w800 : FontWeight.w600),
                              ),
                              Text(
                                mine
                                    ? context.tr(en: 'You → school nurse', ar: 'أنت ← ممرضة المدرسة')
                                    : (m.senderName ?? context.tr(en: 'School', ar: 'المدرسة')),
                                style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
                              ),
                              Text(m.body ?? '', maxLines: 2, overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13)),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(fmtDate(m.createdAt), style: const TextStyle(fontSize: 11, color: SchooKeepColors.textSecondary)),
                            if (m.repliesCount > 0)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: StatusChip('${m.repliesCount}', SchooKeepColors.primary, icon: LucideIcons.messageCircle),
                              ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
          ],
        ),
      ),
    );
  }
}

class _Questions extends StatelessWidget {
  const _Questions();

  @override
  Widget build(BuildContext context) {
    return LoadView<List<ChatbotConversation>>(
      load: () async => (await sl<ChatbotRepository>().list()).items,
      builder: (context, items, reload) => RefreshIndicator(
        onRefresh: reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
          children: [
            SchooKeepButton(
              label: context.tr(en: 'Ask the nurse a question', ar: 'اطرح سؤالاً على الممرضة'),
              icon: LucideIcons.helpCircle,
              onPressed: () async {
                await context.push('/parent/app/chat/new-question');
                await reload();
              },
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              EmptyState(
                icon: LucideIcons.helpCircle,
                title: context.tr(en: 'No questions yet', ar: 'لا توجد أسئلة بعد'),
                message: context.tr(
                  en: 'Ask the school nurse anything about your child\'s health at school. She answers here.',
                  ar: 'اسأل ممرضة المدرسة عن أي شيء يخص صحة طفلك في المدرسة. تجيبك هنا.',
                ),
              )
            else
              for (final q in items)
                SchooKeepCard(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  onTap: () async {
                    await context.push('/parent/app/chat/questions/${q.id}');
                    await reload();
                  },
                  child: Row(
                    children: [
                      const Icon(LucideIcons.messagesSquare, size: 20, color: SchooKeepColors.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(q.subject ?? '', style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text(q.latestMessage ?? q.firstMessage ?? '',
                                maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                          ],
                        ),
                      ),
                      _questionStatus(context, q.status),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

Widget _questionStatus(BuildContext c, String? s) => switch (s) {
      'resolved' => StatusChip(c.tr(en: 'Closed', ar: 'مغلق'), SchooKeepColors.textSecondary),
      'assigned' => StatusChip(c.tr(en: 'Nurse answering', ar: 'الممرضة تجيب'), SchooKeepColors.primary),
      _ => StatusChip(c.tr(en: 'Waiting', ar: 'بالانتظار'), SchooKeepColors.warning),
    };

// ---- Message thread ----

/// `/parent/app/chat/messages/:id`: a message with its replies.
class ParentMessageThreadScreen extends StatelessWidget {
  const ParentMessageThreadScreen({super.key, required this.messageId});

  final int messageId;

  @override
  Widget build(BuildContext context) {
    final me = Session.user?.id;
    return ParentPage(
      title: context.tr(en: 'Message', ar: 'رسالة'),
      onBack: () => context.safeBack('/parent/app/chat'),
      body: LoadView<Message>(
        load: () async {
          final repo = sl<MessageRepository>();
          final m = await repo.show(messageId);
          if (m.senderId != me && m.status == 'unread') {
            try {
              await repo.markRead(m.id);
            } catch (_) {
              // Reading still works if marking fails.
            }
          }
          return m;
        },
        builder: (context, m, reload) {
          final bubbles = [m, ...m.replies]..sort((a, b) => (a.createdAt ?? DateTime(0)).compareTo(b.createdAt ?? DateTime(0)));
          final canReply = m.recipientType != 'sector' || m.senderId != me;
          return Column(
            children: [
              Expanded(
                child: RefreshIndicator(
                  onRefresh: reload,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(m.subject ?? '', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 12),
                      for (final b in bubbles)
                        ChatBubble(
                          mine: b.senderId == me,
                          author: b.senderId == me ? context.tr(en: 'You', ar: 'أنت') : (b.senderName ?? ''),
                          body: b.body ?? '',
                          time: b.createdAt,
                        ),
                    ],
                  ),
                ),
              ),
              if (canReply)
                ReplyBar(
                  hint: context.tr(en: 'Write a reply…', ar: 'اكتب رداً…'),
                  onSend: (text) async {
                    await sl<MessageRepository>().reply(m.id, text);
                    await reload();
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}

// ---- Question thread ----

/// `/parent/app/chat/questions/:id`: a question to the nurse and the answers.
class ParentQuestionThreadScreen extends StatelessWidget {
  const ParentQuestionThreadScreen({super.key, required this.conversationId});

  final int conversationId;

  @override
  Widget build(BuildContext context) {
    return ParentPage(
      title: context.tr(en: 'Question to the nurse', ar: 'سؤال للممرضة'),
      onBack: () => context.safeBack('/parent/app/chat'),
      body: LoadView<ChatbotConversation>(
        load: () => sl<ChatbotRepository>().show(conversationId),
        builder: (context, q, reload) => Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: reload,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(q.subject ?? '', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                        ),
                        _questionStatus(context, q.status),
                      ],
                    ),
                    const SizedBox(height: 12),
                    for (final msg in q.messages)
                      ChatBubble(
                        mine: msg.sender == 'parent',
                        author: switch (msg.sender) {
                          'parent' => context.tr(en: 'You', ar: 'أنت'),
                          'staff' => context.tr(en: 'School nurse', ar: 'ممرضة المدرسة'),
                          _ => context.tr(en: 'Assistant', ar: 'المساعد'),
                        },
                        body: msg.body ?? '',
                        time: msg.createdAt,
                      ),
                  ],
                ),
              ),
            ),
            if (q.status != 'resolved')
              ReplyBar(
                hint: context.tr(en: 'Add to your question…', ar: 'أضف إلى سؤالك…'),
                onSend: (text) async {
                  await sl<ChatbotRepository>().postMessage(q.id, text);
                  await reload();
                },
              )
            else
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  context.tr(en: 'The nurse closed this question. Ask a new one if you need.', ar: 'أغلقت الممرضة هذا السؤال. اطرح سؤالاً جديداً إذا احتجت.'),
                  style: const TextStyle(color: SchooKeepColors.textSecondary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class ChatBubble extends StatelessWidget {
  const ChatBubble({super.key, required this.mine, required this.author, required this.body, this.time});

  final bool mine;
  final String author;
  final String body;
  final DateTime? time;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 300),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: mine ? SchooKeepColors.brandGreenLight : SchooKeepColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: SchooKeepColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(author, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: SchooKeepColors.primary)),
            const SizedBox(height: 4),
            Text(body),
            const SizedBox(height: 4),
            Text(fmtDateTime(time), style: const TextStyle(fontSize: 10, color: SchooKeepColors.textSecondary)),
          ],
        ),
      ),
    );
  }
}

class ReplyBar extends StatefulWidget {
  const ReplyBar({super.key, required this.hint, required this.onSend});

  final String hint;
  final Future<void> Function(String text) onSend;

  @override
  State<ReplyBar> createState() => _ReplyBarState();
}

class _ReplyBarState extends State<ReplyBar> {
  final _ctrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _busy = true);
    try {
      await widget.onSend(text);
      _ctrl.clear();
    } catch (e) {
      if (mounted) showSnack(context, apiErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: SchooKeepColors.surface,
      padding: EdgeInsets.fromLTRB(12, 8, 12, 8 + MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _ctrl,
                minLines: 1,
                maxLines: 4,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: widget.hint,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              style: IconButton.styleFrom(backgroundColor: SchooKeepColors.primary),
              onPressed: _busy || _ctrl.text.trim().isEmpty ? null : _send,
              icon: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const RtlIcon(LucideIcons.send, size: 18, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

// ---- Compose ----

/// `/parent/app/chat/new-message` (message to the nurses) and
/// `/parent/app/chat/new-question` (question to the nurse).
class ParentComposeScreen extends StatefulWidget {
  const ParentComposeScreen({super.key, required this.question});

  final bool question;

  @override
  State<ParentComposeScreen> createState() => _ParentComposeScreenState();
}

class _ParentComposeScreenState extends State<ParentComposeScreen> {
  final _subject = TextEditingController();
  final _body = TextEditingController();
  String _category = 'health';
  bool _urgent = false;
  bool _busy = false;

  @override
  void dispose() {
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_subject.text.trim().isEmpty || _body.text.trim().isEmpty) {
      showSnack(context, context.trRead(en: 'Write a subject and a message.', ar: 'اكتب الموضوع والرسالة.'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      if (widget.question) {
        final q = await sl<ChatbotRepository>().start(
          subject: _subject.text.trim(),
          body: _body.text.trim(),
          priority: _urgent ? 'high' : 'normal',
        );
        if (!mounted) return;
        showSnack(context, context.trRead(en: 'Sent to the nurse.', ar: 'أُرسل إلى الممرضة.'));
        context.pushReplacement('/parent/app/chat/questions/${q.id}');
      } else {
        final m = await sl<MessageRepository>().sendToNurses(
          subject: _subject.text.trim(),
          body: _body.text.trim(),
          category: _urgent ? 'urgent' : _category,
        );
        if (!mounted) return;
        showSnack(context, context.trRead(en: 'Sent to the nurse.', ar: 'أُرسل إلى الممرضة.'));
        context.pushReplacement('/parent/app/chat/messages/${m.id}');
      }
    } catch (e) {
      if (mounted) showSnack(context, apiErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const categories = [
      (value: 'health', en: 'Health', ar: 'صحة'),
      (value: 'attendance', en: 'Absence or lateness', ar: 'غياب أو تأخر'),
      (value: 'transport', en: 'Bus', ar: 'الحافلة'),
      (value: 'general', en: 'Other', ar: 'أخرى'),
    ];
    return ParentPage(
      title: widget.question
          ? context.tr(en: 'Ask the nurse', ar: 'سؤال للممرضة')
          : context.tr(en: 'Message the nurse', ar: 'مراسلة الممرضة'),
      onBack: () => context.safeBack('/parent/app/chat'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          if (!widget.question) ...[
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: fieldDecoration(context.tr(en: 'About', ar: 'بخصوص')),
              items: [
                for (final c in categories) DropdownMenuItem(value: c.value, child: Text(context.tr(en: c.en, ar: c.ar))),
              ],
              onChanged: (v) => setState(() => _category = v ?? 'general'),
            ),
            const SizedBox(height: 12),
          ],
          TextField(controller: _subject, decoration: fieldDecoration(context.tr(en: 'Subject', ar: 'الموضوع'))),
          const SizedBox(height: 12),
          TextField(
            controller: _body,
            minLines: 5,
            maxLines: 10,
            maxLength: 5000,
            decoration: fieldDecoration(context.tr(en: 'Your message', ar: 'رسالتك')),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _urgent,
            onChanged: (v) => setState(() => _urgent = v),
            title: Text(context.tr(en: 'Urgent', ar: 'عاجل')),
            subtitle: Text(context.tr(
              en: 'For an emergency call the school or ${JoTokens.emergencyNumber}; messages may not be read at once.',
              ar: 'في حالة الطوارئ اتصل بالمدرسة أو ${JoTokens.emergencyNumber}؛ قد لا تُقرأ الرسائل فوراً.',
            )),
          ),
          const SizedBox(height: 12),
          SchooKeepButton(
            label: _busy ? context.tr(en: 'Sending…', ar: 'جارٍ الإرسال…') : context.tr(en: 'Send', ar: 'إرسال'),
            icon: LucideIcons.send,
            enabled: !_busy,
            onPressed: _busy ? null : _send,
          ),
        ],
      ),
    );
  }
}
