import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/network/data_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/models/chatbot.dart';
import '../../../../data/repositories/chatbot_repository.dart';
import '../cubit/load_cubit.dart';
import '../widgets/school_widgets.dart';

String questionStatusLabel(BuildContext context, String? s) => switch (s) {
      'resolved' => context.tr(en: 'Resolved', ar: 'تمت المعالجة'),
      'assigned' => context.tr(en: 'In progress', ar: 'قيد المتابعة'),
      _ => context.tr(en: 'Waiting', ar: 'بانتظار الرد'),
    };

Color questionStatusColor(String? s) => switch (s) {
      'resolved' => SchooKeepColors.accent,
      'assigned' => SchooKeepColors.secondary,
      _ => SchooKeepColors.warning,
    };

/// `/nurse/school/questions`: questions from parents that the assistant passed
/// on to the nurse.
class SchoolParentQuestionsScreen extends StatefulWidget {
  const SchoolParentQuestionsScreen({super.key});

  @override
  State<SchoolParentQuestionsScreen> createState() => _SchoolParentQuestionsScreenState();
}

class _SchoolParentQuestionsScreenState extends State<SchoolParentQuestionsScreen> {
  String _status = 'open';
  late final _cubit = LoadCubit<List<ChatbotConversation>>(() async {
    final items = (await sl<ChatbotRepository>().list(status: _status == 'resolved' ? 'resolved' : null)).items;
    return switch (_status) {
      'open' => items.where((c) => c.status != 'resolved').toList(),
      'resolved' => items.where((c) => c.status == 'resolved').toList(),
      _ => items,
    };
  });

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: SchoolPage(
        title: context.tr(en: 'Parent questions', ar: 'أسئلة أولياء الأمور'),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: ChoiceRow<String>(
                options: [
                  ('open', context.tr(en: 'Open', ar: 'مفتوحة')),
                  ('resolved', context.tr(en: 'Resolved', ar: 'تمت معالجتها')),
                  ('all', context.tr(en: 'All', ar: 'الكل')),
                ],
                selected: _status,
                onSelected: (v) {
                  setState(() => _status = v);
                  _cubit.load();
                },
              ),
            ),
            LoadView<List<ChatbotConversation>>(
              isEmpty: (l) => l.isEmpty,
              emptyIcon: LucideIcons.messagesSquare,
              emptyTitle: context.tr(en: 'No questions here', ar: 'لا توجد أسئلة هنا'),
              emptyText: context.tr(
                en: 'When the assistant cannot answer a parent, the question comes here.',
                ar: 'عندما لا يستطيع المساعد الإجابة عن سؤال ولي الأمر، يصل السؤال إلى هنا.',
              ),
              builder: (context, list) => Column(
                children: [
                  for (final c in list)
                    ListCard(
                      icon: LucideIcons.messageCircle,
                      iconColor: questionStatusColor(c.status),
                      title: c.subject ?? '—',
                      subtitle: [
                        c.parentName ?? '—',
                        context.tr(en: '${c.messageCount} messages', ar: '${c.messageCount} رسائل'),
                      ].join(' · '),
                      extra: Wrap(spacing: 6, runSpacing: 6, children: [
                        StatusPill(label: questionStatusLabel(context, c.status), color: questionStatusColor(c.status)),
                        if (c.priority == 'high') StatusPill(label: context.tr(en: 'High priority', ar: 'أولوية عالية'), color: SchooKeepColors.error),
                      ]),
                      onTap: () async {
                        await context.push('/nurse/school/questions/${c.id}');
                        _cubit.load(quiet: true);
                      },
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

/// `/nurse/school/questions/:id`: the conversation, reply and resolve.
class SchoolParentQuestionThreadScreen extends StatefulWidget {
  const SchoolParentQuestionThreadScreen({super.key, required this.conversationId});

  final int conversationId;

  @override
  State<SchoolParentQuestionThreadScreen> createState() => _SchoolParentQuestionThreadScreenState();
}

class _SchoolParentQuestionThreadScreenState extends State<SchoolParentQuestionThreadScreen> {
  final _reply = TextEditingController();
  bool _busy = false;
  late final _cubit = LoadCubit<ChatbotConversation>(() => sl<ChatbotRepository>().show(widget.conversationId));

  @override
  void dispose() {
    _reply.dispose();
    _cubit.close();
    super.dispose();
  }

  Future<void> _send() async {
    final body = _reply.text.trim();
    if (body.isEmpty) return;
    setState(() => _busy = true);
    try {
      final c = await sl<ChatbotRepository>().postMessage(widget.conversationId, body);
      _reply.clear();
      if (c.messages.isNotEmpty) {
        _cubit.set(c);
      } else {
        await _cubit.load(quiet: true);
      }
    } catch (e) {
      if (mounted) showSnack(context, ChatbotRepository.messageFor(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resolve() async {
    final ok = await confirmAction(
      context,
      title: context.trRead(en: 'Mark as resolved?', ar: 'تعليم السؤال كمُعالَج؟'),
      message: context.trRead(en: 'The parent sees that the question was answered.', ar: 'سيرى ولي الأمر أن سؤاله قد أُجيب.'),
      confirmLabel: context.trRead(en: 'Resolve', ar: 'إنهاء'),
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await sl<ChatbotRepository>().resolve(widget.conversationId);
      await _cubit.load(quiet: true);
      if (mounted) showSnack(context, context.trRead(en: 'Marked as resolved', ar: 'تم إنهاء السؤال'));
    } catch (e) {
      if (mounted) showSnack(context, ChatbotRepository.messageFor(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: BlocBuilder<LoadCubit<ChatbotConversation>, DataState<ChatbotConversation>>(
        builder: (context, state) {
          final resolved = state is DataLoaded<ChatbotConversation> && state.data.status == 'resolved';
          return SchoolPage(
            title: context.tr(en: 'Parent question', ar: 'سؤال ولي الأمر'),
            actions: [
              if (!resolved)
                BarAction(
                  icon: LucideIcons.checkCircle2,
                  tooltip: context.tr(en: 'Mark as resolved', ar: 'تعليم كمُعالَج'),
                  onPressed: _busy ? null : _resolve,
                ),
            ],
            bottomBar: resolved
                ? null
                : Container(
                    color: SchooKeepColors.surface,
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _reply,
                            minLines: 1,
                            maxLines: 4,
                            decoration: fieldDecoration(context.tr(en: 'Answer the parent', ar: 'أجب ولي الأمر')),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _busy
                            ? const SizedBox(
                                width: 40, height: 40, child: Padding(padding: EdgeInsets.all(10), child: CircularProgressIndicator(strokeWidth: 2)))
                            : IconButton.filled(
                                style: IconButton.styleFrom(backgroundColor: SchooKeepColors.primary),
                                icon: const RtlIcon(LucideIcons.send, size: 18, color: Colors.white),
                                tooltip: context.tr(en: 'Send', ar: 'إرسال'),
                                onPressed: _send,
                              ),
                      ],
                    ),
                  ),
            body: LoadView<ChatbotConversation>(
              builder: (context, c) => Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(c.subject ?? '—', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Row(children: [
                      Expanded(child: Text(c.parentName ?? '—', style: const TextStyle(color: SchooKeepColors.textSecondary))),
                      StatusPill(label: questionStatusLabel(context, c.status), color: questionStatusColor(c.status)),
                    ]),
                    const SizedBox(height: 14),
                    if (c.messages.isEmpty)
                      EmptyBox(icon: LucideIcons.messageCircle, title: context.tr(en: 'No messages yet', ar: 'لا توجد رسائل بعد')),
                    for (final m in c.messages) _QuestionBubble(message: m),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _QuestionBubble extends StatelessWidget {
  const _QuestionBubble({required this.message});

  final ChatbotMessage message;

  @override
  Widget build(BuildContext context) {
    final staff = message.sender == 'staff';
    final who = switch (message.sender) {
      'staff' => context.tr(en: 'School nurse', ar: 'ممرض/ة المدرسة'),
      'bot' => context.tr(en: 'Assistant', ar: 'المساعد'),
      _ => context.tr(en: 'Parent', ar: 'ولي الأمر'),
    };
    return SchooKeepCard(
      margin: EdgeInsetsDirectional.only(bottom: 10, start: staff ? 32 : 0, end: staff ? 0 : 32),
      color: staff ? SchooKeepColors.brandGreenLight : SchooKeepColors.surface,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$who · ${fmtDate(context, message.createdAt, withTime: true)}',
              style: const TextStyle(fontSize: 11, color: SchooKeepColors.textSecondary, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(message.body ?? '', style: const TextStyle(fontSize: 14, height: 1.4)),
        ],
      ),
    );
  }
}
