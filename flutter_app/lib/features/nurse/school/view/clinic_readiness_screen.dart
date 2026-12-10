import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/models/equipment_item.dart';
import '../../../../data/repositories/analytics_repository.dart';
import '../../../../data/repositories/equipment_repository.dart';
import '../cubit/load_cubit.dart';
import '../widgets/school_widgets.dart';

typedef _Readiness = ({Map<String, dynamic> readiness, List<EquipmentItem> equipment});

String equipmentStatusLabel(BuildContext context, String? s) => switch (s) {
      'low' => context.tr(en: 'Running low', ar: 'كمية قليلة'),
      'expired' => context.tr(en: 'Expired', ar: 'منتهي الصلاحية'),
      'missing' => context.tr(en: 'Missing', ar: 'مفقود'),
      _ => context.tr(en: 'OK', ar: 'سليم'),
    };

Color equipmentStatusColor(String? s) => switch (s) {
      'low' => SchooKeepColors.warning,
      'expired' || 'missing' => SchooKeepColors.error,
      _ => SchooKeepColors.accent,
    };

String equipmentCategoryLabel(BuildContext context, String? c) => switch (c) {
      'emergency' => context.tr(en: 'Emergency', ar: 'طوارئ'),
      'diagnostic' => context.tr(en: 'Diagnostic', ar: 'تشخيص'),
      'first_aid' => context.tr(en: 'First aid', ar: 'إسعافات أولية'),
      'consumable' || 'consumables' => context.tr(en: 'Supplies', ar: 'مستهلكات'),
      null || '' => context.tr(en: 'Other', ar: 'أخرى'),
      _ => c,
    };

/// `/nurse/school/readiness`: clinic readiness and the equipment checklist.
class SchoolClinicReadinessScreen extends StatefulWidget {
  const SchoolClinicReadinessScreen({super.key});

  @override
  State<SchoolClinicReadinessScreen> createState() => _SchoolClinicReadinessScreenState();
}

class _SchoolClinicReadinessScreenState extends State<SchoolClinicReadinessScreen> {
  final _cubit = LoadCubit<_Readiness>(() async {
    final r = await Future.wait<Object>([
      sl<AnalyticsRepository>().clinicReadiness(),
      sl<EquipmentRepository>().list().then((p) => p.items),
    ]);
    return (readiness: r[0] as Map<String, dynamic>, equipment: r[1] as List<EquipmentItem>);
  });

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _setStatus(EquipmentItem item, String status) async {
    try {
      await sl<EquipmentRepository>().update(item.id, status: status);
      if (!mounted) return;
      showSnack(context, context.trRead(en: 'Checked: ${item.name}', ar: 'تم الفحص: ${item.name}'));
      _cubit.load(quiet: true);
    } catch (e) {
      if (mounted) showSnack(context, EquipmentRepository.messageFor(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: SchoolPage(
        title: context.tr(en: 'Clinic readiness', ar: 'جاهزية العيادة'),
        actions: [
          BarAction(icon: LucideIcons.refreshCw, tooltip: context.tr(en: 'Refresh', ar: 'تحديث'), onPressed: () => _cubit.load(quiet: true)),
        ],
        body: LoadView<_Readiness>(
          builder: (context, data) {
            final r = data.readiness;
            int n(String k) => (r[k] as num?)?.toInt() ?? 0;
            final pct = (r['students_with_approved_document_pct'] as num?)?.toDouble() ?? 0;
            final problems = data.equipment.where((e) => e.status != null && e.status != 'ok').length;
            final byCategory = <String, List<EquipmentItem>>{};
            for (final e in data.equipment) {
              byCategory.putIfAbsent(e.category ?? '', () => []).add(e);
            }

            Widget line(String label, int value, {bool warn = false}) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(children: [
                    Icon(warn && value > 0 ? LucideIcons.alertCircle : LucideIcons.checkCircle2,
                        size: 16, color: warn && value > 0 ? SchooKeepColors.warning : SchooKeepColors.accent),
                    const SizedBox(width: 8),
                    Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
                    Text('$value', style: const TextStyle(fontWeight: FontWeight.w700)),
                  ]),
                );

            return Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SchooKeepCard(
                    margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.tr(en: 'Health documents on file', ar: 'الوثائق الصحية المعتمدة'),
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        Row(children: [
                          Text('${pct.toStringAsFixed(0)}%', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: SchooKeepColors.primary)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              context.tr(
                                en: '${n('students_with_approved_document')} of ${n('total_students')} students have an approved document',
                                ar: '${n('students_with_approved_document')} من ${n('total_students')} طالب لديهم وثيقة معتمدة',
                              ),
                              style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
                            ),
                          ),
                        ]),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (pct / 100).clamp(0, 1),
                            minHeight: 8,
                            color: SchooKeepColors.primary,
                            backgroundColor: SchooKeepColors.border,
                          ),
                        ),
                        const SizedBox(height: 14),
                        line(context.tr(en: 'Medications waiting for the parent', ar: 'أدوية بانتظار ولي الأمر'), n('medications_awaiting_parent'), warn: true),
                        line(context.tr(en: 'Medications waiting for your check', ar: 'أدوية بانتظار مراجعتك'), n('medications_awaiting_review'), warn: true),
                        line(context.tr(en: 'Medications running low', ar: 'أدوية قاربت على النفاد'), n('low_supply_medications'), warn: true),
                        line(context.tr(en: 'Documents expiring soon', ar: 'وثائق قاربت على الانتهاء'), n('expiring_documents'), warn: true),
                        line(context.tr(en: 'Equipment needing attention', ar: 'معدات تحتاج إلى متابعة'), problems, warn: true),
                      ],
                    ),
                  ),
                  SectionLabel(context.tr(en: 'Equipment checklist', ar: 'قائمة فحص المعدات')),
                  if (data.equipment.isEmpty)
                    EmptyBox(icon: LucideIcons.clipboardList, title: context.tr(en: 'No equipment listed', ar: 'لا توجد معدات مسجلة')),
                  for (final entry in byCategory.entries) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                      child: Text(equipmentCategoryLabel(context, entry.key),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: SchooKeepColors.textPrimary)),
                    ),
                    for (final e in entry.value)
                      ListCard(
                        icon: LucideIcons.package,
                        iconColor: equipmentStatusColor(e.status),
                        title: e.name,
                        subtitle: [
                          ?e.location,
                          e.lastCheckedAt == null
                              ? context.tr(en: 'Never checked', ar: 'لم يُفحص بعد')
                              : context.tr(en: 'Checked ${fmtDate(context, e.lastCheckedAt)}', ar: 'فُحص ${fmtDate(context, e.lastCheckedAt)}'),
                        ].join(' · '),
                        extra: StatusPill(label: equipmentStatusLabel(context, e.status), color: equipmentStatusColor(e.status)),
                        trailing: PopupMenuButton<String>(
                          tooltip: context.tr(en: 'Record a check', ar: 'تسجيل فحص'),
                          icon: const Icon(LucideIcons.clipboardCheck, size: 18, color: SchooKeepColors.primary),
                          onSelected: (s) => _setStatus(e, s),
                          itemBuilder: (ctx) => [
                            for (final s in ['ok', 'low', 'expired', 'missing'])
                              PopupMenuItem(value: s, child: Text(equipmentStatusLabel(context, s))),
                          ],
                        ),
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
