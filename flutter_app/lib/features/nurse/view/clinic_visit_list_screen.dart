import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/data_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/clinic_visit.dart';
import '../../../data/repositories/clinic_repository.dart';
import '../cubit/clinic_visit_list_cubit.dart';
import '../widgets/nurse_ui.dart';

String clinicSeverityLabel(BuildContext context, String? s) => switch (s) {
      'low' => context.tr(en: 'Low', ar: 'منخفضة'),
      'medium' => context.tr(en: 'Medium', ar: 'متوسطة'),
      'high' => context.tr(en: 'High', ar: 'عالية'),
      'critical' => context.tr(en: 'Critical', ar: 'حرجة'),
      _ => context.tr(en: 'Not set', ar: 'غير محددة'),
    };

Color clinicSeverityColor(String? s) => switch (s) {
      'critical' || 'high' => SchooKeepColors.error,
      'medium' => SchooKeepColors.warning,
      _ => SchooKeepColors.accent,
    };

String clinicOutcomeLabel(BuildContext context, String? o) => switch (o) {
      'returned_to_class' => context.tr(en: 'Back to class', ar: 'عاد إلى الصف'),
      'resting' => context.tr(en: 'Resting in the clinic', ar: 'يستريح في العيادة'),
      'sent_home' => context.tr(en: 'Sent home', ar: 'أُرسل إلى المنزل'),
      'referred_to_hospital' => context.tr(en: 'Referred to a doctor / hospital', ar: 'أُحيل إلى طبيب / مستشفى'),
      'ambulance_called' => context.tr(en: 'Ambulance called', ar: 'تم طلب الإسعاف'),
      null || '' => context.tr(en: 'Open', ar: 'مفتوحة'),
      _ => o,
    };

const clinicOutcomes = ['returned_to_class', 'resting', 'sent_home', 'referred_to_hospital', 'ambulance_called'];

/// Clinic tab: visits (today or all), plus new visit, consents, escalation and the gate.
class ClinicVisitListScreen extends StatelessWidget {
  const ClinicVisitListScreen({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
        create: (_) => ClinicVisitListCubit(sl<ClinicRepository>(), date: nurseToday()),
        child: const _View(),
      );
}

class _View extends StatefulWidget {
  const _View();

  @override
  State<_View> createState() => _ViewState();
}

class _ViewState extends State<_View> {
  bool _todayOnly = true;

  void _reload() => context.read<ClinicVisitListCubit>().load(date: _todayOnly ? nurseToday() : null);

  @override
  Widget build(BuildContext context) {
    Widget shortcut(IconData icon, String label, String path, {Color color = SchooKeepColors.primary}) => Expanded(
          child: SchooKeepCard(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            onTap: () async {
              await context.push(path);
              if (mounted) _reload();
            },
            child: Column(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(height: 4),
                Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        );
    return SchooKeepScaffold(
      reserveBottomNav: true,
      roleContext: 'nurse',
      title: context.tr(en: 'Clinic', ar: 'العيادة'),
      bottomBar: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SchooKeepButton(
          label: context.tr(en: 'New clinic visit', ar: 'زيارة عيادة جديدة'),
          icon: LucideIcons.plus,
          onPressed: () async {
            await context.push('/nurse/clinic/new-visit');
            if (mounted) _reload();
          },
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                shortcut(LucideIcons.siren, context.tr(en: 'Emergency', ar: 'طوارئ'), '/nurse/clinic/emergency-escalation', color: SchooKeepColors.error),
                const SizedBox(width: 6),
                shortcut(LucideIcons.shieldAlert, context.tr(en: 'Consents', ar: 'الموافقات'), '/nurse/clinic/emergency-consent', color: SchooKeepColors.warning),
                const SizedBox(width: 6),
                shortcut(LucideIcons.doorOpen, context.tr(en: 'Early dismissals', ar: 'الانصراف المبكر'), '/nurse/early-dismissals'),
                const SizedBox(width: 6),
                shortcut(LucideIcons.qrCode, context.tr(en: 'Gate', ar: 'البوابة'), '/nurse/gate'),
              ],
            ),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: true, label: Text(context.tr(en: 'Today', ar: 'اليوم'))),
                ButtonSegment(value: false, label: Text(context.tr(en: 'All visits', ar: 'كل الزيارات'))),
              ],
              selected: {_todayOnly},
              onSelectionChanged: (v) {
                setState(() => _todayOnly = v.first);
                _reload();
              },
            ),
            const SizedBox(height: 8),
            BlocBuilder<ClinicVisitListCubit, DataState<List<ClinicVisit>>>(
              builder: (context, state) => NurseAsync<List<ClinicVisit>>(
                state: state,
                onRetry: _reload,
                builder: (visits) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (visits.isEmpty)
                      NurseEmpty(
                        message: _todayOnly
                            ? context.tr(en: 'No clinic visits today.', ar: 'لا توجد زيارات اليوم.')
                            : context.tr(en: 'No clinic visits yet.', ar: 'لا توجد زيارات بعد.'),
                        icon: LucideIcons.stethoscope,
                      ),
                    for (final v in visits)
                      NurseTile(
                        accent: v.isEmergency ? SchooKeepColors.error : null,
                        leading: Icon(v.isEmergency ? LucideIcons.siren : LucideIcons.stethoscope,
                            color: v.isEmergency ? SchooKeepColors.error : SchooKeepColors.primary),
                        title: '${nurseName(context, v.studentName, v.studentNameAr)} · ${nurseName(context, v.reason, v.reasonAr)}',
                        subtitle: [
                          _todayOnly ? nurseTime(v.visitedAt?.toLocal()) : nurseDateTime(v.visitedAt?.toLocal()),
                          clinicOutcomeLabel(context, v.outcome),
                        ].join(' · '),
                        trailing: NurseChip(clinicSeverityLabel(context, v.severity), color: clinicSeverityColor(v.severity)),
                        onTap: () async {
                          await context.push('/nurse/clinic/visit/${v.id}');
                          if (mounted) _reload();
                        },
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
