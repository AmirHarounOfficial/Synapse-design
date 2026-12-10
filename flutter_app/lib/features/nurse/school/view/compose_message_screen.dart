import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/parent_account.dart';
import '../../../../data/repositories/message_repository.dart';
import '../widgets/school_widgets.dart';
import 'students_screen.dart';

/// `/nurse/school/messages/compose`: write to one person, all parents, all
/// drivers, the parents of a grade, or everyone. Pops `true` when sent.
class SchoolComposeMessageScreen extends StatefulWidget {
  const SchoolComposeMessageScreen({super.key});

  @override
  State<SchoolComposeMessageScreen> createState() => _SchoolComposeMessageScreenState();
}

class _SchoolComposeMessageScreenState extends State<SchoolComposeMessageScreen> {
  final _form = GlobalKey<FormState>();
  final _subject = TextEditingController();
  final _body = TextEditingController();

  /// person | all_parents | all_drivers | grade | all_school
  String _audience = 'all_parents';
  String _category = 'general';
  String? _grade;
  MessageRecipient? _recipient;

  List<MessageRecipient>? _recipients;
  String? _recipientsError;
  bool _sending = false;

  @override
  void dispose() {
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _loadRecipients() async {
    setState(() => _recipientsError = null);
    try {
      final list = await sl<MessageRepository>().recipients();
      if (mounted) setState(() => _recipients = list);
    } catch (e) {
      if (mounted) setState(() => _recipientsError = MessageRepository.messageFor(e));
    }
  }

  Future<void> _pickRecipient() async {
    if (_recipients == null) await _loadRecipients();
    if (!mounted || _recipients == null) return;
    final picked = await showModalBottomSheet<MessageRecipient>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SchooKeepColors.surface,
      builder: (ctx) => FractionallySizedBox(heightFactor: 0.8, child: _RecipientPicker(recipients: _recipients!)),
    );
    if (picked != null) setState(() => _recipient = picked);
  }

  Future<void> _send() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    if (_audience == 'person' && _recipient == null) {
      showSnack(context, context.trRead(en: 'Choose who to write to', ar: 'اختر المرسل إليه'), error: true);
      return;
    }
    if (_audience == 'grade' && _grade == null) {
      showSnack(context, context.trRead(en: 'Choose the grade', ar: 'اختر الصف'), error: true);
      return;
    }
    setState(() => _sending = true);
    try {
      final repo = sl<MessageRepository>();
      if (_audience == 'person') {
        await repo.send(
          subject: _subject.text.trim(),
          body: _body.text.trim(),
          category: _category,
          recipientType: 'individual',
          recipientId: _recipient!.id,
        );
      } else {
        await repo.send(
          subject: _subject.text.trim(),
          body: _body.text.trim(),
          category: _category,
          recipientType: 'sector',
          targetSector: _audience == 'grade' ? 'grade_$_grade' : _audience,
        );
      }
      if (!mounted) return;
      showSnack(context, context.trRead(en: 'Message sent', ar: 'تم إرسال الرسالة'));
      context.pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        showSnack(context, MessageRepository.messageFor(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SchoolPage(
      title: context.tr(en: 'New message', ar: 'رسالة جديدة'),
      bottomBar: BottomAction(label: context.tr(en: 'Send', ar: 'إرسال'), icon: LucideIcons.send, busy: _sending, onPressed: _send),
      body: Form(
        key: _form,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _label(context.tr(en: 'To', ar: 'إلى')),
              ChoiceRow<String>(
                options: [
                  ('all_parents', context.tr(en: 'All parents', ar: 'كل أولياء الأمور')),
                  ('grade', context.tr(en: 'Parents of a grade', ar: 'أولياء أمور صف')),
                  ('all_drivers', context.tr(en: 'All bus drivers', ar: 'كل سائقي الحافلات')),
                  ('all_school', context.tr(en: 'Everyone', ar: 'الجميع')),
                  ('person', context.tr(en: 'One person', ar: 'شخص واحد')),
                ],
                selected: _audience,
                onSelected: (v) => setState(() => _audience = v),
              ),
              const SizedBox(height: 14),
              if (_audience == 'grade')
                LabeledDropdown<String>(
                  label: context.tr(en: 'Grade', ar: 'الصف'),
                  value: _grade,
                  items: [for (final g in schoolGrades) DropdownMenuItem(value: g, child: Text(gradeLabel(context, g)))],
                  onChanged: (v) => setState(() => _grade = v),
                ),
              if (_audience == 'person') ...[
                OutlinedButton.icon(
                  onPressed: _pickRecipient,
                  icon: const Icon(LucideIcons.user, size: 16),
                  label: Text(_recipient == null
                      ? context.tr(en: 'Choose a person', ar: 'اختر شخصاً')
                      : '${_recipient!.name} · ${roleLabel(context, _recipient!.role)}'),
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44), alignment: AlignmentDirectional.centerStart),
                ),
                if (_recipientsError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(_recipientsError!, style: const TextStyle(fontSize: 12, color: SchooKeepColors.error)),
                  ),
                const SizedBox(height: 14),
              ],
              _label(context.tr(en: 'Category', ar: 'التصنيف')),
              ChoiceRow<String>(
                options: [for (final c in ['general', 'health', 'attendance', 'transport', 'urgent']) (c, messageCategoryLabel(context, c))],
                selected: _category,
                onSelected: (v) => setState(() => _category = v),
              ),
              const SizedBox(height: 14),
              LabeledField(
                label: context.tr(en: 'Subject', ar: 'الموضوع'),
                controller: _subject,
                validator: (v) => (v == null || v.trim().isEmpty) ? context.trRead(en: 'Enter a subject', ar: 'أدخل الموضوع') : null,
              ),
              LabeledField(
                label: context.tr(en: 'Message', ar: 'نص الرسالة'),
                controller: _body,
                maxLines: 8,
                validator: (v) => (v == null || v.trim().isEmpty) ? context.trRead(en: 'Write the message', ar: 'اكتب الرسالة') : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: SchooKeepColors.textPrimary)),
      );
}

class _RecipientPicker extends StatefulWidget {
  const _RecipientPicker({required this.recipients});

  final List<MessageRecipient> recipients;

  @override
  State<_RecipientPicker> createState() => _RecipientPickerState();
}

class _RecipientPickerState extends State<_RecipientPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = _q.toLowerCase();
    final list = widget.recipients
        .where((r) => q.isEmpty || r.name.toLowerCase().contains(q) || r.childNames.any((c) => c.toLowerCase().contains(q)))
        .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: SearchField(
              hint: context.tr(en: 'Search by name or child', ar: 'ابحث بالاسم أو باسم الطالب'),
              onChanged: (v) => setState(() => _q = v.trim()),
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? EmptyBox(icon: LucideIcons.searchX, title: context.tr(en: 'No one found', ar: 'لا نتائج'))
                : ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (ctx, i) {
                      final r = list[i];
                      return ListTile(
                        leading: Icon(r.role == 'bus_driver' ? LucideIcons.bus : LucideIcons.user, color: SchooKeepColors.primary),
                        title: Text(r.name),
                        subtitle: Text([roleLabel(context, r.role), ...r.childNames].join(' · ')),
                        onTap: () => Navigator.of(context).pop(r),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
