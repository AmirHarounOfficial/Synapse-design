import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/api_error.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/auth_user.dart';
import '../../../data/repositories/document_repository.dart';
import '../widgets/labels.dart';
import '../widgets/parent_ui.dart';
import '../widgets/pick_file.dart';

/// `/parent/app/documents/upload`: upload a document for the selected child.
class ParentDocumentUploadScreen extends StatelessWidget {
  const ParentDocumentUploadScreen({super.key});

  @override
  Widget build(BuildContext context) => ParentPage(
        title: context.tr(en: 'Upload a document', ar: 'رفع مستند'),
        onBack: () => context.safeBack('/parent/app/health?tab=documents'),
        body: ChildScope(
          builder: (context, child) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
            children: [
              DocumentUploadForm(child: child, onUploaded: () => context.safeBack('/parent/app/health?tab=documents')),
            ],
          ),
        ),
      );
}

/// The upload form, also used in onboarding.
class DocumentUploadForm extends StatefulWidget {
  const DocumentUploadForm({super.key, required this.child, required this.onUploaded, this.submitLabel});

  final ChildSummary child;
  final VoidCallback onUploaded;
  final String? submitLabel;

  @override
  State<DocumentUploadForm> createState() => _DocumentUploadFormState();
}

class _DocumentUploadFormState extends State<DocumentUploadForm> {
  String _type = 'vaccination';
  final _title = TextEditingController();
  DateTime? _expiry;
  PickedFile? _file;
  double? _progress;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final f = await pickDocumentFile(context);
    if (f == null || !mounted) return;
    if (f.bytes.length > maxUploadBytes) {
      showSnack(context, context.trRead(en: 'The file is larger than 10 MB.', ar: 'حجم الملف أكبر من 10 ميغابايت.'), error: true);
      return;
    }
    setState(() => _file = f);
  }

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 10),
      initialDate: _expiry ?? DateTime(now.year + 1, now.month, now.day),
    );
    if (d != null) setState(() => _expiry = d);
  }

  Future<void> _upload() async {
    if (_file == null) return;
    setState(() => _progress = 0);
    try {
      await sl<DocumentRepository>().uploadBytes(
        bytes: _file!.bytes,
        filename: _file!.name,
        studentId: widget.child.id,
        type: _type,
        title: _title.text.trim().isEmpty ? null : _title.text.trim(),
        expiryDate: _expiry == null
            ? null
            : '${_expiry!.year}-${_expiry!.month.toString().padLeft(2, '0')}-${_expiry!.day.toString().padLeft(2, '0')}',
        onProgress: (sent, total) {
          if (mounted && total > 0) setState(() => _progress = sent / total);
        },
      );
      if (!mounted) return;
      showSnack(context, context.trRead(en: 'Uploaded. The nurse will review it.', ar: 'تم الرفع. ستراجعه الممرضة.'));
      widget.onUploaded();
    } catch (e) {
      if (mounted) showSnack(context, apiErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _progress != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NoticeBox(
          icon: LucideIcons.user,
          text: context.tr(
            en: 'For ${childName(context, widget.child)}. Only the school nurse sees your documents.',
            ar: 'لـ ${childName(context, widget.child)}. لا يرى مستنداتك سوى ممرضة المدرسة.',
          ),
        ),
        DropdownButtonFormField<String>(
          initialValue: _type,
          isExpanded: true,
          decoration: fieldDecoration(context.tr(en: 'Type of document', ar: 'نوع المستند')),
          items: [
            for (final t in documentTypes) DropdownMenuItem(value: t.value, child: Text(context.tr(en: t.en, ar: t.ar))),
          ],
          onChanged: (v) => setState(() => _type = v ?? 'other'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _title,
          decoration: fieldDecoration(context.tr(en: 'Title (optional)', ar: 'العنوان (اختياري)')),
        ),
        const SizedBox(height: 12),
        SchooKeepCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(LucideIcons.calendar, color: SchooKeepColors.primary),
            title: Text(context.tr(en: 'Expiry date (optional)', ar: 'تاريخ الانتهاء (اختياري)')),
            subtitle: Text(_expiry == null ? context.tr(en: 'None', ar: 'لا يوجد') : fmtDate(_expiry)),
            trailing: _expiry == null
                ? null
                : IconButton(onPressed: () => setState(() => _expiry = null), icon: const Icon(LucideIcons.x, size: 18)),
            onTap: _pickExpiry,
          ),
        ),
        const SizedBox(height: 12),
        FilePickField(
          file: _file,
          onPick: busy ? () {} : _pick,
          onClear: busy ? null : () => setState(() => _file = null),
          label: context.tr(en: 'Choose the file', ar: 'اختيار الملف'),
        ),
        if (busy) ...[
          const SizedBox(height: 12),
          LinearProgressIndicator(value: _progress, color: SchooKeepColors.primary),
        ],
        const SizedBox(height: 16),
        SchooKeepButton(
          label: busy
              ? context.tr(en: 'Uploading…', ar: 'جارٍ الرفع…')
              : widget.submitLabel ?? context.tr(en: 'Upload', ar: 'رفع'),
          icon: LucideIcons.upload,
          enabled: _file != null && !busy,
          onPressed: _file != null && !busy ? _upload : null,
        ),
      ],
    );
  }
}
