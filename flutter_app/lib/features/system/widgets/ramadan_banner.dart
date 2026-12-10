import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/auth/session.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/auth_user.dart';
import '../../../data/repositories/school_admin_repository.dart';

/// A dismissible Ramadan banner over the app, shown during Ramadan to signed-in
/// users of a school that has Ramadan mode switched on (School details).
/// Dismissed, it collapses to a crescent button in the bottom corner.
///
/// The app shell places it and passes [active] (whether it is Ramadan today).
/// It sits above the router, so it navigates with [appRouter].
class RamadanBanner extends StatefulWidget {
  const RamadanBanner({super.key, this.active = true});

  /// Whether it is Ramadan; when false the banner renders nothing.
  final bool active;

  @override
  State<RamadanBanner> createState() => _RamadanBannerState();
}

class _RamadanBannerState extends State<RamadanBanner> {
  bool _dismissed = false;
  bool _schoolModeOn = false;
  int? _checkedFor;

  @override
  void initState() {
    super.initState();
    Session.current.addListener(_onSession);
    _onSession();
  }

  @override
  void didUpdateWidget(RamadanBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _onSession();
  }

  @override
  void dispose() {
    Session.current.removeListener(_onSession);
    super.dispose();
  }

  /// Reads the school's Ramadan mode once per signed-in user.
  Future<void> _onSession() async {
    final AuthUser? user = Session.user;
    if (user == null) {
      if (mounted) setState(() => _schoolModeOn = false);
      _checkedFor = null;
      return;
    }
    if (!widget.active || _checkedFor == user.id) return;
    _checkedFor = user.id;
    try {
      final school = await sl<SchoolAdminRepository>().school();
      if (mounted) setState(() => _schoolModeOn = school.ramadanMode);
    } catch (_) {
      // Without the setting the banner stays hidden.
    }
  }

  void _open() {
    final role = Session.user?.role;
    appRouter.push(role == 'nurse' ? '/nurse/daily-doses' : '/system/ramadan');
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active || !_schoolModeOn || Session.user == null) return const SizedBox.shrink();
    final isNurse = Session.user?.role == 'nurse';

    if (_dismissed) {
      return PositionedDirectional(
        bottom: 96,
        end: 16,
        child: Material(
          color: SchooKeepColors.warning,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => setState(() => _dismissed = false),
            child: Tooltip(
              message: context.tr(en: 'Ramadan mode', ar: 'وضع رمضان'),
              child: const SizedBox(width: 40, height: 40, child: Icon(LucideIcons.moon, size: 20, color: Colors.white)),
            ),
          ),
        ),
      );
    }

    return Positioned(
      top: 56,
      left: 16,
      right: 16,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 361),
          child: Container(
            decoration: BoxDecoration(
              color: SchooKeepColors.amberBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: SchooKeepColors.warning),
              boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2))],
            ),
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: SchooKeepColors.amberChipBg, shape: BoxShape.circle),
                  child: const Icon(LucideIcons.moon, size: 18, color: Color(0xFFD97706)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr(en: 'Ramadan Kareem', ar: 'رمضان كريم'),
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: SchooKeepColors.amberText),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isNurse
                            ? context.tr(en: 'Fasting students may need new dose times.', ar: 'قد يحتاج الطلاب الصائمون إلى مواعيد جرعات جديدة.')
                            : context.tr(en: 'Tell the nurse if your child fasts and takes medicine at school.',
                                ar: 'أبلغ الممرض إذا كان طفلك صائماً ويتناول دواءً في المدرسة.'),
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: SchooKeepColors.textSecondary),
                      ),
                      const SizedBox(height: 2),
                      GestureDetector(
                        onTap: _open,
                        child: Text(
                          isNurse
                              ? context.tr(en: 'Check today\'s dose times', ar: 'راجع مواعيد جرعات اليوم')
                              : context.tr(en: 'What Ramadan mode means', ar: 'ماذا يعني وضع رمضان'),
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: SchooKeepColors.primary),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 44,
                  height: 44,
                  child: IconButton(
                    tooltip: context.tr(en: 'Hide', ar: 'إخفاء'),
                    onPressed: () => setState(() => _dismissed = true),
                    icon: const Icon(LucideIcons.x, size: 16, color: Color(0xFF94A3B8)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
