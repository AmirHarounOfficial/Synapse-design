import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/auth/session.dart';
import '../../../core/constants/jo_tokens.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/data_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/weather_advisory.dart';
import '../../../data/repositories/system_repository.dart';
import '../cubit/sys_advisory_cubit.dart';
import '../widgets/advisory_labels.dart';
import '../widgets/system_page.dart';

/// `/system/weather-advisory`: the school's active weather or health advisory
/// (`SystemRepository.activeAdvisory()`), with what it means for the reader.
class SysWeatherAdvisoryScreen extends StatelessWidget {
  const SysWeatherAdvisoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SysAdvisoryCubit(sl<SystemRepository>()),
      child: BlocBuilder<SysAdvisoryCubit, DataState<WeatherAdvisory?>>(
        builder: (context, state) => SystemPage(
          title: context.tr(en: 'Weather and health advisory', ar: 'تنبيه الطقس والصحة'),
          body: switch (state) {
            DataLoading() => const SystemLoading(),
            DataError(:final message) => SystemMessage(
                icon: LucideIcons.alertCircle,
                color: SchooKeepColors.error,
                title: context.tr(en: 'Could not load the advisory', ar: 'تعذّر تحميل التنبيه'),
                text: message,
                onRetry: () => context.read<SysAdvisoryCubit>().load(),
              ),
            DataLoaded(:final data) when data == null => SystemMessage(
                icon: LucideIcons.sun,
                color: SchooKeepColors.accent,
                title: context.tr(en: 'No active advisory', ar: 'لا يوجد تنبيه ساري'),
                text: context.tr(
                  en: 'The school has not issued a weather or health advisory today.',
                  ar: 'لم تُصدر المدرسة أي تنبيه للطقس أو الصحة اليوم.',
                ),
              ),
            DataLoaded(:final data) => _AdvisoryView(advisory: data!),
          },
        ),
      ),
    );
  }
}

class _AdvisoryView extends StatelessWidget {
  const _AdvisoryView({required this.advisory});

  final WeatherAdvisory advisory;

  @override
  Widget build(BuildContext context) {
    final color = advisorySeverityColor(advisory.severity);
    final role = Session.user?.role;
    final fmt = DateFormat('dd/MM/yyyy HH:mm');
    final guidance = switch (role) {
      'nurse' => context.tr(
          en: 'Check the students with asthma, allergies or other conditions that this advisory affects, and tell the parents if plans change.',
          ar: 'راجع الطلاب المصابين بالربو أو الحساسية أو حالات أخرى يتأثرون بهذا التنبيه، وأبلغ أولياء الأمور إذا تغيّرت الخطط.',
        ),
      'bus_driver' => context.tr(
          en: 'Drive with extra care and follow the school\'s instructions. If a trip is delayed, the nurse and parents see it in the app.',
          ar: 'قُد بحذر إضافي واتبع تعليمات المدرسة. إذا تأخرت الرحلة يراها الممرض وأولياء الأمور في التطبيق.',
        ),
      _ => context.tr(
          en: 'The school nurse follows the advisory for your child. If your child has asthma or another condition, make sure their medicine is at school.',
          ar: 'يتابع ممرض المدرسة هذا التنبيه مع طفلك. إذا كان طفلك مصاباً بالربو أو بحالة أخرى، فتأكد من وجود دوائه في المدرسة.',
        ),
    };

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SchooKeepCard(
            color: color.withAlpha(20),
            borderColor: color.withAlpha(90),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(advisoryKindIcon(advisory.kind), size: 28, color: color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(advisoryKindLabel(context, advisory.kind),
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
                  ),
                  SchooKeepBadge(
                    label: advisorySeverityLabel(context, advisory.severity),
                    background: color,
                    foreground: Colors.white,
                    fontSize: 11,
                  ),
                ]),
                const SizedBox(height: 12),
                Text(advisoryText(context, advisory), style: const TextStyle(fontSize: 15, height: 1.5)),
                const SizedBox(height: 12),
                Text(
                  [
                    if (advisory.startsAt != null)
                      context.tr(en: 'From ${fmt.format(advisory.startsAt!.toLocal())}', ar: 'من ${fmt.format(advisory.startsAt!.toLocal())}'),
                    if (advisory.endsAt != null)
                      context.tr(en: 'Until ${fmt.format(advisory.endsAt!.toLocal())}', ar: 'حتى ${fmt.format(advisory.endsAt!.toLocal())}')
                    else
                      context.tr(en: 'Until the school lifts it', ar: 'حتى ترفعه المدرسة'),
                  ].join(' · '),
                  style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SchooKeepCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(LucideIcons.heartPulse, size: 18, color: SchooKeepColors.primary),
                const SizedBox(width: 10),
                Expanded(child: Text(guidance, style: const TextStyle(fontSize: 13, height: 1.5))),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            context.tr(
              en: 'Issued by the school. For the official forecast, see the ${JoTokens.weatherService}. In an emergency call ${JoTokens.emergencyNumber}.',
              ar: 'صادر عن المدرسة. للاطلاع على النشرة الرسمية راجع ${JoTokens.weatherServiceAr}. في الطوارئ اتصل بـ ${JoTokens.emergencyNumber}.',
            ),
            style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
          ),
          if (Session.user?.role == 'nurse') ...[
            const SizedBox(height: 16),
            SchooKeepButton(
              label: context.tr(en: 'Manage advisories', ar: 'إدارة التنبيهات'),
              icon: LucideIcons.settings2,
              variant: SchooKeepButtonVariant.outline,
              onPressed: () => context.go('/nurse/school/advisories'),
            ),
          ],
        ],
      ),
    );
  }
}
