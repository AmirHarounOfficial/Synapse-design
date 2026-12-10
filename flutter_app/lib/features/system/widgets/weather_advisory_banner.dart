import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/data_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/weather_advisory.dart';
import '../../../data/repositories/system_repository.dart';
import '../cubit/sys_advisory_cubit.dart';
import 'advisory_labels.dart';

/// A compact banner with the school's active weather or health advisory, for
/// any home screen. Shows nothing while loading, on error, or when there is no
/// active advisory. Tapping it opens `/system/weather-advisory`.
class WeatherAdvisoryBanner extends StatelessWidget {
  const WeatherAdvisoryBanner({super.key, this.margin = const EdgeInsets.fromLTRB(16, 12, 16, 0)});

  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SysAdvisoryCubit(sl<SystemRepository>()),
      child: BlocBuilder<SysAdvisoryCubit, DataState<WeatherAdvisory?>>(
        builder: (context, state) {
          if (state is! DataLoaded<WeatherAdvisory?> || state.data == null) return const SizedBox.shrink();
          final a = state.data!;
          final color = advisorySeverityColor(a.severity);
          return SchooKeepCard(
            margin: margin,
            padding: const EdgeInsets.all(12),
            color: color.withAlpha(20),
            borderColor: color.withAlpha(90),
            onTap: () => context.push('/system/weather-advisory'),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(advisoryKindIcon(a.kind), size: 22, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${advisoryKindLabel(context, a.kind)} · ${advisorySeverityLabel(context, a.severity)}',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        advisoryText(context, a),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: SchooKeepColors.textPrimary),
                      ),
                    ],
                  ),
                ),
                Semantics(
                  label: context.tr(en: 'Open advisory', ar: 'فتح التنبيه'),
                  child: const RtlIcon(LucideIcons.chevronRight, size: 18, color: SchooKeepColors.textSecondary),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
