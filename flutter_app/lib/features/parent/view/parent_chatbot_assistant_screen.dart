import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/jo_tokens.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/localization/locale_cubit.dart';
import '../../../core/storage/chat_storage_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/repositories/chatbot_repository.dart';
import 'package:schookeep/core/router/safe_back.dart';

/// The SchooKeep AI assistant, opened from the floating button on every role's
/// screens (`SchooKeepScaffold`) and from the parent's Chat tab.
///
/// The app never talks to an AI provider and holds no AI key: every question
/// goes to the server (`ChatbotRepository.ask` → `POST /chatbot/ask`), which
/// holds the key and decides the role from the signed-in account. [role] is
/// only used to keep each role's saved chats apart on this device.
class ParentChatbotAssistantScreen extends StatefulWidget {
  const ParentChatbotAssistantScreen({super.key, this.role = 'parent'});

  final String role;

  @override
  State<ParentChatbotAssistantScreen> createState() =>
      _ParentChatbotAssistantScreenState();
}

class _ParentChatbotAssistantScreenState
    extends State<ParentChatbotAssistantScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ChatbotRepository _chatbot = sl<ChatbotRepository>();

  late ChatStorageService _storage;
  FlutterChatThread? _currentThread;
  List<FlutterChatThread> _threads = [];
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _initStorage();
  }

  Future<void> _initStorage() async {
    final prefs = await SharedPreferences.getInstance();
    _storage = ChatStorageService(prefs);
    _reloadThreads();
  }

  void _reloadThreads() {
    final isRTL = context.read<LocaleCubit>().state.isRTL;
    final loaded = _storage.getThreads(role: widget.role);
    setState(() {
      _threads = loaded;
      if (loaded.isNotEmpty) {
        _currentThread = loaded.first;
      } else {
        _currentThread = _storage.createNewThread(role: widget.role, isRTL: isRTL);
        _threads = [_currentThread!];
      }
    });
  }

  void _handleNewChat() {
    final isRTL = context.read<LocaleCubit>().state.isRTL;
    final newThread = _storage.createNewThread(role: widget.role, isRTL: isRTL);
    setState(() {
      _currentThread = newThread;
      _threads = _storage.getThreads(role: widget.role);
    });
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
  }

  void _handleSelectThread(FlutterChatThread thread) {
    setState(() {
      _currentThread = thread;
    });
    Navigator.of(context).pop();
  }

  void _handleDeleteThread(String id) {
    _storage.deleteThread(id);
    final loaded = _storage.getThreads(role: widget.role);
    final isRTL = context.read<LocaleCubit>().state.isRTL;
    setState(() {
      _threads = loaded;
      if (_currentThread?.id == id) {
        if (loaded.isNotEmpty) {
          _currentThread = loaded.first;
        } else {
          _currentThread = _storage.createNewThread(role: widget.role, isRTL: isRTL);
          _threads = [_currentThread!];
        }
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _now() {
    final local = DateTime.now().toLocal();
    final h = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final m = local.minute.toString().padLeft(2, '0');
    final period = local.hour < 12 ? 'AM' : 'PM';
    return '$h:$m $period';
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });
  }

  Future<void> _handleSend() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending || _currentThread == null) return;

    // History sent to the server: earlier turns only (the welcome line is local).
    final history = _currentThread!.messages
        .skip(1)
        .map((m) => {'role': m.isBot ? 'assistant' : 'user', 'content': m.text})
        .toList();

    _controller.clear();
    final userMsg = FlutterChatMessage(
      id: 'local-${DateTime.now().millisecondsSinceEpoch}',
      text: text,
      isBot: false,
      timestamp: _now(),
    );

    setState(() {
      _sending = true;
      _currentThread!.messages.add(userMsg);
      if (_currentThread!.messages.length <= 2) {
        _currentThread!.title = text.length > 30 ? '${text.substring(0, 30)}...' : text;
      }
      _currentThread!.updatedAt = DateTime.now().toIso8601String();
    });
    _storage.saveThread(_currentThread!);
    _scrollToBottom();

    try {
      final reply = await _chatbot.ask(text, history: history);
      if (!mounted) return;
      final botMsg = FlutterChatMessage(
        id: 'ai-${DateTime.now().millisecondsSinceEpoch}',
        text: reply.trim().isEmpty
            ? context.trRead(
                en: 'The assistant did not answer. Please try again.',
                ar: 'لم يُجب المساعد. يرجى المحاولة مرة أخرى.')
            : reply.trim(),
        isBot: true,
        timestamp: _now(),
      );
      setState(() {
        _currentThread!.messages.add(botMsg);
        _currentThread!.updatedAt = DateTime.now().toIso8601String();
      });
      _storage.saveThread(_currentThread!);
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ChatbotRepository.messageFor(e))),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRTL = context.isRTL;

    return SafeArea(
      child: Scaffold(
      key: _scaffoldKey,
      backgroundColor: SchooKeepColors.background,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: SchooKeepAppBar(
        onBack: () => context.safeBack(),
        titleWidget: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                color: SchooKeepColors.primary,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: ClipOval(
                child: Image.asset(
                  'assets/icon.png',
                  width: 32,
                  height: 32,
                  fit: BoxFit.cover,
                  errorBuilder: (ctx, err, stack) => const Text('S',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.white)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isRTL ? 'مساعد سكوكيب الذكي' : 'SchooKeep AI',
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: SchooKeepColors.textPrimary),
                ),
                Text(
                  isRTL ? 'يجيب عبر خادم المدرسة' : 'Answers through the school server',
                  style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: SchooKeepColors.primary),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            icon: const Icon(LucideIcons.history,
                size: 22, color: SchooKeepColors.textPrimary),
            tooltip: isRTL ? 'المحادثات المحفوظة' : 'Chat History',
          ),
          IconButton(
            onPressed: _handleNewChat,
            icon: const Icon(LucideIcons.plusCircle,
                size: 22, color: SchooKeepColors.primary),
            tooltip: isRTL ? 'محادثة جديدة' : 'New Chat',
          ),
        ],
      ),
    ),
      drawer: _buildHistoryDrawer(isRTL),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: const BoxDecoration(
              color: SchooKeepColors.background,
              border: Border(top: BorderSide(color: SchooKeepColors.border)),
            ),
            child: Text(
              isRTL
                  ? 'المساعد الذكي يقدم معلومات إرشادية ولا يغني عن الاستشارة الطبية. في الطوارئ اتصل بـ ${JoTokens.emergencyNumber}.'
                  : 'The assistant gives general guidance and does not replace medical advice. In an emergency call ${JoTokens.emergencyNumber}.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 11, color: SchooKeepColors.textSecondary),
            ),
          ),
          Container(
            color: SchooKeepColors.surface,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 52),
                    child: TextField(
                      controller: _controller,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _handleSend(),
                      style: const TextStyle(fontSize: 15),
                      decoration: InputDecoration(
                        hintText:
                            isRTL ? 'اكتب رسالتك لـ SchooKeep AI...' : 'Type a message for SchooKeep AI...',
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide:
                              const BorderSide(color: SchooKeepColors.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide:
                              const BorderSide(color: SchooKeepColors.primary),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Opacity(
                  opacity: _controller.text.trim().isEmpty || _sending ? 0.4 : 1,
                  child: Material(
                    color: SchooKeepColors.primary,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _controller.text.trim().isEmpty || _sending
                          ? null
                          : _handleSend,
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: _sending
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(LucideIcons.send,
                                size: 20, color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.separated(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: (_currentThread?.messages.length ?? 0) + (_sending ? 1 : 0),
              separatorBuilder: (_, _) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final msgs = _currentThread?.messages ?? [];
                if (index < msgs.length) {
                  return _bubble(msgs[index]);
                }
                return _thinkingIndicator(isRTL);
              },
            ),
          ),
        ],
      ),
    ));
  }

  Widget _buildHistoryDrawer(bool isRTL) {
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: SchooKeepColors.surface,
                border: Border(bottom: BorderSide(color: SchooKeepColors.border)),
              ),
              child: Row(
                children: [
                  const Icon(LucideIcons.history, color: SchooKeepColors.primary, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    isRTL ? 'المحادثات المحفوظة' : 'Saved Chats',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _handleNewChat,
                  icon: const Icon(LucideIcons.plus, size: 18),
                  label: Text(isRTL ? 'بدء محادثة جديدة' : 'Start New Chat'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SchooKeepColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _threads.isEmpty
                  ? Center(
                      child: Text(
                        isRTL ? 'لا توجد محادثات' : 'No saved chats',
                        style: const TextStyle(color: SchooKeepColors.textSecondary),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _threads.length,
                      itemBuilder: (context, index) {
                        final thread = _threads[index];
                        final isSelected = _currentThread?.id == thread.id;
                        return ListTile(
                          selected: isSelected,
                          selectedTileColor: const Color(0xFFEFF6FF),
                          leading: Icon(
                            LucideIcons.messageSquare,
                            color: isSelected ? SchooKeepColors.primary : SchooKeepColors.textSecondary,
                            size: 18,
                          ),
                          title: Text(
                            thread.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              color: isSelected ? SchooKeepColors.primary : SchooKeepColors.textPrimary,
                            ),
                          ),
                          trailing: IconButton(
                            icon: const Icon(LucideIcons.trash2, size: 16, color: Colors.grey),
                            onPressed: () => _handleDeleteThread(thread.id),
                          ),
                          onTap: () => _handleSelectThread(thread),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _thinkingIndicator(bool isRTL) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 4),
          width: 32,
          height: 32,
          decoration: const BoxDecoration(
            color: Color(0xFFEFF6FF),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: const Icon(LucideIcons.sparkles,
              size: 16, color: SchooKeepColors.primary),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: SchooKeepColors.border),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: SchooKeepColors.primary,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                isRTL ? 'يفكر SchooKeep AI في الإجابة...' : 'SchooKeep AI is thinking...',
                style: const TextStyle(
                  fontSize: 13,
                  fontStyle: FontStyle.italic,
                  color: SchooKeepColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bubble(FlutterChatMessage msg) {
    final isRTL = context.isRTL;

    final bubble = Column(
      crossAxisAlignment:
          msg.isBot ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      children: [
        // Collapsible AI Reasoning / Thought Process Box (if available)
        if (msg.isBot && msg.reasoning != null && msg.reasoning!.isNotEmpty) ...[
          GestureDetector(
            onTap: () {
              setState(() {
                msg.showThinking = !msg.showThinking;
              });
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(LucideIcons.brain, size: 14, color: Color(0xFF64748B)),
                      const SizedBox(width: 6),
                      Text(
                        isRTL ? 'عملية التفكير الذكي' : 'Thought Process',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF475569),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        msg.showThinking
                            ? LucideIcons.chevronUp
                            : LucideIcons.chevronDown,
                        size: 14,
                        color: const Color(0xFF64748B),
                      ),
                    ],
                  ),
                  if (msg.showThinking) ...[
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: Text(
                        msg.reasoning!,
                        style: const TextStyle(
                          fontSize: 12,
                          fontFamily: 'monospace',
                          height: 1.4,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],

        // Message Content Bubble
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: msg.isBot ? SchooKeepColors.surface : SchooKeepColors.primary,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(msg.isBot ? 4 : 18),
              bottomRight: Radius.circular(msg.isBot ? 18 : 4),
            ),
            border: msg.isBot
                ? Border.all(color: SchooKeepColors.border)
                : null,
          ),
          child: _buildFormattedMessage(msg),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(msg.timestamp,
              style: const TextStyle(
                  fontSize: 11, color: SchooKeepColors.textSecondary)),
        ),
      ],
    );

    return Row(
      mainAxisAlignment:
          msg.isBot ? MainAxisAlignment.start : MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (msg.isBot) ...[
          Container(
            margin: const EdgeInsets.only(top: 4),
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              color: Color(0xFFEFF6FF),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(LucideIcons.sparkles,
                size: 16, color: SchooKeepColors.primary),
          ),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.75),
            child: bubble,
          ),
        ),
      ],
    );
  }

  Widget _buildFormattedMessage(FlutterChatMessage msg) {
    final lines = msg.text.split('\n');
    final textColor = msg.isBot ? SchooKeepColors.textPrimary : Colors.white;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final line in lines) ...[
          if (line.trim().isEmpty)
            const SizedBox(height: 6)
          else ...[
            _buildFormattedLine(line.trim(), msg.isBot, textColor),
          ],
        ],
      ],
    );
  }

  Widget _buildFormattedLine(String line, bool isBot, Color defaultTextColor) {
    final isBullet = line.startsWith('- ') || line.startsWith('* ') || line.startsWith('• ');
    final rawText = isBullet ? line.substring(2).trim() : line;

    final parts = rawText.split(RegExp(r'(\*\*.*?\*\*)'));
    final List<TextSpan> spans = [];

    for (final part in parts) {
      if (part.startsWith('**') && part.endsWith('**')) {
        spans.add(TextSpan(
          text: part.substring(2, part.length - 2),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: defaultTextColor,
          ),
        ));
      } else {
        spans.add(TextSpan(
          text: part,
          style: TextStyle(color: defaultTextColor),
        ));
      }
    }

    final richText = RichText(
      text: TextSpan(
        style: TextStyle(fontSize: 15, height: 1.4, color: defaultTextColor),
        children: spans,
      ),
    );

    if (isBullet) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 8, right: 6, left: 6),
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: isBot ? SchooKeepColors.primary : Colors.white,
                shape: BoxShape.circle,
              ),
            ),
            Expanded(child: richText),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: richText,
    );
  }
}
