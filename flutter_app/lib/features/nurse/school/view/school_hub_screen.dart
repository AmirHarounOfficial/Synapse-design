import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/network/data_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/repositories/bias_incident_repository.dart';
import '../../../../data/repositories/chatbot_repository.dart';
import '../../../../data/repositories/message_repository.dart';
import '../../../../data/repositories/school_admin_repository.dart';
import '../../../../data/repositories/staff_repository.dart';
import '../../../../data/repositories/student_repository.dart';
import '../../../../data/repositories/system_repository.dart';
import '../cubit/load_cubit.dart';
import '../widgets/school_widgets.dart';

typedef _Counts = Map<String, int?>;

/// `/nurse/school`: everything the nurse does to run SchooKeep for the school.
class SchoolHubScreen extends StatelessWidget {
  const SchoolHubScreen({super.key});

  static Future<_Counts> _loadCounts() async {
    Future<int?> safe(Future<int> f) async {
      try {
        return await f;
      } catch (_) {
        return null;
      }
    }

    final results = await Future.wait([
      safe(sl<StudentRepository>().list().then((p) => p.total)),
      safe(sl<SchoolAdminRepository>().invitations(status: 'pending').then((p) => p.items.where((i) => i.status == 'pending').length)),
      safe(sl<StaffRepository>().list().then((p) => p.items.where((s) => s.isActive).length)),
      safe(sl<MessageRepository>().list(box: 'inbox', status: 'unread').then((p) => p.total)),
      safe(sl<ChatbotRepository>().list().then((p) => p.items.where((c) => c.status != 'resolved').length)),
      safe(sl<BiasIncidentRepository>().list().then((l) => l.where((i) => i.status != 'resolved').length)),
      safe(sl<SystemRepository>().advisories(active: true).then((p) => p.items.length)),
    ]);
    return {
      'students': results[0],
      'invitations': results[1],
      'staff': results[2],
      'messages': results[3],
      'questions': results[4],
      'concerns': results[5],
      'advisories': results[6],
    };
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LoadCubit<_Counts>(_loadCounts),
      child: const _HubView(),
    );
  }
}

class _HubView extends StatelessWidget {
  const _HubView();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LoadCubit<_Counts>>().state;
    final counts = state is DataLoaded<_Counts> ? state.data : const <String, int?>{};

    Future<void> open(String path) async {
      await context.push(path);
      if (context.mounted) context.read<LoadCubit<_Counts>>().load(quiet: true);
    }

    Widget tile(IconData icon, Color color, String title, String subtitle, String path, {String? countKey, bool alert = false}) {
      final count = countKey == null ? null : counts[countKey];
      return _HubTile(
        icon: icon,
        color: color,
        title: title,
        subtitle: subtitle,
        count: count,
        alert: alert && (count ?? 0) > 0,
        onTap: () => open(path),
      );
    }

    return SchooKeepScaffold(
      reserveBottomNav: true,
      roleContext: 'nurse',
      showAiButton: false,
      appBar: SchooKeepAppBar(
        title: context.tr(en: 'School', ar: 'المدرسة'),
        actions: [
          BarAction(
            icon: LucideIcons.refreshCw,
            tooltip: context.tr(en: 'Refresh', ar: 'تحديث'),
            onPressed: () => context.read<LoadCubit<_Counts>>().load(quiet: true),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (state is DataLoading<_Counts>) const LinearProgressIndicator(minHeight: 2, color: SchooKeepColors.primary),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Text(
                context.tr(
                  en: 'Students, accounts, messages and school settings. You run SchooKeep for your school.',
                  ar: 'الطلاب والحسابات والرسائل وإعدادات المدرسة. أنت من يدير SchooKeep في مدرستك.',
                ),
                style: const TextStyle(fontSize: 13, color: SchooKeepColors.textSecondary),
              ),
            ),
            SectionLabel(context.tr(en: 'People', ar: 'الأشخاص')),
            tile(LucideIcons.graduationCap, SchooKeepColors.primary, context.tr(en: 'Students', ar: 'الطلاب'),
                context.tr(en: 'Records, import, year-end promotion', ar: 'السجلات، الاستيراد، الترفيع'), '/nurse/school/students',
                countKey: 'students'),
            tile(LucideIcons.users, SchooKeepColors.secondary, context.tr(en: 'Parents', ar: 'أولياء الأمور'),
                context.tr(en: 'Accounts and invitation codes', ar: 'الحسابات ورموز الدعوة'), '/nurse/school/parents',
                countKey: 'invitations'),
            tile(LucideIcons.userCog, const Color(0xFF7C3AED), context.tr(en: 'Staff', ar: 'الموظفون'),
                context.tr(en: 'Nurses and bus drivers', ar: 'الممرضون وسائقو الحافلات'), '/nurse/school/staff', countKey: 'staff'),
            tile(LucideIcons.bus, SchooKeepColors.warning, context.tr(en: 'Bus routes', ar: 'خطوط الحافلات'),
                context.tr(en: 'Routes, drivers and riders', ar: 'الخطوط والسائقون والركّاب'), '/nurse/school/bus-routes'),
            SectionLabel(context.tr(en: 'Communication', ar: 'التواصل')),
            tile(LucideIcons.mail, SchooKeepColors.primary, context.tr(en: 'Messages', ar: 'الرسائل'),
                context.tr(en: 'Inbox and announcements', ar: 'الوارد والإعلانات'), '/nurse/school/messages',
                countKey: 'messages', alert: true),
            tile(LucideIcons.messagesSquare, SchooKeepColors.secondary, context.tr(en: 'Parent questions', ar: 'أسئلة أولياء الأمور'),
                context.tr(en: 'Questions passed on by the assistant', ar: 'أسئلة يحيلها المساعد'), '/nurse/school/questions',
                countKey: 'questions', alert: true),
            tile(LucideIcons.shieldAlert, SchooKeepColors.error, context.tr(en: 'Concern reports', ar: 'بلاغات المخاوف'),
                context.tr(en: 'Bullying, discrimination, harassment', ar: 'التنمر والتمييز والتحرش'), '/nurse/school/concerns',
                countKey: 'concerns', alert: true),
            tile(LucideIcons.cloudSun, SchooKeepColors.warning, context.tr(en: 'Weather and health advisories', ar: 'تنبيهات الطقس والصحة'),
                context.tr(en: 'Heat, dust, snow, outbreaks', ar: 'الحر والغبار والثلج والأوبئة'), '/nurse/school/advisories',
                countKey: 'advisories'),
            SectionLabel(context.tr(en: 'Reports and records', ar: 'التقارير والسجلات')),
            tile(LucideIcons.barChart3, SchooKeepColors.primary, context.tr(en: 'Analytics and annual report', ar: 'التحليلات والتقرير السنوي'),
                context.tr(en: 'Visits, doses, documents', ar: 'الزيارات والجرعات والوثائق'), '/nurse/school/analytics'),
            tile(LucideIcons.clipboardCheck, SchooKeepColors.accent, context.tr(en: 'Clinic readiness', ar: 'جاهزية العيادة'),
                context.tr(en: 'Readiness and equipment checklist', ar: 'الجاهزية وقائمة المعدات'), '/nurse/school/readiness'),
            tile(LucideIcons.history, SchooKeepColors.textSecondary, context.tr(en: 'Audit log', ar: 'سجل التدقيق'),
                context.tr(en: 'Who did what and when', ar: 'من فعل ماذا ومتى'), '/nurse/school/audit-log'),
            SectionLabel(context.tr(en: 'School', ar: 'المدرسة')),
            tile(LucideIcons.school, SchooKeepColors.primary, context.tr(en: 'School details', ar: 'بيانات المدرسة'),
                context.tr(en: 'Name, governorate, contact, Ramadan mode', ar: 'الاسم، المحافظة، التواصل، وضع رمضان'),
                '/nurse/school/details'),
            tile(LucideIcons.scale, SchooKeepColors.textSecondary, context.tr(en: 'Legal documents', ar: 'الوثائق القانونية'),
                context.tr(en: 'Privacy and data protection', ar: 'الخصوصية وحماية البيانات'), '/nurse/school/legal'),
          ],
        ),
      ),
    );
  }
}

class _HubTile extends StatelessWidget {
  const _HubTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.count,
    this.alert = false,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final int? count;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    return ListCard(
      icon: icon,
      iconColor: color,
      title: title,
      subtitle: subtitle,
      onTap: onTap,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (count != null)
            StatusPill(label: '$count', color: alert ? SchooKeepColors.error : SchooKeepColors.textSecondary),
          const SizedBox(width: 4),
          const RtlIcon(LucideIcons.chevronRight, size: 18, color: SchooKeepColors.textSecondary),
        ],
      ),
    );
  }
}
