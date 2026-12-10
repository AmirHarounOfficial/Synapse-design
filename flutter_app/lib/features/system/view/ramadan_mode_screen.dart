import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/auth/session.dart';
import '../../../core/constants/jo_tokens.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/parent_account.dart';
import '../../../data/repositories/school_admin_repository.dart';
import '../widgets/system_page.dart';

/// `/system/ramadan`: Ramadan mode for the school. The nurse switches it on in
/// School details; here everyone sees what it means for them.
class RamadanModeScreen extends StatefulWidget {
  const RamadanModeScreen({super.key});

  @override
  State<RamadanModeScreen> createState() => _RamadanModeScreenState();
}

class _RamadanModeScreenState extends State<RamadanModeScreen> {
  SchoolInfo? _school;
  String? _error;
  bool _loading = true;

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
      final s = await sl<SchoolAdminRepository>().school();
      if (mounted) {
        setState(() {
          _school = s;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = SchoolAdminRepository.messageFor(e);
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = context.tr(en: 'Ramadan mode', ar: 'وضع رمضان');
    if (_loading) return SystemPage(title: title, body: const SystemLoading());
    if (_error != null) {
      return SystemPage(
        title: title,
        body: SystemMessage(
          icon: LucideIcons.alertCircle,
          color: SchooKeepColors.error,
          title: context.tr(en: 'Could not load the school settings', ar: 'تعذّر تحميل إعدادات المدرسة'),
          text: _error,
          onRetry: _load,
        ),
      );
    }

    final on = _school?.ramadanMode ?? false;
    final now = DateTime.now();
    final isRamadan = DateFormatter.isRamadanActive(now);
    final role = Session.user?.role;
    final hijri = DateFormatter.toHijri(now, context.languageCode);

    final points = switch (role) {
      'nurse' => [
          context.tr(
            en: 'Review the dose times of fasting students with their parents. A dose can often move to before dawn or after sunset.',
            ar: 'راجع مع أولياء الأمور مواعيد جرعات الطلاب الصائمين، فكثيراً ما يمكن نقل الجرعة إلى ما قبل الفجر أو بعد المغرب.',
          ),
          context.tr(
            en: 'Watch for dehydration and low blood sugar, especially in students with diabetes.',
            ar: 'انتبه لعلامات الجفاف وانخفاض السكر، خاصة لدى الطلاب المصابين بالسكري.',
          ),
        ],
      'bus_driver' => [
          context.tr(
            en: 'School hours may change during Ramadan. Check the route times the school sends you.',
            ar: 'قد يتغير الدوام المدرسي في رمضان. تحقق من مواعيد الخط التي ترسلها المدرسة.',
          ),
        ],
      _ => [
          context.tr(
            en: 'If your child takes medicine at school and is fasting, tell the school nurse so the dose time can be agreed.',
            ar: 'إذا كان طفلك يتناول دواءً في المدرسة وهو صائم، فأبلغ ممرض المدرسة للاتفاق على موعد الجرعة.',
          ),
          context.tr(
            en: 'School hours during Ramadan are set by the ${JoTokens.educationAuthority} and announced by the school.',
            ar: 'تحدد ${JoTokens.educationAuthorityAr} الدوام المدرسي في رمضان وتعلنه المدرسة.',
          ),
        ],
    };

    return SystemPage(
      title: title,
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SchooKeepCard(
              color: SchooKeepColors.amberBg,
              borderColor: SchooKeepColors.warning.withAlpha(90),
              child: Row(
                children: [
                  const Icon(LucideIcons.moon, size: 32, color: SchooKeepColors.warning),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isRamadan ? context.tr(en: 'Ramadan Kareem', ar: 'رمضان كريم') : title,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: SchooKeepColors.amberText),
                        ),
                        const SizedBox(height: 4),
                        Text(hijri, style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary)),
                      ],
                    ),
                  ),
                  SchooKeepBadge(
                    label: on ? context.tr(en: 'On', ar: 'مفعّل') : context.tr(en: 'Off', ar: 'متوقف'),
                    background: on ? SchooKeepColors.primary : SchooKeepColors.border,
                    foreground: on ? Colors.white : SchooKeepColors.textSecondary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              on
                  ? context.tr(
                      en: 'Your school has switched Ramadan mode on: the app shows Ramadan reminders.',
                      ar: 'فعّلت مدرستك وضع رمضان: يعرض التطبيق تذكيرات رمضان.',
                    )
                  : context.tr(
                      en: 'Ramadan mode is off for your school.',
                      ar: 'وضع رمضان متوقف في مدرستك.',
                    ),
              style: const TextStyle(fontSize: 13, color: SchooKeepColors.textSecondary),
            ),
            const SizedBox(height: 12),
            for (final p in points)
              SchooKeepCard(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(LucideIcons.checkCircle2, size: 16, color: SchooKeepColors.primary),
                    const SizedBox(width: 8),
                    Expanded(child: Text(p, style: const TextStyle(fontSize: 13, height: 1.5))),
                  ],
                ),
              ),
            if (role == 'nurse') ...[
              const SizedBox(height: 8),
              SchooKeepButton(
                label: context.tr(en: 'Today\'s doses', ar: 'جرعات اليوم'),
                icon: LucideIcons.pill,
                onPressed: () => context.go('/nurse/daily-doses'),
              ),
              const SizedBox(height: 10),
              SchooKeepButton(
                label: on
                    ? context.tr(en: 'Switch off in School details', ar: 'الإيقاف من بيانات المدرسة')
                    : context.tr(en: 'Switch on in School details', ar: 'التفعيل من بيانات المدرسة'),
                icon: LucideIcons.settings2,
                variant: SchooKeepButtonVariant.outline,
                onPressed: () => context.go('/nurse/school/details'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
