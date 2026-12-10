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
import '../../../data/models/medication.dart';
import '../../../data/repositories/medication_repository.dart';
import '../../../data/repositories/student_repository.dart';
import '../cubit/medication_list_cubit.dart';
import '../widgets/nurse_ui.dart';

/// Student medications at or below their low-supply level, with a button to
/// ask the parents for more.
class LowSupplyAlertScreen extends StatelessWidget {
  const LowSupplyAlertScreen({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
        create: (_) => MedicationListCubit(sl<MedicationRepository>(), sl<StudentRepository>()),
        child: const _View(),
      );
}

class _View extends StatefulWidget {
  const _View();

  @override
  State<_View> createState() => _ViewState();
}

class _ViewState extends State<_View> {
  final Set<int> _notified = {};
  int? _busyId;

  Future<void> _notify(Medication m) async {
    setState(() => _busyId = m.id);
    try {
      await sl<MedicationRepository>().notifyLowSupply(m.id);
      if (!mounted) return;
      setState(() => _notified.add(m.id));
      nurseSnack(context, context.tr(en: 'The parents were told.', ar: 'تم إبلاغ ولي الأمر.'));
    } catch (e) {
      if (mounted) nurseSnack(context, MedicationRepository.messageFor(e), error: true);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<MedicationListCubit>();
    return SchooKeepScaffold(
      roleContext: 'nurse',
      title: context.tr(en: 'Low supply', ar: 'كمية منخفضة'),
      onBack: () => context.safeBack('/nurse/medications'),
      body: BlocBuilder<MedicationListCubit, DataState<MedicationGroups>>(
        builder: (context, state) => NurseAsync<MedicationGroups>(
          state: state,
          onRetry: cubit.load,
          builder: (g) {
            final low = g.all.where((m) => m.isLowSupply && !m.isDeclined).toList();
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  NurseBanner(
                    text: context.tr(
                      en: 'The parents receive a notification asking them to send more of the medication to school.',
                      ar: 'يصل إشعار إلى ولي الأمر يطلب منه إرسال كمية إضافية من الدواء إلى المدرسة.',
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (low.isEmpty)
                    NurseEmpty(message: context.tr(en: 'No medication is running low.', ar: 'لا يوجد دواء على وشك النفاد.'), icon: LucideIcons.package),
                  for (final m in low)
                    NurseTile(
                      accent: SchooKeepColors.warning,
                      leading: const Icon(LucideIcons.packageMinus, color: SchooKeepColors.warning),
                      title: '${nurseName(context, m.name, m.nameAr)} ${m.dosage ?? ''}',
                      subtitle: [
                        if (g.students[m.studentId] != null) nurseName(context, g.students[m.studentId]!.name, g.students[m.studentId]!.nameAr),
                        context.tr(en: 'Left: ${m.supplyCount}', ar: 'المتبقي: ${m.supplyCount}'),
                      ].join(' · '),
                      onTap: () => context.push('/nurse/medications/${m.id}'),
                      trailing: _notified.contains(m.id)
                          ? const Icon(LucideIcons.checkCircle, color: SchooKeepColors.accent)
                          : TextButton(
                              onPressed: _busyId == null ? () => _notify(m) : null,
                              child: Text(context.tr(en: 'Notify', ar: 'إبلاغ')),
                            ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
