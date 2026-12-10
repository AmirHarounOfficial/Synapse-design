import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/parent_account.dart';
import '../../../../data/repositories/school_admin_repository.dart';
import '../cubit/load_cubit.dart';
import '../widgets/school_widgets.dart';

/// `/nurse/school/parents`: parent accounts and invitation codes.
class SchoolParentsScreen extends StatefulWidget {
  const SchoolParentsScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<SchoolParentsScreen> createState() => _SchoolParentsScreenState();
}

class _SchoolParentsScreenState extends State<SchoolParentsScreen> {
  String _query = '';
  Timer? _debounce;
  late final _parents = LoadCubit<List<ParentAccount>>(() async => (await sl<SchoolAdminRepository>().parents(query: _query)).items);
  late final _invitations = LoadCubit<List<ParentInvitation>>(() async => (await sl<SchoolAdminRepository>().invitations()).items);

  @override
  void dispose() {
    _debounce?.cancel();
    _parents.close();
    _invitations.close();
    super.dispose();
  }

  Future<void> _invite() async {
    final created = await context.push<bool>('/nurse/school/parents/invite');
    if (created == true) _invitations.load(quiet: true);
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [BlocProvider.value(value: _parents), BlocProvider.value(value: _invitations)],
      child: DefaultTabController(
        length: 2,
        initialIndex: widget.initialTab,
        child: SchoolPage(
          title: context.tr(en: 'Parents', ar: 'أولياء الأمور'),
          scrollable: false,
          actions: [
            BarAction(
              icon: LucideIcons.ticket,
              tooltip: context.tr(en: 'Invite a parent', ar: 'دعوة ولي أمر'),
              onPressed: _invite,
            ),
          ],
          body: Column(
            children: [
              Container(
                color: SchooKeepColors.surface,
                child: TabBar(
                  labelColor: SchooKeepColors.primary,
                  unselectedLabelColor: SchooKeepColors.textSecondary,
                  indicatorColor: SchooKeepColors.primary,
                  tabs: [
                    Tab(text: context.tr(en: 'Accounts', ar: 'الحسابات')),
                    Tab(text: context.tr(en: 'Invitation codes', ar: 'رموز الدعوة')),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _ParentsTab(
                      onSearch: (v) {
                        _debounce?.cancel();
                        _debounce = Timer(const Duration(milliseconds: 350), () {
                          _query = v.trim();
                          _parents.load(quiet: true);
                        });
                      },
                    ),
                    _InvitationsTab(onInvite: _invite),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ParentsTab extends StatelessWidget {
  const _ParentsTab({required this.onSearch});

  final ValueChanged<String> onSearch;

  Future<void> _resetPassword(BuildContext context, ParentAccount p) async {
    final ok = await confirmAction(
      context,
      title: context.trRead(en: 'Reset password?', ar: 'إعادة تعيين كلمة المرور؟'),
      message: context.trRead(
        en: '${p.name} will get a new temporary password. Their current password stops working.',
        ar: 'سيحصل ${p.name} على كلمة مرور مؤقتة جديدة، وتتوقف كلمة المرور الحالية عن العمل.',
      ),
      confirmLabel: context.trRead(en: 'Reset', ar: 'إعادة تعيين'),
    );
    if (!ok || !context.mounted) return;
    try {
      final password = await sl<SchoolAdminRepository>().resetParentPassword(p.id);
      if (!context.mounted) return;
      await showOnceDialog(
        context,
        title: context.trRead(en: 'Temporary password', ar: 'كلمة المرور المؤقتة'),
        value: password,
        explanation: context.trRead(
          en: 'Shown only once. Give it to ${p.name} in person or by phone. They sign in with ${p.email ?? 'their email'} and this password, then choose a new one.',
          ar: 'تظهر مرة واحدة فقط. سلّمها إلى ${p.name} شخصياً أو هاتفياً. يسجّل الدخول ببريده الإلكتروني وكلمة المرور هذه ثم يختار كلمة مرور جديدة.',
        ),
      );
    } catch (e) {
      if (context.mounted) showSnack(context, SchoolAdminRepository.messageFor(e), error: true);
    }
  }

  Future<void> _deactivate(BuildContext context, ParentAccount p) async {
    final ok = await confirmAction(
      context,
      title: context.trRead(en: 'Deactivate account?', ar: 'إيقاف الحساب؟'),
      message: context.trRead(
        en: '${p.name} will no longer be able to sign in or see their children\'s records.',
        ar: 'لن يتمكن ${p.name} من تسجيل الدخول أو رؤية سجلات أبنائه.',
      ),
      confirmLabel: context.trRead(en: 'Deactivate', ar: 'إيقاف'),
      danger: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await sl<SchoolAdminRepository>().deactivateParent(p.id);
      if (!context.mounted) return;
      showSnack(context, context.trRead(en: 'Account deactivated', ar: 'تم إيقاف الحساب'));
      context.read<LoadCubit<List<ParentAccount>>>().load(quiet: true);
    } catch (e) {
      if (context.mounted) showSnack(context, SchoolAdminRepository.messageFor(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => context.read<LoadCubit<List<ParentAccount>>>().load(quiet: true),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: SearchField(hint: context.tr(en: 'Search by name or phone', ar: 'ابحث بالاسم أو الهاتف'), onChanged: onSearch),
          ),
          LoadView<List<ParentAccount>>(
            isEmpty: (l) => l.isEmpty,
            emptyIcon: LucideIcons.users,
            emptyTitle: context.tr(en: 'No parent accounts', ar: 'لا توجد حسابات أولياء أمور'),
            emptyText: context.tr(
              en: 'Parents join with an invitation code. Create one in the Invitation codes tab.',
              ar: 'ينضم أولياء الأمور برمز دعوة. أنشئ رمزاً من تبويب رموز الدعوة.',
            ),
            builder: (context, parents) => Column(
              children: [
                for (final p in parents)
                  ListCard(
                    icon: LucideIcons.user,
                    iconColor: p.isActive ? SchooKeepColors.secondary : SchooKeepColors.textSecondary,
                    title: p.name,
                    subtitle: [p.phone, p.email].whereType<String>().join(' · '),
                    extra: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (!p.isActive) StatusPill(label: context.tr(en: 'Deactivated', ar: 'موقوف'), color: SchooKeepColors.error),
                        for (final c in p.children)
                          StatusPill(
                            label: '${c.name} · ${gradeLabel(context, c.grade)}'
                                '${c.relationship != null ? ' · ${relationshipLabel(context, c.relationship)}' : ''}',
                            color: SchooKeepColors.primary,
                          ),
                      ],
                    ),
                    trailing: !p.isActive
                        ? null
                        : PopupMenuButton<String>(
                            icon: const Icon(LucideIcons.moreHorizontal, size: 18, color: SchooKeepColors.textSecondary),
                            onSelected: (v) => v == 'reset' ? _resetPassword(context, p) : _deactivate(context, p),
                            itemBuilder: (ctx) => [
                              PopupMenuItem(value: 'reset', child: Text(context.tr(en: 'Reset password', ar: 'إعادة تعيين كلمة المرور'))),
                              PopupMenuItem(
                                value: 'deactivate',
                                child: Text(context.tr(en: 'Deactivate', ar: 'إيقاف الحساب'),
                                    style: const TextStyle(color: SchooKeepColors.error)),
                              ),
                            ],
                          ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InvitationsTab extends StatelessWidget {
  const _InvitationsTab({required this.onInvite});

  final VoidCallback onInvite;

  Future<void> _revoke(BuildContext context, ParentInvitation inv) async {
    final ok = await confirmAction(
      context,
      title: context.trRead(en: 'Cancel this code?', ar: 'إلغاء هذا الرمز؟'),
      message: context.trRead(
        en: 'The code ${inv.code} will stop working.',
        ar: 'سيتوقف الرمز ${inv.code} عن العمل.',
      ),
      confirmLabel: context.trRead(en: 'Cancel code', ar: 'إلغاء الرمز'),
      danger: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await sl<SchoolAdminRepository>().revokeInvitation(inv.id);
      if (!context.mounted) return;
      showSnack(context, context.trRead(en: 'Code cancelled', ar: 'تم إلغاء الرمز'));
      context.read<LoadCubit<List<ParentInvitation>>>().load(quiet: true);
    } catch (e) {
      if (context.mounted) showSnack(context, SchoolAdminRepository.messageFor(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => context.read<LoadCubit<List<ParentInvitation>>>().load(quiet: true),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: OutlinedButton.icon(
              onPressed: onInvite,
              icon: const Icon(LucideIcons.plus, size: 16),
              label: Text(context.tr(en: 'New invitation code', ar: 'رمز دعوة جديد')),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
            ),
          ),
          LoadView<List<ParentInvitation>>(
            isEmpty: (l) => l.isEmpty,
            emptyIcon: LucideIcons.ticket,
            emptyTitle: context.tr(en: 'No invitation codes', ar: 'لا توجد رموز دعوة'),
            builder: (context, list) => Column(
              children: [
                for (final inv in list)
                  ListCard(
                    icon: LucideIcons.ticket,
                    iconColor: invitationStatusColor(inv.status),
                    title: '${inv.name}${inv.relationship != null ? ' (${relationshipLabel(context, inv.relationship)})' : ''}',
                    subtitle: [
                      context.tr(en: 'For ${inv.studentName ?? '—'}', ar: 'للطالب ${inv.studentName ?? '—'}'),
                      ?inv.phone,
                      if (inv.status == 'pending' && inv.expiresAt != null)
                        context.tr(en: 'Expires ${fmtDate(context, inv.expiresAt)}', ar: 'ينتهي ${fmtDate(context, inv.expiresAt)}'),
                      if (inv.status == 'accepted' && inv.acceptedAt != null)
                        context.tr(en: 'Joined ${fmtDate(context, inv.acceptedAt)}', ar: 'انضم ${fmtDate(context, inv.acceptedAt)}'),
                    ].join(' · '),
                    extra: Row(
                      children: [
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(inv.code,
                              style: const TextStyle(
                                  fontFamily: 'monospace', fontWeight: FontWeight.w800, letterSpacing: 2, color: SchooKeepColors.primary)),
                        ),
                        const SizedBox(width: 8),
                        StatusPill(label: invitationStatusLabel(context, inv.status), color: invitationStatusColor(inv.status)),
                      ],
                    ),
                    onTap: inv.status == 'pending' ? () => showInvitationCode(context, inv) : null,
                    trailing: inv.status == 'pending'
                        ? IconButton(
                            icon: const Icon(LucideIcons.xCircle, size: 18, color: SchooKeepColors.error),
                            tooltip: context.tr(en: 'Cancel code', ar: 'إلغاء الرمز'),
                            onPressed: () => _revoke(context, inv),
                          )
                        : null,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String invitationStatusLabel(BuildContext context, String status) => switch (status) {
      'accepted' => context.tr(en: 'Accepted', ar: 'مقبول'),
      'expired' => context.tr(en: 'Expired', ar: 'منتهي'),
      _ => context.tr(en: 'Pending', ar: 'بانتظار الاستخدام'),
    };

Color invitationStatusColor(String status) => switch (status) {
      'accepted' => SchooKeepColors.accent,
      'expired' => SchooKeepColors.textSecondary,
      _ => SchooKeepColors.warning,
    };

/// How a parent uses the code, in both languages.
String invitationHowTo(BuildContext context) => context.trRead(
      en: 'The parent installs SchooKeep, taps "I have a school invitation code" on the sign-in screen, enters this code and creates their account. They are then linked to the child.',
      ar: 'يثبّت ولي الأمر تطبيق SchooKeep، ثم يضغط "لديّ رمز دعوة من المدرسة" في شاشة تسجيل الدخول، ويدخل هذا الرمز وينشئ حسابه، فيُربط بالطالب.',
    );

Future<void> showInvitationCode(BuildContext context, ParentInvitation inv) => showOnceDialog(
      context,
      title: context.trRead(en: 'Invitation code', ar: 'رمز الدعوة'),
      value: inv.code,
      explanation: invitationHowTo(context),
    );
