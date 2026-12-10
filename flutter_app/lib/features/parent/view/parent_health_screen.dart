import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/jo_tokens.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/activity_restriction.dart';
import '../../../data/models/auth_user.dart';
import '../../../data/models/clinic_visit.dart';
import '../../../data/models/document.dart';
import '../../../data/models/early_dismissal.dart';
import '../../../data/models/emergency_consent.dart';
import '../../../data/models/student.dart';
import '../../../data/repositories/care_repository.dart';
import '../../../data/repositories/clinic_repository.dart';
import '../../../data/repositories/document_repository.dart';
import '../../../data/repositories/student_repository.dart';
import '../widgets/labels.dart';
import '../widgets/load_cubit.dart';
import '../widgets/parent_ui.dart';

const healthTabs = ['record', 'visits', 'consents', 'restrictions', 'dismissals', 'documents'];

/// `/parent/app/health?tab=…`: the child's health record, clinic visits,
/// emergency consents (approve / decline), activity restrictions and early
/// dismissals (acknowledge) and documents.
class ParentHealthScreen extends StatelessWidget {
  const ParentHealthScreen({super.key, this.initialTab});

  final String? initialTab;

  @override
  Widget build(BuildContext context) {
    final index = healthTabs.indexOf(initialTab ?? '');
    return DefaultTabController(
      key: ValueKey(initialTab),
      length: healthTabs.length,
      initialIndex: index < 0 ? 0 : index,
      child: ParentPage(
        title: context.tr(en: 'Health', ar: 'الصحة'),
        inShell: true,
        showAiButton: true,
        body: ChildScope(
          builder: (context, child) => Column(
            children: [
              Material(
                color: SchooKeepColors.surface,
                child: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  labelColor: SchooKeepColors.primary,
                  indicatorColor: SchooKeepColors.primary,
                  unselectedLabelColor: SchooKeepColors.textSecondary,
                  tabs: [
                    Tab(text: context.tr(en: 'Record', ar: 'السجل')),
                    Tab(text: context.tr(en: 'Clinic visits', ar: 'زيارات العيادة')),
                    Tab(text: context.tr(en: 'Consents', ar: 'الموافقات')),
                    Tab(text: context.tr(en: 'Restrictions', ar: 'القيود')),
                    Tab(text: context.tr(en: 'Sent home', ar: 'الانصراف المبكر')),
                    Tab(text: context.tr(en: 'Documents', ar: 'المستندات')),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _Record(child: child),
                    _Visits(child: child),
                    _Consents(child: child),
                    _Restrictions(child: child),
                    _Dismissals(child: child),
                    ParentDocumentsList(child: child),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

ListView _list(List<Widget> children) =>
    ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 120), children: children);

// ---- Health record ----

class _Record extends StatelessWidget {
  const _Record({required this.child});

  final ChildSummary child;

  @override
  Widget build(BuildContext context) {
    return LoadView<Student>(
      load: () => sl<StudentRepository>().show(child.id),
      builder: (context, s, reload) => RefreshIndicator(
        onRefresh: reload,
        child: _list([
          SchooKeepCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(childName(context, child), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                if (s.dateOfBirth != null)
                  InfoLine(LucideIcons.cake, context.tr(en: 'Born ${fmtIsoDate(s.dateOfBirth)}', ar: 'تاريخ الميلاد ${fmtIsoDate(s.dateOfBirth)}')),
                if (s.bloodType != null)
                  InfoLine(LucideIcons.droplet, context.tr(en: 'Blood type ${s.bloodType}', ar: 'فصيلة الدم ${s.bloodType}')),
                if (s.medicalSummary?.isNotEmpty ?? false) InfoLine(LucideIcons.heartPulse, s.medicalSummary!),
              ],
            ),
          ),
          SectionTitle(context.tr(en: 'Allergies', ar: 'الحساسية')),
          if (s.allergens.isEmpty)
            Text(context.tr(en: 'No allergies recorded.', ar: 'لا توجد حساسية مسجلة.'),
                style: const TextStyle(color: SchooKeepColors.textSecondary))
          else
            for (final a in s.allergens)
              SchooKeepCard(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(LucideIcons.alertTriangle,
                        color: a.isSevere ? SchooKeepColors.error : SchooKeepColors.warning, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.isRTL ? (a.allergenAr ?? a.allergen) : a.allergen,
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                          if (a.notes?.isNotEmpty ?? false)
                            Text(a.notes!, style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary)),
                        ],
                      ),
                    ),
                    if (a.isSevere)
                      StatusChip(context.tr(en: 'Severe', ar: 'شديدة'), SchooKeepColors.error),
                  ],
                ),
              ),
          const SizedBox(height: 8),
          Text(
            context.tr(
              en: 'Something missing or wrong? Tell the school nurse in Chat; she keeps the health record.',
              ar: 'هل هناك نقص أو خطأ؟ أبلغ ممرضة المدرسة عبر المحادثة؛ فهي من تحدّث السجل الصحي.',
            ),
            style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
          ),
        ]),
      ),
    );
  }
}

// ---- Clinic visits ----

class _Visits extends StatelessWidget {
  const _Visits({required this.child});

  final ChildSummary child;

  @override
  Widget build(BuildContext context) {
    return LoadView<List<ClinicVisit>>(
      load: () async => (await sl<ClinicRepository>().listVisits(studentId: child.id)).items,
      isEmpty: (l) => l.isEmpty,
      empty: EmptyState(
        icon: LucideIcons.stethoscope,
        title: context.tr(en: 'No clinic visits', ar: 'لا توجد زيارات للعيادة'),
        message: context.tr(
          en: 'When ${firstName(context, child)} visits the school clinic, the nurse\'s notes appear here.',
          ar: 'عندما يزور ${firstName(context, child)} عيادة المدرسة تظهر ملاحظات الممرضة هنا.',
        ),
      ),
      builder: (context, visits, reload) => RefreshIndicator(
        onRefresh: reload,
        child: _list([
          for (final v in visits)
            SchooKeepCard(
              margin: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          (context.isRTL ? v.reasonAr : null) ?? v.reason ?? context.tr(en: 'Clinic visit', ar: 'زيارة العيادة'),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (v.isEmergency) StatusChip(context.tr(en: 'Emergency', ar: 'طارئة'), SchooKeepColors.error),
                    ],
                  ),
                  InfoLine(LucideIcons.clock, fmtDateTime(v.visitedAt)),
                  if (v.notes?.isNotEmpty ?? false) InfoLine(LucideIcons.stickyNote, v.notes!),
                  if (v.outcome != null) InfoLine(LucideIcons.arrowRightCircle, _outcome(context, v.outcome!)),
                ],
              ),
            ),
        ]),
      ),
    );
  }

  String _outcome(BuildContext c, String o) => switch (o) {
        'returned_to_class' => c.tr(en: 'Went back to class', ar: 'عاد إلى الصف'),
        'sent_home' => c.tr(en: 'Sent home', ar: 'أُرسل إلى المنزل'),
        'resting' => c.tr(en: 'Resting in the clinic', ar: 'يستريح في العيادة'),
        'hospital' || 'referred_hospital' => c.tr(en: 'Taken to hospital', ar: 'نُقل إلى المستشفى'),
        'parent_called' => c.tr(en: 'Parent called', ar: 'تم الاتصال بولي الأمر'),
        _ => o.replaceAll('_', ' '),
      };
}

// ---- Emergency consents ----

class _Consents extends StatelessWidget {
  const _Consents({required this.child});

  final ChildSummary child;

  Future<void> _answer(BuildContext context, EmergencyConsent c, String status, Future<void> Function() reload) async {
    final approve = status == 'approved';
    final ok = await confirmDialog(
      context,
      title: approve
          ? context.tr(en: 'Approve emergency care?', ar: 'الموافقة على الرعاية الطارئة؟')
          : context.tr(en: 'Decline emergency care?', ar: 'رفض الرعاية الطارئة؟'),
      message: approve
          ? context.tr(en: 'The nurse will be told at once that you agree.', ar: 'سيتم إبلاغ الممرضة فوراً بموافقتك.')
          : context.tr(
              en: 'The nurse will be told at once. In a life-threatening emergency the school still calls ${JoTokens.emergencyNumber}.',
              ar: 'سيتم إبلاغ الممرضة فوراً. في حالة طارئة تهدد الحياة تتصل المدرسة بالرقم ${JoTokens.emergencyNumber} في كل الأحوال.',
            ),
      confirmLabel: approve ? context.tr(en: 'Approve', ar: 'موافقة') : context.tr(en: 'Decline', ar: 'رفض'),
      danger: !approve,
    );
    if (!ok || !context.mounted) return;
    try {
      await sl<ClinicRepository>().respondConsent(c.id, status);
      if (context.mounted) showSnack(context, context.trRead(en: 'Your answer was sent to the nurse.', ar: 'تم إرسال ردك إلى الممرضة.'));
    } catch (e) {
      if (!context.mounted) return;
      if (e is DioException && e.response?.statusCode == 409) {
        showSnack(context, context.trRead(en: 'This request was already answered.', ar: 'تمت الإجابة على هذا الطلب مسبقاً.'),
            error: true);
      } else {
        showSnack(context, apiErrorMessage(e), error: true);
      }
    }
    await reload();
  }

  @override
  Widget build(BuildContext context) {
    return LoadView<List<EmergencyConsent>>(
      load: () async => (await sl<ClinicRepository>().listConsents(studentId: child.id)).items,
      isEmpty: (l) => l.isEmpty,
      empty: EmptyState(
        icon: LucideIcons.shieldCheck,
        title: context.tr(en: 'No consent requests', ar: 'لا توجد طلبات موافقة'),
        message: context.tr(
          en: 'If the nurse needs your consent for emergency care, the request appears here and you get a notification.',
          ar: 'إذا احتاجت الممرضة موافقتك على رعاية طارئة يظهر الطلب هنا ويصلك إشعار.',
        ),
      ),
      builder: (context, consents, reload) => RefreshIndicator(
        onRefresh: reload,
        child: _list([
          for (final c in consents)
            Builder(builder: (context) {
              final s = consentStatus(context, c.status);
              return SchooKeepCard(
                margin: const EdgeInsets.only(bottom: 8),
                borderColor: c.isPending ? SchooKeepColors.error : SchooKeepColors.border,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(LucideIcons.siren, color: c.isPending ? SchooKeepColors.error : SchooKeepColors.textSecondary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(context.tr(en: 'Emergency consent', ar: 'موافقة طارئة'),
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                        StatusChip(s.text, s.color),
                      ],
                    ),
                    if (c.details?.isNotEmpty ?? false)
                      Padding(padding: const EdgeInsets.only(top: 8), child: Text(c.details!)),
                    InfoLine(LucideIcons.clock, fmtDateTime(c.createdAt)),
                    if (c.respondedAt != null)
                      InfoLine(LucideIcons.check,
                          context.tr(en: 'Answered ${fmtDateTime(c.respondedAt)}', ar: 'تم الرد ${fmtDateTime(c.respondedAt)}')),
                    if (c.isPending) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: SchooKeepButton(
                              label: context.tr(en: 'Approve', ar: 'موافقة'),
                              height: 44,
                              onPressed: () => _answer(context, c, 'approved', reload),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: SchooKeepButton(
                              label: context.tr(en: 'Decline', ar: 'رفض'),
                              height: 44,
                              variant: SchooKeepButtonVariant.outline,
                              onPressed: () => _answer(context, c, 'declined', reload),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            }),
        ]),
      ),
    );
  }
}

// ---- Activity restrictions ----

class _Restrictions extends StatelessWidget {
  const _Restrictions({required this.child});

  final ChildSummary child;

  @override
  Widget build(BuildContext context) {
    return LoadView<List<ActivityRestriction>>(
      load: () async => (await sl<CareRepository>().restrictions(studentId: child.id)).items,
      isEmpty: (l) => l.isEmpty,
      empty: EmptyState(
        icon: LucideIcons.activity,
        title: context.tr(en: 'No activity restrictions', ar: 'لا توجد قيود على النشاط'),
        message: context.tr(
          en: 'If the nurse limits sport or other activities for health reasons, it appears here.',
          ar: 'إذا قيّدت الممرضة الرياضة أو أنشطة أخرى لأسباب صحية يظهر ذلك هنا.',
        ),
      ),
      builder: (context, items, reload) => RefreshIndicator(
        onRefresh: reload,
        child: _list([
          for (final r in items)
            SchooKeepCard(
              margin: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(restrictionType(context, r.type), style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      r.active
                          ? StatusChip(context.tr(en: 'In force', ar: 'سارٍ'), SchooKeepColors.warning)
                          : StatusChip(context.tr(en: 'Ended', ar: 'انتهى'), SchooKeepColors.textSecondary),
                    ],
                  ),
                  Padding(padding: const EdgeInsets.only(top: 6), child: Text(r.reason)),
                  InfoLine(LucideIcons.calendar, '${fmtIsoDate(r.startsOn)} → ${fmtIsoDate(r.endsOn)}'),
                  const SizedBox(height: 8),
                  if (r.parentAcknowledgedAt != null)
                    InfoLine(
                      LucideIcons.checkCheck,
                      context.tr(
                        en: 'You acknowledged ${fmtDateTime(r.parentAcknowledgedAt)}',
                        ar: 'أكدت الاطلاع ${fmtDateTime(r.parentAcknowledgedAt)}',
                      ),
                      color: SchooKeepColors.accent,
                    )
                  else
                    SchooKeepButton(
                      label: context.tr(en: 'Acknowledge', ar: 'تأكيد الاطلاع'),
                      height: 44,
                      icon: LucideIcons.check,
                      onPressed: () async {
                        await runAction(
                          context,
                          () => sl<CareRepository>().acknowledgeRestriction(r.id),
                          success: context.tr(en: 'The nurse can see you read it.', ar: 'ستعرف الممرضة أنك اطلعت عليه.'),
                        );
                        await reload();
                      },
                    ),
                ],
              ),
            ),
        ]),
      ),
    );
  }
}

// ---- Early dismissals ----

class _Dismissals extends StatelessWidget {
  const _Dismissals({required this.child});

  final ChildSummary child;

  @override
  Widget build(BuildContext context) {
    return LoadView<List<EarlyDismissal>>(
      load: () async => (await sl<CareRepository>().earlyDismissals(studentId: child.id)).items,
      isEmpty: (l) => l.isEmpty,
      empty: EmptyState(
        icon: LucideIcons.logOut,
        title: context.tr(en: 'No early dismissals', ar: 'لا يوجد انصراف مبكر'),
        message: context.tr(
          en: 'If the nurse sends ${firstName(context, child)} home early, you see why, when and how here.',
          ar: 'إذا أرسلت الممرضة ${firstName(context, child)} إلى المنزل مبكراً ترى هنا السبب والوقت وطريقة العودة.',
        ),
      ),
      builder: (context, items, reload) => RefreshIndicator(
        onRefresh: reload,
        child: _list([
          for (final d in items)
            Builder(builder: (context) {
              final s = dismissalStatus(context, d.status);
              return SchooKeepCard(
                margin: const EdgeInsets.only(bottom: 8),
                borderColor: d.status == 'pending' ? SchooKeepColors.warning : SchooKeepColors.border,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(context.tr(en: 'Sent home early', ar: 'انصراف مبكر'),
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                        StatusChip(s.text, s.color),
                      ],
                    ),
                    Padding(padding: const EdgeInsets.only(top: 6), child: Text(d.reason)),
                    InfoLine(LucideIcons.clock, context.tr(en: 'Leaves at ${fmtDateTime(d.dismissAt)}', ar: 'يغادر في ${fmtDateTime(d.dismissAt)}')),
                    InfoLine(
                      d.pickupMethod == 'bus' ? LucideIcons.bus : LucideIcons.userCheck,
                      [pickupMethod(context, d.pickupMethod), ?d.busRouteName].join(' · '),
                    ),
                    if (d.completedAt != null)
                      InfoLine(LucideIcons.checkCircle,
                          context.tr(en: 'Left school ${fmtDateTime(d.completedAt)}', ar: 'غادر المدرسة ${fmtDateTime(d.completedAt)}')),
                    if (d.isOpen && d.parentAcknowledgedAt == null) ...[
                      const SizedBox(height: 8),
                      SchooKeepButton(
                        label: context.tr(en: 'Acknowledge', ar: 'تأكيد الاطلاع'),
                        height: 44,
                        icon: LucideIcons.check,
                        onPressed: () async {
                          await runAction(
                            context,
                            () => sl<CareRepository>().acknowledgeDismissal(d.id),
                            success: context.tr(en: 'The nurse knows you got the message.', ar: 'تعرف الممرضة أنك استلمت الرسالة.'),
                          );
                          await reload();
                        },
                      ),
                    ] else if (d.parentAcknowledgedAt != null)
                      InfoLine(
                        LucideIcons.checkCheck,
                        context.tr(
                          en: 'You acknowledged ${fmtDateTime(d.parentAcknowledgedAt)}',
                          ar: 'أكدت الاطلاع ${fmtDateTime(d.parentAcknowledgedAt)}',
                        ),
                        color: SchooKeepColors.accent,
                      ),
                  ],
                ),
              );
            }),
        ]),
      ),
    );
  }
}

// ---- Documents ----

/// The child's documents with their review state and expiry alerts.
class ParentDocumentsList extends StatelessWidget {
  const ParentDocumentsList({super.key, required this.child});

  final ChildSummary child;

  @override
  Widget build(BuildContext context) {
    final upload = SchooKeepButton(
      label: context.tr(en: 'Upload a document', ar: 'رفع مستند'),
      icon: LucideIcons.upload,
      onPressed: () => context.push('/parent/app/documents/upload'),
    );
    return LoadView<List<Document>>(
      load: () async => (await sl<DocumentRepository>().list(studentId: child.id)).items,
      isEmpty: (l) => l.isEmpty,
      empty: EmptyState(
        icon: LucideIcons.fileText,
        title: context.tr(en: 'No documents yet', ar: 'لا توجد مستندات بعد'),
        message: context.tr(
          en: 'Upload the vaccination record, medical reports or prescriptions. The nurse reviews each one.',
          ar: 'ارفع سجل التطعيم أو التقارير الطبية أو الوصفات. تراجع الممرضة كل مستند.',
        ),
        action: upload,
      ),
      builder: (context, docs, reload) {
        final alerts = docs.where((d) {
          final days = daysToExpiry(d);
          return days != null && days <= 30;
        }).toList();
        return RefreshIndicator(
          onRefresh: () async {
            await reload();
          },
          child: _list([
            for (final d in alerts)
              NoticeBox(
                icon: LucideIcons.alarmClock,
                color: daysToExpiry(d)! < 0 ? SchooKeepColors.error : SchooKeepColors.warning,
                text: daysToExpiry(d)! < 0
                    ? context.tr(
                        en: '"${d.title ?? documentType(context, d.type)}" expired on ${fmtIsoDate(d.expiryDate)}. Please upload a new one.',
                        ar: 'انتهت صلاحية "${d.title ?? documentType(context, d.type)}" في ${fmtIsoDate(d.expiryDate)}. يرجى رفع نسخة جديدة.',
                      )
                    : context.tr(
                        en: '"${d.title ?? documentType(context, d.type)}" expires in ${daysToExpiry(d)} days (${fmtIsoDate(d.expiryDate)}).',
                        ar: 'تنتهي صلاحية "${d.title ?? documentType(context, d.type)}" خلال ${daysToExpiry(d)} يوماً (${fmtIsoDate(d.expiryDate)}).',
                      ),
                action: InkWell(
                  onTap: () => context.push('/parent/app/documents/upload'),
                  child: Text(context.tr(en: 'Upload a new one', ar: 'رفع نسخة جديدة'),
                      style: const TextStyle(color: SchooKeepColors.primary, fontWeight: FontWeight.w600)),
                ),
              ),
            upload,
            const SizedBox(height: 12),
            for (final d in docs)
              Builder(builder: (context) {
                final s = documentStatus(context, d);
                return SchooKeepCard(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(LucideIcons.fileText, color: SchooKeepColors.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(d.title ?? documentType(context, d.type), style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text(
                              [documentType(context, d.type), fmtDate(d.createdAt)].join(' · '),
                              style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
                            ),
                            if (d.expiryDate != null)
                              Text(context.tr(en: 'Expires ${fmtIsoDate(d.expiryDate)}', ar: 'تنتهي ${fmtIsoDate(d.expiryDate)}'),
                                  style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary)),
                            if (d.notes?.isNotEmpty ?? false)
                              Text(context.tr(en: 'Nurse: ${d.notes}', ar: 'الممرضة: ${d.notes}'),
                                  style: const TextStyle(fontSize: 12)),
                          ],
                        ),
                      ),
                      StatusChip(s.text, s.color),
                    ],
                  ),
                );
              }),
          ]),
        );
      },
    );
  }
}
