import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/auth/session.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/staff.dart';
import '../../../../data/repositories/staff_repository.dart';
import '../cubit/load_cubit.dart';
import '../widgets/school_widgets.dart';

/// Staff roles in Jordan.
const List<String> staffRoles = ['nurse', 'bus_driver'];

/// Shows the temporary password the server just returned, once.
Future<void> showTemporaryPassword(BuildContext context, Staff staff) async {
  final password = sl<StaffRepository>().lastTemporaryPassword;
  sl<StaffRepository>().lastTemporaryPassword = null;
  if (password == null || password.isEmpty) return;
  await showOnceDialog(
    context,
    title: context.trRead(en: 'Temporary password', ar: 'كلمة المرور المؤقتة'),
    value: password,
    explanation: context.trRead(
      en: 'Shown only once. Give it to ${staff.name} in person. They sign in with ${staff.email} and this password, then choose a new one.',
      ar: 'تظهر مرة واحدة فقط. سلّمها إلى ${staff.name} شخصياً. يسجّل الدخول بالبريد ${staff.email} وكلمة المرور هذه ثم يختار كلمة مرور جديدة.',
    ),
  );
}

/// `/nurse/school/staff`: nurses and bus drivers.
class SchoolStaffScreen extends StatefulWidget {
  const SchoolStaffScreen({super.key});

  @override
  State<SchoolStaffScreen> createState() => _SchoolStaffScreenState();
}

class _SchoolStaffScreenState extends State<SchoolStaffScreen> {
  String _role = 'all';
  late final _cubit = LoadCubit<List<Staff>>(() async {
    final page = await sl<StaffRepository>().list(role: _role == 'all' ? null : _role);
    return page.items.where((s) => staffRoles.contains(s.role)).toList();
  });

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _open(String path) async {
    final changed = await context.push<bool>(path);
    if (changed == true) _cubit.load(quiet: true);
  }

  Future<void> _reset(Staff s) async {
    final ok = await confirmAction(
      context,
      title: context.trRead(en: 'Reset password?', ar: 'إعادة تعيين كلمة المرور؟'),
      message: context.trRead(
        en: '${s.name} will get a new temporary password. Their current password stops working.',
        ar: 'سيحصل ${s.name} على كلمة مرور مؤقتة جديدة، وتتوقف كلمة المرور الحالية عن العمل.',
      ),
      confirmLabel: context.trRead(en: 'Reset', ar: 'إعادة تعيين'),
    );
    if (!ok || !mounted) return;
    try {
      final updated = await sl<StaffRepository>().resetPassword(s.id);
      if (mounted) await showTemporaryPassword(context, updated);
    } catch (e) {
      if (mounted) showSnack(context, StaffRepository.messageFor(e), error: true);
    }
  }

  Future<void> _deactivate(Staff s) async {
    final ok = await confirmAction(
      context,
      title: context.trRead(en: 'Deactivate account?', ar: 'إيقاف الحساب؟'),
      message: context.trRead(
        en: '${s.name} will no longer be able to sign in.',
        ar: 'لن يتمكن ${s.name} من تسجيل الدخول بعد الآن.',
      ),
      confirmLabel: context.trRead(en: 'Deactivate', ar: 'إيقاف'),
      danger: true,
    );
    if (!ok || !mounted) return;
    try {
      await sl<StaffRepository>().deactivate(s.id);
      if (!mounted) return;
      showSnack(context, context.trRead(en: 'Account deactivated', ar: 'تم إيقاف الحساب'));
      _cubit.load(quiet: true);
    } catch (e) {
      // The server refuses to deactivate the last active nurse and says why.
      if (mounted) showSnack(context, StaffRepository.messageFor(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = Session.user?.id;
    return BlocProvider.value(
      value: _cubit,
      child: SchoolPage(
        title: context.tr(en: 'Staff', ar: 'الموظفون'),
        actions: [
          BarAction(
            icon: LucideIcons.userPlus,
            tooltip: context.tr(en: 'Add staff member', ar: 'إضافة موظف'),
            onPressed: () => _open('/nurse/school/staff/new'),
          ),
        ],
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: ChoiceRow<String>(
                options: [
                  ('all', context.tr(en: 'All', ar: 'الكل')),
                  ('nurse', context.tr(en: 'Nurses', ar: 'الممرضون')),
                  ('bus_driver', context.tr(en: 'Bus drivers', ar: 'سائقو الحافلات')),
                ],
                selected: _role,
                onSelected: (v) {
                  setState(() => _role = v);
                  _cubit.load(quiet: true);
                },
              ),
            ),
            LoadView<List<Staff>>(
              isEmpty: (l) => l.isEmpty,
              emptyIcon: LucideIcons.userCog,
              emptyTitle: context.tr(en: 'No staff accounts', ar: 'لا توجد حسابات موظفين'),
              builder: (context, staff) => Column(
                children: [
                  for (final s in staff)
                    ListCard(
                      icon: s.role == 'bus_driver' ? LucideIcons.bus : LucideIcons.stethoscope,
                      iconColor: s.isActive ? (s.role == 'bus_driver' ? SchooKeepColors.warning : SchooKeepColors.primary) : SchooKeepColors.textSecondary,
                      title: s.id == me ? '${s.name} ${context.tr(en: '(you)', ar: '(أنت)')}' : s.name,
                      subtitle: [s.email, ?s.phone].join(' · '),
                      extra: Wrap(spacing: 6, runSpacing: 6, children: [
                        StatusPill(label: roleLabel(context, s.role), color: SchooKeepColors.secondary),
                        if (!s.isActive) StatusPill(label: context.tr(en: 'Deactivated', ar: 'موقوف'), color: SchooKeepColors.error),
                      ]),
                      onTap: () => _open('/nurse/school/staff/${s.id}/edit'),
                      trailing: PopupMenuButton<String>(
                        icon: const Icon(LucideIcons.moreHorizontal, size: 18, color: SchooKeepColors.textSecondary),
                        onSelected: (v) => switch (v) {
                          'edit' => _open('/nurse/school/staff/${s.id}/edit'),
                          'reset' => _reset(s),
                          _ => _deactivate(s),
                        },
                        itemBuilder: (ctx) => [
                          PopupMenuItem(value: 'edit', child: Text(context.tr(en: 'Edit', ar: 'تعديل'))),
                          if (s.isActive)
                            PopupMenuItem(value: 'reset', child: Text(context.tr(en: 'Reset password', ar: 'إعادة تعيين كلمة المرور'))),
                          if (s.isActive && s.id != me)
                            PopupMenuItem(
                              value: 'deactivate',
                              child: Text(context.tr(en: 'Deactivate', ar: 'إيقاف الحساب'),
                                  style: const TextStyle(color: SchooKeepColors.error)),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
