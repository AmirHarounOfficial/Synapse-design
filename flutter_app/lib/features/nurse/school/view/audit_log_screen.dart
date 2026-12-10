import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/audit_log.dart';
import '../../../../data/repositories/school_admin_repository.dart';
import '../../../../data/repositories/staff_repository.dart';
import '../../../../data/repositories/system_repository.dart';
import '../widgets/school_widgets.dart';

/// Readable words for common audit actions (`entity.verb`); others are shown as sent.
String auditActionLabel(BuildContext context, String action) {
  final known = <String, (String, String)>{
    'account.created': ('Account created', 'إنشاء حساب'),
    'account.updated': ('Account changed', 'تعديل حساب'),
    'account.deactivated': ('Account deactivated', 'إيقاف حساب'),
    'account.password_reset': ('Password reset', 'إعادة تعيين كلمة المرور'),
    'account.password_changed': ('Password changed', 'تغيير كلمة المرور'),
    'activity_restriction.created': ('Activity restriction added', 'إضافة تقييد نشاط'),
    'activity_restriction.updated': ('Activity restriction changed', 'تعديل تقييد نشاط'),
    'advisory.issued': ('Advisory published', 'نشر تنبيه'),
    'advisory.updated': ('Advisory changed', 'تعديل تنبيه'),
    'advisory.deleted': ('Advisory deleted', 'حذف تنبيه'),
    'authorized_person.added': ('Authorised person added', 'إضافة شخص مفوّض'),
    'authorized_person.updated': ('Authorised person changed', 'تعديل شخص مفوّض'),
    'authorized_person.deactivated': ('Authorised person removed', 'إيقاف شخص مفوّض'),
    'authorized_person.new_code': ('New pickup code', 'رمز استلام جديد'),
    'bus_route.created': ('Bus route created', 'إنشاء خط حافلة'),
    'bus_route.updated': ('Bus route changed', 'تعديل خط حافلة'),
    'bus_route.deleted': ('Bus route deleted', 'حذف خط حافلة'),
    'bus_route.riders_set': ('Bus riders changed', 'تعديل ركّاب الحافلة'),
    'clinic_visit.created': ('Clinic visit recorded', 'تسجيل زيارة عيادة'),
    'clinic_visit.updated': ('Clinic visit changed', 'تعديل زيارة عيادة'),
    'concern.reported': ('Concern reported', 'تقديم بلاغ مخاوف'),
    'concern.updated': ('Concern report updated', 'تحديث بلاغ مخاوف'),
    'document.uploaded': ('Document uploaded', 'رفع وثيقة'),
    'early_dismissal.created': ('Early dismissal', 'صرف مبكر'),
    'early_dismissal.acknowledged': ('Early dismissal acknowledged', 'تأكيد الصرف المبكر'),
    'emergency_consent.requested': ('Emergency consent requested', 'طلب موافقة طارئة'),
    'home_dose.reported': ('Home dose reported', 'إبلاغ عن جرعة منزلية'),
    'medication.requested': ('Medication requested', 'طلب دواء'),
    'medication.parent_authorized': ('Medication authorised by parent', 'موافقة ولي الأمر على دواء'),
    'medication.approved': ('Medication approved', 'اعتماد دواء'),
    'medication.declined': ('Medication declined', 'رفض دواء'),
    'medication.suspended': ('Medication paused', 'إيقاف دواء مؤقتاً'),
    'medication.resumed': ('Medication resumed', 'استئناف دواء'),
    'medication.updated': ('Medication changed', 'تعديل دواء'),
    'medication.low_supply_notified': ('Low supply reported', 'إبلاغ عن نفاد دواء'),
    'parent.invited': ('Parent invited', 'دعوة ولي أمر'),
    'parent.joined': ('Parent joined', 'انضمام ولي أمر'),
    'pickup.verified': ('Pickup code checked', 'التحقق من رمز الاستلام'),
    'pickup.released': ('Child handed over', 'تسليم طالب'),
    'pickup.released_manual': ('Child handed over (manual)', 'تسليم طالب (يدوي)'),
    'pickup.denied': ('Pickup refused', 'رفض التسليم'),
    'pickup.no_show': ('Nobody at the stop', 'لم يحضر أحد للاستلام'),
    'pickup.scan_rejected': ('Pickup code rejected', 'رفض رمز الاستلام'),
    'school.updated': ('School details changed', 'تعديل بيانات المدرسة'),
    'student.created': ('Student added', 'إضافة طالب'),
    'student.updated': ('Student changed', 'تعديل بيانات طالب'),
    'student.deleted': ('Student deleted', 'حذف طالب'),
    'student.imported': ('Students imported', 'استيراد طلاب'),
    'student.allergen_added': ('Allergy added', 'إضافة حساسية'),
    'student.allergen_removed': ('Allergy removed', 'إزالة حساسية'),
    'student.guardian_removed': ('Parent unlinked', 'فك ارتباط ولي أمر'),
  };
  final hit = known[action];
  if (hit == null) return action;
  return context.tr(en: hit.$1, ar: hit.$2);
}

/// `/nurse/school/audit-log`: who did what and when.
class SchoolAuditLogScreen extends StatefulWidget {
  const SchoolAuditLogScreen({super.key});

  @override
  State<SchoolAuditLogScreen> createState() => _SchoolAuditLogScreenState();
}

class _SchoolAuditLogScreenState extends State<SchoolAuditLogScreen> {
  final List<AuditLog> _items = [];
  final Map<int, String> _names = {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await sl<SystemRepository>().auditLogs();
      // Names for the user ids; the log still shows if these fail.
      try {
        final staff = await sl<StaffRepository>().list();
        final parents = await sl<SchoolAdminRepository>().parents();
        _names
          ..addEntries(staff.items.map((u) => MapEntry(u.id, u.name)))
          ..addEntries(parents.items.map((u) => MapEntry(u.id, u.name)));
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.items);
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = SystemRepository.messageFor(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SchoolPage(
      title: context.tr(en: 'Audit log', ar: 'سجل التدقيق'),
      actions: [BarAction(icon: LucideIcons.refreshCw, tooltip: context.tr(en: 'Refresh', ar: 'تحديث'), onPressed: _load)],
      body: _loading
          ? const LoadingBox()
          : _error != null
              ? ErrorBox(message: _error!, onRetry: _load)
              : _items.isEmpty
                  ? EmptyBox(
                      icon: LucideIcons.history,
                      title: context.tr(en: 'No entries yet', ar: 'لا توجد سجلات بعد'),
                      text: context.tr(
                        en: 'Changes to students, accounts, medications and pickups are recorded here and cannot be edited.',
                        ar: 'تُسجَّل هنا التغييرات على الطلاب والحسابات والأدوية والتسليم، ولا يمكن تعديلها.',
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.only(top: 16, bottom: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final log in _items)
                            ListCard(
                              icon: LucideIcons.fileClock,
                              iconColor: SchooKeepColors.textSecondary,
                              title: auditActionLabel(context, log.action),
                              subtitle: [
                                fmtDate(context, log.createdAt, withTime: true),
                                if (log.entityType != null) '${log.entityType!.split('\\').last} #${log.entityId ?? '—'}',
                                if (log.userId != null)
                                  _names[log.userId] ?? context.tr(en: 'User #${log.userId}', ar: 'المستخدم رقم ${log.userId}'),
                              ].join(' · '),
                              extra: log.meta.isEmpty
                                  ? null
                                  : Text(
                                      log.meta.entries.map((e) => '${e.key}: ${e.value}').join('  ·  '),
                                      style: const TextStyle(fontSize: 11, color: SchooKeepColors.textSecondary),
                                    ),
                            ),
                        ],
                      ),
                    ),
    );
  }
}
