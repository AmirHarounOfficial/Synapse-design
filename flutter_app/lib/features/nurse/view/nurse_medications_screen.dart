import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/data_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/medication.dart';
import '../../../data/repositories/medication_repository.dart';
import '../../../data/repositories/student_repository.dart';
import '../cubit/medication_list_cubit.dart';
import '../widgets/medication_status.dart';
import '../widgets/nurse_ui.dart';

/// Medications tab: every medication grouped by its place in the hand-off
/// (parent approves with the prescription → nurse checks → active).
class NurseMedicationsScreen extends StatelessWidget {
  const NurseMedicationsScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      BlocProvider(create: (_) => MedicationListCubit(sl<MedicationRepository>(), sl<StudentRepository>()), child: const _View());
}

class _View extends StatefulWidget {
  const _View();

  @override
  State<_View> createState() => _ViewState();
}

class _ViewState extends State<_View> {
  String _query = '';

  bool _matches(MedicationGroups g, Medication m) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    final s = g.students[m.studentId];
    return m.name.toLowerCase().contains(q) ||
        (m.nameAr ?? '').contains(q) ||
        (s?.name.toLowerCase().contains(q) ?? false) ||
        (s?.nameAr ?? '').contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<MedicationListCubit>();
    return SchooKeepScaffold(
      reserveBottomNav: true,
      roleContext: 'nurse',
      title: context.tr(en: 'Medications', ar: 'الأدوية'),
      actions: [
        IconButton(
          tooltip: context.tr(en: "Today's doses", ar: 'جرعات اليوم'),
          icon: const Icon(LucideIcons.clock, size: 20),
          onPressed: () => context.push('/nurse/daily-doses'),
        ),
        IconButton(
          tooltip: context.tr(en: 'Low supply', ar: 'كمية منخفضة'),
          icon: const Icon(LucideIcons.packageMinus, size: 20),
          onPressed: () => context.push('/nurse/medications/low-supply'),
        ),
        IconButton(
          tooltip: context.tr(en: 'Pharmacy stock', ar: 'مخزون الصيدلية'),
          icon: const Icon(LucideIcons.package, size: 20),
          onPressed: () => context.push('/nurse/medications/inventory'),
        ),
      ],
      bottomBar: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SchooKeepButton(
          label: context.tr(en: 'Add medication', ar: 'إضافة دواء'),
          icon: LucideIcons.plus,
          onPressed: () async {
            await context.push('/nurse/medications/add');
            cubit.load();
          },
        ),
      ),
      body: BlocBuilder<MedicationListCubit, DataState<MedicationGroups>>(
        builder: (context, state) => NurseAsync<MedicationGroups>(state: state, onRetry: cubit.load, builder: (g) => _list(context, g)),
      ),
    );
  }

  Widget _list(BuildContext context, MedicationGroups g) {
    List<Medication> f(List<Medication> l) => l.where((m) => _matches(g, m)).toList();
    final groups = [
      (context.tr(en: 'Waiting for your check', ar: 'بانتظار مراجعتك'), f(g.awaitingNurse), SchooKeepColors.secondary),
      (
        context.tr(en: 'Waiting for parent approval', ar: 'بانتظار موافقة ولي الأمر'),
        f([...g.awaitingParent, ...g.otherPending]),
        SchooKeepColors.warning,
      ),
      (context.tr(en: 'Active', ar: 'فعّالة'), f(g.active), SchooKeepColors.accent),
      (context.tr(en: 'Paused', ar: 'موقوفة مؤقتاً'), f(g.suspended), SchooKeepColors.textSecondary),
      (context.tr(en: 'Declined', ar: 'مرفوضة'), f(g.declined), SchooKeepColors.error),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            onChanged: (v) => setState(() => _query = v.trim()),
            decoration: nurseInput(
              context.tr(en: 'Search medication or student', ar: 'ابحث عن دواء أو طالب'),
              suffix: const Icon(LucideIcons.search, size: 18),
            ),
          ),
          const SizedBox(height: 8),
          NurseBanner(
            text: context.tr(
              en: 'A medication can be given only after the parent approves it with the doctor\'s prescription and you check it.',
              ar: 'لا يُعطى الدواء إلا بعد موافقة ولي الأمر وإرفاق وصفة الطبيب، ثم مراجعتك لها.',
            ),
          ),
          if (g.all.isEmpty)
            NurseEmpty(
              message: context.tr(en: 'No medications yet.', ar: 'لا توجد أدوية بعد.'),
              icon: LucideIcons.pill,
            ),
          for (final (title, items, color) in groups)
            if (items.isNotEmpty) ...[
              NurseSectionTitle(title, count: items.length, color: color),
              for (final m in items) _tile(context, g, m),
            ],
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, MedicationGroups g, Medication m) {
    final s = g.students[m.studentId];
    final times = medicationTimes(m);
    return NurseTile(
      leading: const Icon(LucideIcons.pill, color: SchooKeepColors.primary),
      title: '${nurseName(context, m.name, m.nameAr)}${m.dosage == null ? '' : ' · ${m.dosage}'}',
      subtitle: [
        if (s != null) nurseName(context, s.name, s.nameAr),
        if (times.isNotEmpty) times,
        if (m.isLowSupply) context.tr(en: 'Low supply (${m.supplyCount})', ar: 'كمية منخفضة (${m.supplyCount})'),
      ].join(' · '),
      trailing: MedicationStateChip(m),
      onTap: () async {
        await context.push('/nurse/medications/${m.id}');
        if (context.mounted) context.read<MedicationListCubit>().load();
      },
    );
  }
}
