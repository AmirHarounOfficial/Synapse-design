import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/auth/session.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/data_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/repositories/analytics_repository.dart';
import '../../../data/repositories/bias_incident_repository.dart';
import '../../../data/repositories/care_repository.dart';
import '../../../data/repositories/medication_repository.dart';
import '../../../data/repositories/notification_repository.dart';
import '../../../data/repositories/system_repository.dart';
import '../cubit/nurse_dashboard_cubit.dart';
import '../widgets/nurse_ui.dart';

/// Nurse Home: what needs attention today, with links to each list.
class NurseDashboardScreen extends StatelessWidget {
  const NurseDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
        create: (_) => NurseDashboardCubit(
          sl<MedicationRepository>(),
          sl<CareRepository>(),
          sl<AnalyticsRepository>(),
          sl<BiasIncidentRepository>(),
          sl<SystemRepository>(),
          sl<NotificationRepository>(),
        ),
        child: const _View(),
      );
}

class _View extends StatelessWidget {
  const _View();

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<NurseDashboardCubit>();
    final user = Session.user;
    return SchooKeepScaffold(
      reserveBottomNav: true,
      roleContext: 'nurse',
      title: context.tr(en: 'Home', ar: 'الرئيسية'),
      actions: [
        BlocBuilder<NurseDashboardCubit, DataState<NurseDashboardData>>(
          builder: (context, state) {
            final unread = state is DataLoaded<NurseDashboardData> ? (state.data.unreadNotifications ?? 0) : 0;
            return IconButton(
              tooltip: context.tr(en: 'Notifications', ar: 'الإشعارات'),
              icon: Badge(
                isLabelVisible: unread > 0,
                label: Text('$unread'),
                child: const Icon(LucideIcons.bell, size: 20),
              ),
              onPressed: () async {
                await context.push('/nurse/notifications');
                cubit.load();
              },
            );
          },
        ),
        IconButton(
          tooltip: context.tr(en: 'Settings', ar: 'الإعدادات'),
          icon: const Icon(LucideIcons.settings, size: 20),
          onPressed: () => context.push('/nurse/settings'),
        ),
      ],
      body: BlocBuilder<NurseDashboardCubit, DataState<NurseDashboardData>>(
        builder: (context, state) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.tr(en: 'Hello${user == null ? '' : ', ${user.name}'}', ar: 'مرحباً${user == null ? '' : ' ${nurseName(context, user.name, user.nameAr)}'}'),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              if (user?.schoolName != null)
                Text(nurseName(context, user!.schoolName, user.schoolNameAr), style: const TextStyle(color: SchooKeepColors.textSecondary)),
              const SizedBox(height: 12),
              NurseAsync<NurseDashboardData>(
                state: state,
                onRetry: cubit.load,
                builder: (d) => _content(context, d),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, NurseDashboardData d) {
    final cubit = context.read<NurseDashboardCubit>();
    Future<void> open(String path) async {
      await context.push(path);
      cubit.load();
    }

    final advisory = d.advisory;
    final tiles = <_Count>[
      _Count(LucideIcons.fileCheck, context.tr(en: 'Medications to check', ar: 'أدوية بانتظار مراجعتك'), d.awaitingNurse, SchooKeepColors.secondary, '/nurse/medications'),
      _Count(LucideIcons.clock, context.tr(en: 'Doses due now', ar: 'جرعات مستحقة الآن'), d.dosesDue, SchooKeepColors.error, '/nurse/daily-doses',
          hint: context.tr(en: '${d.dosesLeftToday} left today', ar: 'متبقية اليوم: ${d.dosesLeftToday}')),
      _Count(LucideIcons.home, context.tr(en: 'Home doses to acknowledge', ar: 'جرعات منزلية للاطلاع'), d.homeDosesToAcknowledge, SchooKeepColors.warning, '/nurse/daily-doses'),
      _Count(LucideIcons.users, context.tr(en: 'Waiting for parents', ar: 'بانتظار أولياء الأمور'), d.awaitingParent, SchooKeepColors.warning, '/nurse/medications'),
      _Count(LucideIcons.doorOpen, context.tr(en: 'Early dismissals open', ar: 'انصراف مبكر مفتوح'), d.openEarlyDismissals, SchooKeepColors.warning, '/nurse/early-dismissals'),
      _Count(LucideIcons.stethoscope, context.tr(en: 'Clinic visits today', ar: 'زيارات العيادة اليوم'), d.clinicVisitsToday, SchooKeepColors.primary, '/nurse/clinic'),
      _Count(LucideIcons.messageSquare, context.tr(en: 'Open concern reports', ar: 'بلاغات مفتوحة'), d.openConcerns, SchooKeepColors.error, '/nurse/school/concerns'),
      _Count(LucideIcons.packageMinus, context.tr(en: 'Low supply', ar: 'كمية منخفضة'), d.lowSupply, SchooKeepColors.warning, '/nurse/medications/low-supply'),
      _Count(LucideIcons.fileText, context.tr(en: 'Documents to review', ar: 'مستندات للمراجعة'), d.pendingDocuments, SchooKeepColors.secondary, '/nurse/documents/review'),
      _Count(LucideIcons.shieldAlert, context.tr(en: 'Consents waiting', ar: 'موافقات بالانتظار'), d.openConsents, SchooKeepColors.error, '/nurse/clinic/emergency-consent'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (advisory != null) ...[
          NurseBanner(
            color: SchooKeepColors.warning,
            icon: LucideIcons.cloudSun,
            text: nurseName(context, advisory.message, advisory.messageAr),
          ),
          const SizedBox(height: 12),
        ],
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.55,
          children: [for (final t in tiles) _CountTile(t, onTap: () => open(t.path))],
        ),
        NurseSectionTitle(context.tr(en: 'Quick actions', ar: 'إجراءات سريعة')),
        NurseTile(
          leading: const Icon(LucideIcons.qrCode, color: SchooKeepColors.primary),
          title: context.tr(en: 'School gate: scan a pickup QR', ar: 'بوابة المدرسة: مسح رمز الاستلام'),
          onTap: () => open('/nurse/gate'),
        ),
        NurseTile(
          leading: const Icon(LucideIcons.plus, color: SchooKeepColors.primary),
          title: context.tr(en: 'New clinic visit', ar: 'زيارة عيادة جديدة'),
          onTap: () => open('/nurse/clinic/new-visit'),
        ),
        NurseTile(
          leading: const Icon(LucideIcons.siren, color: SchooKeepColors.error),
          title: context.tr(en: 'Emergency escalation', ar: 'التصعيد الطارئ'),
          onTap: () => open('/nurse/clinic/emergency-escalation'),
        ),
        NurseTile(
          leading: const Icon(LucideIcons.barChart3, color: SchooKeepColors.primary),
          title: context.tr(en: 'Health reports', ar: 'التقارير الصحية'),
          onTap: () => open('/nurse/reports'),
        ),
      ],
    );
  }
}

class _Count {
  const _Count(this.icon, this.label, this.value, this.color, this.path, {this.hint});

  final IconData icon;
  final String label;
  final int? value;
  final Color color;
  final String path;
  final String? hint;
}

class _CountTile extends StatelessWidget {
  const _CountTile(this.c, {required this.onTap});

  final _Count c;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final active = (c.value ?? 0) > 0;
    return SchooKeepCard(
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      borderColor: active ? c.color.withValues(alpha: 0.5) : SchooKeepColors.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(c.icon, size: 18, color: active ? c.color : SchooKeepColors.textSecondary),
              const Spacer(),
              Text(c.value?.toString() ?? '—',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: active ? c.color : SchooKeepColors.textSecondary)),
            ],
          ),
          const Spacer(),
          Text(c.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          if (c.hint != null) Text(c.hint!, style: const TextStyle(fontSize: 11, color: SchooKeepColors.textSecondary)),
        ],
      ),
    );
  }
}
