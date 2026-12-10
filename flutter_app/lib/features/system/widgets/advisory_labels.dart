import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/localization/l10n_ext.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/weather_advisory.dart';

/// Words, icons and colours for weather and health advisories (shared by the
/// system banner and the nurse's advisory screens).

/// Advisory kinds the server accepts.
const List<String> advisoryKinds = ['heat', 'dust', 'snow', 'storm', 'rain', 'fog', 'outbreak', 'other'];

/// Advisory severities the server accepts.
const List<String> advisorySeverities = ['advisory', 'warning', 'severe'];

String advisoryKindLabel(BuildContext context, String k) => switch (k) {
      'heat' => context.tr(en: 'Heat', ar: 'موجة حر'),
      'dust' => context.tr(en: 'Dust', ar: 'غبار'),
      'snow' => context.tr(en: 'Snow', ar: 'ثلوج'),
      'storm' => context.tr(en: 'Storm', ar: 'عاصفة'),
      'rain' => context.tr(en: 'Heavy rain', ar: 'أمطار غزيرة'),
      'fog' => context.tr(en: 'Fog', ar: 'ضباب'),
      'outbreak' => context.tr(en: 'Disease outbreak', ar: 'انتشار مرض'),
      _ => context.tr(en: 'Other', ar: 'أخرى'),
    };

IconData advisoryKindIcon(String k) => switch (k) {
      'heat' => LucideIcons.thermometerSun,
      'dust' => LucideIcons.wind,
      'snow' => LucideIcons.snowflake,
      'storm' => LucideIcons.cloudLightning,
      'rain' => LucideIcons.cloudRain,
      'fog' => LucideIcons.cloudFog,
      'outbreak' => LucideIcons.biohazard,
      _ => LucideIcons.info,
    };

String advisorySeverityLabel(BuildContext context, String? s) => switch (s) {
      'warning' => context.tr(en: 'Warning', ar: 'تحذير'),
      'severe' => context.tr(en: 'Severe', ar: 'شديد'),
      _ => context.tr(en: 'Advisory', ar: 'تنبيه'),
    };

Color advisorySeverityColor(String? s) => switch (s) {
      'warning' => const Color(0xFFEA580C),
      'severe' => SchooKeepColors.error,
      _ => SchooKeepColors.warning,
    };

/// The advisory text in the active language (Arabic falls back to English).
String advisoryText(BuildContext context, WeatherAdvisory a) =>
    context.isRTL && (a.messageAr?.isNotEmpty ?? false) ? a.messageAr! : a.message;
