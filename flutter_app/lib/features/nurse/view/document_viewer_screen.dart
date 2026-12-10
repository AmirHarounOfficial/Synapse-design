import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/data_state.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/launch.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/document.dart';
import '../../../data/repositories/document_repository.dart';
import '../cubit/document_viewer_cubit.dart';
import '../widgets/nurse_ui.dart';
import 'document_review_queue_screen.dart';

/// One document from a parent (for example a prescription): details, the file,
/// and approve / reject with notes.
class DocumentViewerScreen extends StatelessWidget {
  const DocumentViewerScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) => BlocProvider(
        create: (_) => DocumentViewerCubit(sl<DocumentRepository>(), int.tryParse(id) ?? 0),
        child: const _View(),
      );
}

class _View extends StatefulWidget {
  const _View();

  @override
  State<_View> createState() => _ViewState();
}

class _ViewState extends State<_View> {
  bool _busy = false;

  static bool _isImage(String? url) {
    final u = (url ?? '').toLowerCase();
    return u.endsWith('.png') || u.endsWith('.jpg') || u.endsWith('.jpeg') || u.endsWith('.webp') || u.endsWith('.gif');
  }

  Future<void> _review(String status) async {
    final approve = status == 'approved';
    final notes = await nursePromptText(
      context,
      title: approve ? context.tr(en: 'Approve document', ar: 'اعتماد المستند') : context.tr(en: 'Reject document', ar: 'رفض المستند'),
      label: approve
          ? context.tr(en: 'Notes (optional)', ar: 'ملاحظات (اختياري)')
          : context.tr(en: 'What is wrong or missing (sent to the parent) *', ar: 'ما الخطأ أو الناقص (يُرسل إلى ولي الأمر) *'),
      required: !approve,
      confirmColor: approve ? SchooKeepColors.accent : SchooKeepColors.error,
      confirmLabel: approve ? context.tr(en: 'Approve', ar: 'اعتماد') : context.tr(en: 'Reject', ar: 'رفض'),
    );
    if (notes == null || !mounted) return;
    setState(() => _busy = true);
    final error = await context.read<DocumentViewerCubit>().review(status, notes: notes);
    if (!mounted) return;
    setState(() => _busy = false);
    nurseSnack(
      context,
      error ?? (approve ? context.tr(en: 'Document approved.', ar: 'تم اعتماد المستند.') : context.tr(en: 'Document rejected. The parent is told.', ar: 'تم رفض المستند وإبلاغ ولي الأمر.')),
      error: error != null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<DocumentViewerCubit>();
    return SchooKeepScaffold(
      roleContext: 'nurse',
      title: context.tr(en: 'Document', ar: 'المستند'),
      onBack: () => context.safeBack('/nurse/documents/review'),
      body: BlocBuilder<DocumentViewerCubit, DataState<Document>>(
        builder: (context, state) => NurseAsync<Document>(
          state: state,
          onRetry: cubit.load,
          builder: (d) {
            final st = documentStatus(context, d.status);
            final url = d.fileUrl ?? d.filePath;
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SchooKeepCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(d.title?.isNotEmpty == true ? d.title! : documentTypeLabel(context, d.type),
                                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                            ),
                            NurseChip(st.label, color: st.color),
                          ],
                        ),
                        const Divider(height: 20),
                        NurseKeyValue(context.tr(en: 'Student', ar: 'الطالب'), d.studentName ?? '#${d.studentId}'),
                        NurseKeyValue(context.tr(en: 'Type', ar: 'النوع'), documentTypeLabel(context, d.type)),
                        NurseKeyValue(context.tr(en: 'Uploaded', ar: 'تاريخ الرفع'), nurseDateTime(d.createdAt?.toLocal())),
                        NurseKeyValue(context.tr(en: 'Valid until', ar: 'صالح حتى'), d.expiryDate),
                        if (d.reviewedAt != null) NurseKeyValue(context.tr(en: 'Reviewed', ar: 'تمت المراجعة'), nurseDateTime(d.reviewedAt!.toLocal())),
                        if ((d.notes ?? '').isNotEmpty) NurseKeyValue(context.tr(en: 'Notes', ar: 'الملاحظات'), d.notes),
                      ],
                    ),
                  ),
                  if (d.studentId > 0)
                    TextButton.icon(
                      icon: const Icon(LucideIcons.user, size: 16),
                      label: Text(context.tr(en: 'Open health record', ar: 'فتح السجل الصحي')),
                      onPressed: () => context.push('/nurse/students/${d.studentId}'),
                    ),
                  NurseSectionTitle(context.tr(en: 'File', ar: 'الملف')),
                  if (url == null || url.isEmpty)
                    NurseEmpty(message: context.tr(en: 'No file attached.', ar: 'لا يوجد ملف مرفق.'))
                  else ...[
                    if (_isImage(url))
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: InteractiveViewer(
                          child: Image.network(
                            url,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => NurseEmpty(message: context.tr(en: 'The image could not be loaded.', ar: 'تعذر تحميل الصورة.')),
                          ),
                        ),
                      ),
                    SchooKeepCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          const Icon(LucideIcons.fileText, color: SchooKeepColors.primary),
                          const SizedBox(width: 8),
                          Expanded(child: SelectableText(url, style: const TextStyle(fontSize: 12))),
                          IconButton(
                            tooltip: context.tr(en: 'Open file', ar: 'فتح الملف'),
                            icon: const Icon(LucideIcons.externalLink, size: 18),
                            onPressed: () async {
                              if (await Launch.open(url)) return;
                              if (context.mounted) nurseSnack(context, context.tr(en: 'The file could not be opened. Copy the link instead.', ar: 'تعذّر فتح الملف. انسخي الرابط بدلاً من ذلك.'));
                            },
                          ),
                          IconButton(
                            tooltip: context.tr(en: 'Copy link', ar: 'نسخ الرابط'),
                            icon: const Icon(LucideIcons.copy, size: 18),
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(text: url));
                              if (context.mounted) nurseSnack(context, context.tr(en: 'Link copied. Open it in a browser.', ar: 'تم نسخ الرابط. افتحيه في المتصفح.'));
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (d.status == null || d.status == 'pending' || d.status == 'incomplete') ...[
                    const SizedBox(height: 16),
                    SchooKeepButton(
                      label: context.tr(en: 'Approve', ar: 'اعتماد'),
                      icon: LucideIcons.checkCircle,
                      onPressed: _busy ? null : () => _review('approved'),
                    ),
                    const SizedBox(height: 8),
                    SchooKeepButton(
                      label: context.tr(en: 'Reject', ar: 'رفض'),
                      icon: LucideIcons.xCircle,
                      variant: SchooKeepButtonVariant.danger,
                      onPressed: _busy ? null : () => _review('rejected'),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
