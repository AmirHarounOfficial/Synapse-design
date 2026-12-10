import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/jo_tokens.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/data_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/launch.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/bus_route.dart';
import '../../../data/models/student.dart';
import '../../../data/models/weather_advisory.dart';
import '../../../data/repositories/system_repository.dart';
import '../cubit/bus_day_cubit.dart';
import '../cubit/load_cubit.dart';

// ---------------------------------------------------------------------------
// Labels
// ---------------------------------------------------------------------------

String studentName(BuildContext context, Student s) =>
    context.isRTLRead && (s.nameAr?.isNotEmpty ?? false) ? s.nameAr! : s.name;

String periodLabel(BuildContext context, String? period) => switch (period) {
      'morning' => context.trRead(en: 'Morning', ar: 'صباحي'),
      'afternoon' => context.trRead(en: 'Afternoon', ar: 'مسائي'),
      _ => context.trRead(en: 'Route', ar: 'مسار'),
    };

String routeStatusLabel(BuildContext context, BusRoute r) => switch (r.status) {
      'in_progress' => context.trRead(en: 'On the road', ar: 'في الطريق'),
      'completed' => context.trRead(en: 'Finished', ar: 'انتهت الرحلة'),
      _ => context.trRead(en: 'Not started', ar: 'لم تبدأ'),
    };

(String, Color, Color) riderStatusStyle(BuildContext context, RiderStatus s) => switch (s) {
      RiderStatus.waiting => (context.trRead(en: 'Not marked', ar: 'لم يُسجَّل'), SchooKeepColors.border, SchooKeepColors.textSecondary),
      RiderStatus.onBoard => (context.trRead(en: 'On the bus', ar: 'في الحافلة'), const Color(0xFFDBEAFE), const Color(0xFF1D4ED8)),
      RiderStatus.droppedOff => (context.trRead(en: 'Dropped off', ar: 'نزل من الحافلة'), SchooKeepColors.greenChipBg, SchooKeepColors.greenChipText),
      RiderStatus.absent => (context.trRead(en: 'Absent', ar: 'غائب'), SchooKeepColors.amberChipBg, SchooKeepColors.amberText),
    };

String relationshipLabel(BuildContext context, String? rel) {
  final r = (rel ?? '').trim().toLowerCase();
  const map = <String, (String, String)>{
    'father': ('Father', 'الأب'),
    'mother': ('Mother', 'الأم'),
    'parent': ('Parent', 'ولي الأمر'),
    'guardian': ('Guardian', 'ولي الأمر'),
    'brother': ('Brother', 'الأخ'),
    'sister': ('Sister', 'الأخت'),
    'grandfather': ('Grandfather', 'الجد'),
    'grandmother': ('Grandmother', 'الجدة'),
    'uncle': ('Uncle', 'العم / الخال'),
    'aunt': ('Aunt', 'العمة / الخالة'),
    'driver': ('Family driver', 'سائق العائلة'),
    'nanny': ('Nanny', 'المربية'),
  };
  final hit = map[r];
  if (hit != null) return context.trRead(en: hit.$1, ar: hit.$2);
  return rel?.isNotEmpty == true ? rel! : context.trRead(en: 'Authorised person', ar: 'شخص مفوَّض');
}

DateTime? parseTime(String? iso) => iso == null ? null : DateTime.tryParse(iso)?.toLocal();

String fmtTime(DateTime? d) => d == null ? '' : DateFormat('HH:mm').format(d);

String fmtDate(DateTime? d) => d == null ? '' : DateFormat(JoTokens.dateFormat).format(d);

void showBusSnack(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text, style: const TextStyle(fontSize: 15)),
      backgroundColor: error ? SchooKeepColors.error : null,
      duration: const Duration(seconds: 5),
    ));
}

// ---------------------------------------------------------------------------
// State views
// ---------------------------------------------------------------------------

class BusLoadingView extends StatelessWidget {
  const BusLoadingView({super.key});

  @override
  Widget build(BuildContext context) =>
      const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator()));
}

class BusErrorView extends StatelessWidget {
  const BusErrorView({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(LucideIcons.wifiOff, size: 40, color: SchooKeepColors.error),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, color: SchooKeepColors.textPrimary)),
          const SizedBox(height: 16),
          SchooKeepButton(
            label: context.tr(en: 'Try again', ar: 'إعادة المحاولة'),
            icon: LucideIcons.refreshCw,
            height: 56,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}

class BusEmptyView extends StatelessWidget {
  const BusEmptyView({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: SchooKeepColors.textSecondary),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, color: SchooKeepColors.textSecondary)),
        ],
      ),
    );
  }
}

/// Renders a [DataState] with the standard loading / error views.
class BusDataView<T> extends StatelessWidget {
  const BusDataView({super.key, required this.state, required this.onRetry, required this.builder});

  final DataState<T> state;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) => switch (state) {
        DataLoading<T>() => const BusLoadingView(),
        DataError<T>(:final message) => BusErrorView(message: message, onRetry: onRetry),
        DataLoaded<T>(:final data) => builder(data),
      };
}

// ---------------------------------------------------------------------------
// Pieces
// ---------------------------------------------------------------------------

/// Round photo with initials when there is no photo (or it fails to load).
class PersonAvatar extends StatelessWidget {
  const PersonAvatar({super.key, this.photoUrl, required this.initials, this.size = 48});

  final String? photoUrl;
  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: SchooKeepColors.brandGreenLight, shape: BoxShape.circle),
      child: Text(initials,
          style: TextStyle(fontSize: size * 0.36, fontWeight: FontWeight.w700, color: SchooKeepColors.primary)),
    );
    final url = photoUrl;
    if (url == null || url.isEmpty) return fallback;
    return ClipOval(
      child: Image.network(url, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback),
    );
  }
}

/// Section title in capitals-free, readable size.
class BusSectionTitle extends StatelessWidget {
  const BusSectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(text,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: SchooKeepColors.textPrimary)),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Chips to switch between the driver's routes (shown only with 2+ routes).
class RouteSwitcher extends StatelessWidget {
  const RouteSwitcher({super.key, required this.day});

  final BusDay day;

  @override
  Widget build(BuildContext context) {
    if (day.routes.length < 2) return const SizedBox.shrink();
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: day.routes.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final r = day.routes[i];
          final selected = r.id == day.current?.id;
          return ChoiceChip(
            selected: selected,
            showCheckmark: false,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            selectedColor: SchooKeepColors.primary,
            labelStyle: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : SchooKeepColors.textPrimary,
            ),
            label: Text('${periodLabel(context, r.period)} · ${r.busNumber ?? r.name}'),
            onSelected: (_) => context.read<BusDayCubit>().select(r.id),
          );
        },
      ),
    );
  }
}

/// Active weather advisory for the school, if any. Shows nothing otherwise.
class BusAdvisoryBanner extends StatelessWidget {
  const BusAdvisoryBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LoadCubit<WeatherAdvisory?>(() => sl<SystemRepository>().activeAdvisory()),
      child: BlocBuilder<LoadCubit<WeatherAdvisory?>, DataState<WeatherAdvisory?>>(
        builder: (context, state) {
          if (state is! DataLoaded<WeatherAdvisory?> || state.data == null) return const SizedBox.shrink();
          final a = state.data!;
          final text = context.isRTL && (a.messageAr?.isNotEmpty ?? false) ? a.messageAr! : a.message;
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: SchooKeepColors.amberBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: SchooKeepColors.warning),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(LucideIcons.cloudSun, color: SchooKeepColors.amberText, size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.tr(en: 'Weather advisory', ar: 'تنبيه جوي'),
                          style: const TextStyle(fontWeight: FontWeight.w700, color: SchooKeepColors.amberText, fontSize: 15)),
                      const SizedBox(height: 4),
                      Text(text, style: const TextStyle(color: SchooKeepColors.amberText, fontSize: 14)),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Emergency number for Jordan (ambulance, civil defence, police).
///
/// Opens the phone's dialler with 911; where the device cannot call it shows
/// the number in large type with a copy action.
class BusEmergencyButton extends StatelessWidget {
  const BusEmergencyButton({super.key});

  Future<void> _open(BuildContext context) async {
    if (await Launch.call(JoTokens.emergencyNumber)) return;
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr(en: 'Emergency', ar: 'طوارئ')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.tr(
                en: 'Call the emergency number from your phone (ambulance, civil defence, police):',
                ar: 'اتصل برقم الطوارئ من هاتفك (الإسعاف، الدفاع المدني، الشرطة):',
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            const Text(JoTokens.emergencyNumber,
                style: TextStyle(fontSize: 48, fontWeight: FontWeight.w800, color: SchooKeepColors.error)),
            const SizedBox(height: 8),
            Text(
              context.tr(
                en: 'Then tell the school nurse from the Messages tab.',
                ar: 'ثم أبلغ ممرضة المدرسة من تبويب الرسائل.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: SchooKeepColors.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(const ClipboardData(text: JoTokens.emergencyNumber));
              if (dialogContext.mounted) Navigator.of(dialogContext).pop();
            },
            child: Text(context.tr(en: 'Copy number', ar: 'نسخ الرقم')),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(context.tr(en: 'Close', ar: 'إغلاق')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SchooKeepButton(
      label: context.tr(en: 'Emergency ${JoTokens.emergencyNumber}', ar: 'طوارئ ${JoTokens.emergencyNumber}'),
      icon: LucideIcons.phoneCall,
      variant: SchooKeepButtonVariant.danger,
      height: 56,
      onPressed: () => _open(context),
    );
  }
}

/// Large two-line action tile used for links to other driver screens.
class BusLinkTile extends StatelessWidget {
  const BusLinkTile({super.key, required this.icon, required this.title, this.subtitle, required this.onTap, this.badge});

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final int? badge;

  @override
  Widget build(BuildContext context) {
    return SchooKeepCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, size: 26, color: SchooKeepColors.primary),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                if (subtitle != null)
                  Text(subtitle!, style: const TextStyle(fontSize: 13, color: SchooKeepColors.textSecondary)),
              ],
            ),
          ),
          if (badge != null && badge! > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: SchooKeepColors.error, borderRadius: BorderRadius.circular(999)),
              child: Text('$badge', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          const SizedBox(width: 6),
          const RtlIcon(LucideIcons.chevronRight, size: 22, color: SchooKeepColors.textSecondary),
        ],
      ),
    );
  }
}

/// The only health detail a driver receives: severe and life-threatening
/// allergies, so they know to call 911 and the nurse if the child reacts.
class SevereAllergyNote extends StatelessWidget {
  const SevereAllergyNote({super.key, required this.student});

  final Student student;

  @override
  Widget build(BuildContext context) {
    final severe = student.allergens.where((a) => a.isSevere).toList();
    final names = severe.map((a) => context.isRTL ? (a.allergenAr ?? a.allergen) : a.allergen).join(context.isRTL ? '، ' : ', ');
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(children: [
        const Icon(LucideIcons.alertTriangle, size: 14, color: SchooKeepColors.error),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            context.tr(
              en: 'Severe allergy: $names. If they react, call ${JoTokens.emergencyNumber} and the nurse.',
              ar: 'حساسية شديدة: $names. عند حدوث تفاعل اتصل بالرقم ${JoTokens.emergencyNumber} وبالممرضة.',
            ),
            style: const TextStyle(fontSize: 12, color: SchooKeepColors.error, fontWeight: FontWeight.w600),
          ),
        ),
      ]),
    );
  }
}
