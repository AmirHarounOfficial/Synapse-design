import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/data_state.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/document.dart';
import '../../../data/repositories/document_repository.dart';
import '../cubit/document_review_queue_cubit.dart';
import '../widgets/nurse_ui.dart';

String documentTypeLabel(BuildContext context, String? type) => switch (type) {
      'prescription' => context.tr(en: 'Prescription', ar: 'وصفة طبية'),
      'vaccination' || 'immunization' => context.tr(en: 'Vaccination record', ar: 'سجل التطعيم'),
      'medical_report' => context.tr(en: 'Medical report', ar: 'تقرير طبي'),
      'consent' => context.tr(en: 'Consent form', ar: 'نموذج موافقة'),
      'insurance' => context.tr(en: 'Insurance card', ar: 'بطاقة التأمين'),
      _ => context.tr(en: 'Document', ar: 'مستند'),
    };

({String label, Color color}) documentStatus(BuildContext context, String? s) => switch (s) {
      'approved' => (label: context.tr(en: 'Approved', ar: 'معتمد'), color: SchooKeepColors.accent),
      'rejected' => (label: context.tr(en: 'Rejected', ar: 'مرفوض'), color: SchooKeepColors.error),
      'incomplete' => (label: context.tr(en: 'Incomplete', ar: 'غير مكتمل'), color: SchooKeepColors.warning),
      _ => (label: context.tr(en: 'To review', ar: 'بانتظار المراجعة'), color: SchooKeepColors.secondary),
    };

/// Documents uploaded by parents (prescriptions included), waiting for review.
class DocumentReviewQueueScreen extends StatelessWidget {
  const DocumentReviewQueueScreen({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
        create: (_) => DocumentReviewQueueCubit(sl<DocumentRepository>()),
        child: const _View(),
      );
}

class _View extends StatefulWidget {
  const _View();

  @override
  State<_View> createState() => _ViewState();
}

class _ViewState extends State<_View> {
  bool _pendingOnly = true;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<DocumentReviewQueueCubit>();
    return SchooKeepScaffold(
      roleContext: 'nurse',
      title: context.tr(en: 'Documents', ar: 'المستندات'),
      onBack: () => context.safeBack('/nurse/dashboard'),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: true, label: Text(context.tr(en: 'To review', ar: 'بانتظار المراجعة'))),
                ButtonSegment(value: false, label: Text(context.tr(en: 'All', ar: 'الكل'))),
              ],
              selected: {_pendingOnly},
              onSelectionChanged: (v) => setState(() => _pendingOnly = v.first),
            ),
            const SizedBox(height: 8),
            BlocBuilder<DocumentReviewQueueCubit, DataState<List<Document>>>(
              builder: (context, state) => NurseAsync<List<Document>>(
                state: state,
                onRetry: cubit.load,
                builder: (all) {
                  final docs = _pendingOnly ? all.where((d) => d.status == null || d.status == 'pending').toList() : all;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (docs.isEmpty)
                        NurseEmpty(
                          message: _pendingOnly
                              ? context.tr(en: 'Nothing to review.', ar: 'لا توجد مستندات للمراجعة.')
                              : context.tr(en: 'No documents yet.', ar: 'لا توجد مستندات بعد.'),
                          icon: LucideIcons.fileCheck,
                        ),
                      for (final d in docs)
                        Builder(builder: (context) {
                          final st = documentStatus(context, d.status);
                          return NurseTile(
                            leading: Icon(d.type == 'prescription' ? LucideIcons.pill : LucideIcons.fileText, color: SchooKeepColors.primary),
                            title: d.title?.isNotEmpty == true ? d.title! : documentTypeLabel(context, d.type),
                            subtitle: [
                              d.studentName ?? '#${d.studentId}',
                              documentTypeLabel(context, d.type),
                              nurseDate(d.createdAt?.toLocal()),
                            ].join(' · '),
                            trailing: NurseChip(st.label, color: st.color),
                            onTap: () async {
                              await context.push('/nurse/documents/review/${d.id}');
                              cubit.load();
                            },
                          );
                        }),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
