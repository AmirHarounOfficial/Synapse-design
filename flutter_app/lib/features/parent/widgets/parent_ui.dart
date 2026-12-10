import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/auth/session.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/localization/locale_cubit.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/auth_user.dart';

/// The signed-in parent's children and the one the screens show.
///
/// Every parent screen works on one child at a time; the selection is shared
/// so switching on one tab keeps the same child on the others.
abstract final class ParentChildren {
  static final ValueNotifier<int?> selectedId = ValueNotifier<int?>(null);

  static List<ChildSummary> get all => Session.user?.children ?? const [];

  static ChildSummary? get selected {
    final list = all;
    if (list.isEmpty) return null;
    return list.firstWhere((c) => c.id == selectedId.value, orElse: () => list.first);
  }

  static void select(int id) => selectedId.value = id;

  static ChildSummary? byId(int id) {
    for (final c in all) {
      if (c.id == id) return c;
    }
    return null;
  }
}

/// The child's name in the current language.
String childName(BuildContext context, ChildSummary c) =>
    context.isRTL && (c.nameAr?.isNotEmpty ?? false) ? c.nameAr! : c.name;

String firstName(BuildContext context, ChildSummary c) => childName(context, c).split(' ').first;

/// Builds [builder] for the selected child, with a switcher above it when the
/// parent has more than one child. Changing the child rebuilds [builder] from
/// scratch (new key), so its data is loaded again for that child.
class ChildScope extends StatelessWidget {
  const ChildScope({super.key, required this.builder, this.showSwitcher = true});

  final Widget Function(BuildContext context, ChildSummary child) builder;
  final bool showSwitcher;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Session.current, ParentChildren.selectedId]),
      builder: (context, _) {
        final child = ParentChildren.selected;
        if (child == null) return const NoChildState();
        return Column(
          children: [
            if (showSwitcher) const ChildSwitcher(),
            Expanded(child: KeyedSubtree(key: ValueKey(child.id), child: builder(context, child))),
          ],
        );
      },
    );
  }
}

class NoChildState extends StatelessWidget {
  const NoChildState({super.key});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.users, size: 40, color: SchooKeepColors.textSecondary),
              const SizedBox(height: 12),
              Text(
                context.tr(en: 'No child is linked to your account yet', ar: 'لا يوجد طفل مرتبط بحسابك بعد'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                context.tr(
                  en: 'Ask the school nurse for an invitation code for your child.',
                  ar: 'اطلب من ممرضة المدرسة رمز دعوة لطفلك.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(color: SchooKeepColors.textSecondary),
              ),
            ],
          ),
        ),
      );
}

/// Chips to pick the child. Hidden when the parent has one child.
class ChildSwitcher extends StatelessWidget {
  const ChildSwitcher({super.key});

  @override
  Widget build(BuildContext context) {
    final children = ParentChildren.all;
    if (children.length < 2) return const SizedBox.shrink();
    final selected = ParentChildren.selected;
    return Container(
      color: SchooKeepColors.surface,
      height: 56,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        children: [
          for (final c in children)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ChoiceChip(
                selected: c.id == selected?.id,
                onSelected: (_) => ParentChildren.select(c.id),
                avatar: CircleAvatar(
                  backgroundColor: c.id == selected?.id ? Colors.white : SchooKeepColors.brandGreenLight,
                  child: Text(
                    childName(context, c).characters.first,
                    style: const TextStyle(fontSize: 12, color: SchooKeepColors.primary),
                  ),
                ),
                label: Text(firstName(context, c)),
                selectedColor: SchooKeepColors.primary,
                labelStyle: TextStyle(
                  color: c.id == selected?.id ? Colors.white : SchooKeepColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
                showCheckmark: false,
              ),
            ),
        ],
      ),
    );
  }
}

/// Standard parent screen: app bar + a body that manages its own scrolling.
class ParentPage extends StatelessWidget {
  const ParentPage({
    super.key,
    required this.title,
    required this.body,
    this.onBack,
    this.actions = const [],
    this.inShell = false,
    this.bottomBar,
    this.showAiButton = false,
  });

  final String title;
  final Widget body;
  final VoidCallback? onBack;
  final List<Widget> actions;
  final bool inShell;
  final Widget? bottomBar;
  final bool showAiButton;

  @override
  Widget build(BuildContext context) {
    return SchooKeepScaffold(
        title: title,
        onBack: onBack,
        actions: actions,
        scrollable: false,
        reserveBottomNav: inShell,
        showAiButton: showAiButton,
        roleContext: 'parent',
        bottomBar: bottomBar,
        body: body,
      );
  }
}

/// Rebuilds the calling widget when the app language changes.
///
/// `context.tr` only subscribes to the language in debug builds (it checks
/// `BuildOwner.debugBuilding`), so without this a screen keeps its old
/// language in release builds until it is opened again.
void watchLanguage(BuildContext context) => context.watch<LocaleCubit>();

/// Builds [child] again from scratch when the app language changes (used
/// around every parent route; see [watchLanguage]).
class LanguageScope extends StatelessWidget {
  const LanguageScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final lang = context.select<LocaleCubit, String>((c) => c.state.languageCode);
    return KeyedSubtree(key: ValueKey(lang), child: child);
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Row(
          children: [
            Expanded(
              child: Text(text,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: SchooKeepColors.textPrimary)),
            ),
            ?trailing,
          ],
        ),
      );
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.label, this.color, {super.key, this.icon});

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) =>
      SchooKeepBadge(label: label, background: color.withValues(alpha: 0.12), foreground: color, icon: icon, fontSize: 11);
}

class InfoLine extends StatelessWidget {
  const InfoLine(this.icon, this.text, {super.key, this.color = SchooKeepColors.textSecondary});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 6),
            Expanded(child: Text(text, style: TextStyle(fontSize: 13, color: color))),
          ],
        ),
      );
}

/// A banner with an icon, used for alerts and explanations.
class NoticeBox extends StatelessWidget {
  const NoticeBox({super.key, required this.icon, required this.text, this.color = SchooKeepColors.primary, this.action});

  final IconData icon;
  final String text;
  final Color color;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(text, style: const TextStyle(fontSize: 13, color: SchooKeepColors.textPrimary, height: 1.4)),
                  if (action != null) ...[const SizedBox(height: 8), action!],
                ],
              ),
            ),
          ],
        ),
      );
}

// ---- Dates ----

DateTime? parseDate(String? iso) => iso == null || iso.isEmpty ? null : DateTime.tryParse(iso)?.toLocal();

String fmtDate(DateTime? d) {
  if (d == null) return '—';
  final l = d.toLocal();
  return '${l.day.toString().padLeft(2, '0')}/${l.month.toString().padLeft(2, '0')}/${l.year}';
}

String fmtTime(DateTime? d) {
  if (d == null) return '—';
  final l = d.toLocal();
  return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
}

String fmtDateTime(DateTime? d) => d == null ? '—' : '${fmtDate(d)} ${fmtTime(d)}';

/// `yyyy-MM-dd` → `dd/MM/yyyy`.
String fmtIsoDate(String? ymd) => ymd == null || ymd.isEmpty ? '—' : fmtDate(DateTime.tryParse(ymd));

bool isToday(DateTime? d) {
  if (d == null) return false;
  final n = DateTime.now();
  final l = d.toLocal();
  return l.year == n.year && l.month == n.month && l.day == n.day;
}

// ---- Feedback and dialogs ----

void showSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(message),
    backgroundColor: error ? SchooKeepColors.error : SchooKeepColors.primary,
  ));
}

/// Runs [action]; shows [success] or the server's error. Returns true on success.
Future<bool> runAction(BuildContext context, Future<void> Function() action, {String? success}) async {
  try {
    await action();
    if (context.mounted && success != null) showSnack(context, success);
    return true;
  } catch (e) {
    if (context.mounted) showSnack(context, apiErrorMessage(e), error: true);
    return false;
  }
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool danger = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(ctx.tr(en: 'Cancel', ar: 'إلغاء')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: danger ? SchooKeepColors.error : SchooKeepColors.primary),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Asks for a required reason. Returns null when cancelled.
Future<String?> askReason(
  BuildContext context, {
  required String title,
  required String hint,
  required String confirmLabel,
  String? message,
  bool danger = false,
}) {
  return showDialog<String>(
    context: context,
    builder: (ctx) => _ReasonDialog(title: title, hint: hint, confirmLabel: confirmLabel, message: message, danger: danger),
  );
}

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({required this.title, required this.hint, required this.confirmLabel, this.message, this.danger = false});

  final String title;
  final String hint;
  final String confirmLabel;
  final String? message;
  final bool danger;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _ctrl.text.trim();
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.message != null) ...[Text(widget.message!), const SizedBox(height: 12)],
          TextField(
            controller: _ctrl,
            autofocus: true,
            maxLines: 3,
            maxLength: 255,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(hintText: widget.hint, border: const OutlineInputBorder()),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.tr(en: 'Cancel', ar: 'إلغاء')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: widget.danger ? SchooKeepColors.error : SchooKeepColors.primary),
          onPressed: text.isEmpty ? null : () => Navigator.pop(context, text),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// Standard outlined text field decoration.
InputDecoration fieldDecoration(String label, {String? hint, Widget? prefix, String? helper}) => InputDecoration(
      labelText: label,
      hintText: hint,
      helperText: helper,
      prefixIcon: prefix,
      filled: true,
      fillColor: SchooKeepColors.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: SchooKeepColors.border),
      ),
    );
