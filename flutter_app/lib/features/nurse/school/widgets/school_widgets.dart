import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/network/data_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../cubit/load_cubit.dart';

/// Shared pieces of the nurse's School area (`/nurse/school/...`).

/// Goes back, or to the School hub when there is nothing to go back to.
void schoolBack(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go('/nurse/school');
  }
}

/// Standard page of the School area: app bar with back, body, bottom bar.
class SchoolPage extends StatelessWidget {
  const SchoolPage({
    super.key,
    required this.title,
    required this.body,
    this.actions = const [],
    this.scrollable = true,
    this.bottomBar,
    this.onBack,
    this.showBack = true,
  });

  final String title;
  final Widget body;
  final List<Widget> actions;
  final bool scrollable;
  final Widget? bottomBar;
  final VoidCallback? onBack;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return SchooKeepScaffold(
      reserveBottomNav: true,
      roleContext: 'nurse',
      showAiButton: false,
      scrollable: scrollable,
      appBar: SchooKeepAppBar(
        title: title,
        onBack: showBack ? (onBack ?? () => schoolBack(context)) : null,
        actions: actions,
      ),
      bottomBar: bottomBar,
      body: body,
    );
  }
}

/// App bar icon button.
class BarAction extends StatelessWidget {
  const BarAction({super.key, required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        icon: Icon(icon, size: 20, color: SchooKeepColors.primary),
        tooltip: tooltip,
        onPressed: onPressed,
      );
}

/// Shows loading, error with retry, empty, or the data of a [LoadCubit].
class LoadView<T> extends StatelessWidget {
  const LoadView({
    super.key,
    required this.builder,
    this.isEmpty,
    this.emptyIcon = LucideIcons.inbox,
    this.emptyTitle,
    this.emptyText,
    this.emptyAction,
  });

  final Widget Function(BuildContext context, T data) builder;
  final bool Function(T data)? isEmpty;
  final IconData emptyIcon;
  final String? emptyTitle;
  final String? emptyText;
  final Widget? emptyAction;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<LoadCubit<T>>();
    return BlocBuilder<LoadCubit<T>, DataState<T>>(
      builder: (context, state) => switch (state) {
        DataLoading<T>() => const LoadingBox(),
        DataError<T>(:final message) => ErrorBox(message: message, onRetry: () => cubit.load()),
        DataLoaded<T>(:final data) => (isEmpty?.call(data) ?? false)
            ? EmptyBox(
                icon: emptyIcon,
                title: emptyTitle ?? context.tr(en: 'Nothing here yet', ar: 'لا يوجد شيء بعد'),
                text: emptyText,
                action: emptyAction,
              )
            : builder(context, data),
      },
    );
  }
}

class LoadingBox extends StatelessWidget {
  const LoadingBox({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 64),
        child: Center(child: CircularProgressIndicator(color: SchooKeepColors.primary)),
      );
}

class ErrorBox extends StatelessWidget {
  const ErrorBox({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
        child: Column(
          children: [
            const Icon(LucideIcons.alertCircle, size: 40, color: SchooKeepColors.error),
            const SizedBox(height: 12),
            Text(context.tr(en: 'Could not load', ar: 'تعذّر التحميل'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: SchooKeepColors.textPrimary)),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: SchooKeepColors.textSecondary)),
            const SizedBox(height: 16),
            SchooKeepButton(
              label: context.tr(en: 'Try again', ar: 'إعادة المحاولة'),
              icon: LucideIcons.refreshCw,
              fullWidth: false,
              height: 44,
              variant: SchooKeepButtonVariant.outline,
              onPressed: onRetry,
            ),
          ],
        ),
      );
}

class EmptyBox extends StatelessWidget {
  const EmptyBox({super.key, required this.icon, required this.title, this.text, this.action});

  final IconData icon;
  final String title;
  final String? text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
        child: Column(
          children: [
            Icon(icon, size: 40, color: SchooKeepColors.textSecondary),
            const SizedBox(height: 12),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: SchooKeepColors.textPrimary)),
            if (text != null) ...[
              const SizedBox(height: 6),
              Text(text!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: SchooKeepColors.textSecondary)),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      );
}

/// Small grey heading above a group of cards.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: Row(
          children: [
            Expanded(
              child: Text(text.toUpperCase(),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: SchooKeepColors.textSecondary)),
            ),
            ?trailing,
          ],
        ),
      );
}

/// Coloured pill with a label.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.color, this.icon});

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) =>
      SchooKeepBadge(label: label, background: color.withAlpha(28), foreground: color, icon: icon, fontSize: 11);
}

/// Text field with a label above it.
class LabeledField extends StatelessWidget {
  const LabeledField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.keyboardType,
    this.validator,
    this.maxLines = 1,
    this.textDirection,
    this.inputFormatters,
    this.enabled = true,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final int maxLines;
  final TextDirection? textDirection;
  final List<TextInputFormatter>? inputFormatters;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: SchooKeepColors.textPrimary)),
            const SizedBox(height: 6),
            TextFormField(
              controller: controller,
              keyboardType: keyboardType,
              validator: validator,
              maxLines: maxLines,
              minLines: 1,
              enabled: enabled,
              textDirection: textDirection,
              inputFormatters: inputFormatters,
              decoration: fieldDecoration(hint),
            ),
          ],
        ),
      );
}

InputDecoration fieldDecoration(String? hint, {Widget? prefixIcon}) => InputDecoration(
      hintText: hint,
      isDense: true,
      filled: true,
      fillColor: SchooKeepColors.surface,
      prefixIcon: prefixIcon,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: SchooKeepColors.border)),
      enabledBorder:
          OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: SchooKeepColors.border)),
      focusedBorder:
          OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: SchooKeepColors.primary)),
    );

/// Dropdown with a label above it.
class LabeledDropdown<T> extends StatelessWidget {
  const LabeledDropdown({super.key, required this.label, required this.value, required this.items, required this.onChanged, this.hint});

  final String label;
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final String? hint;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: SchooKeepColors.textPrimary)),
            const SizedBox(height: 6),
            DropdownButtonFormField<T>(
              initialValue: value,
              items: items,
              onChanged: onChanged,
              isExpanded: true,
              decoration: fieldDecoration(hint),
            ),
          ],
        ),
      );
}

/// Choice chips in a wrap.
class ChoiceRow<T> extends StatelessWidget {
  const ChoiceRow({super.key, required this.options, required this.selected, required this.onSelected});

  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (value, label) in options)
            ChoiceChip(
              label: Text(label),
              selected: value == selected,
              onSelected: (_) => onSelected(value),
              selectedColor: SchooKeepColors.brandGreenLight,
              labelStyle: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: value == selected ? SchooKeepColors.primary : SchooKeepColors.textSecondary,
              ),
              side: BorderSide(color: value == selected ? SchooKeepColors.primary : SchooKeepColors.border),
              backgroundColor: SchooKeepColors.surface,
              showCheckmark: false,
            ),
        ],
      );
}

/// Search box.
class SearchField extends StatelessWidget {
  const SearchField({super.key, required this.hint, required this.onChanged, this.controller});

  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        onChanged: onChanged,
        decoration: fieldDecoration(hint, prefixIcon: const Icon(LucideIcons.search, size: 18)),
      );
}

void showSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
    content: Text(message),
    backgroundColor: error ? SchooKeepColors.error : SchooKeepColors.primary,
    behavior: SnackBarBehavior.floating,
  ));
}

/// Asks to confirm; returns true when confirmed.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool danger = false,
}) async {
  final cancel = context.trRead(en: 'Cancel', ar: 'إلغاء');
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(cancel)),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel, style: TextStyle(color: danger ? SchooKeepColors.error : SchooKeepColors.primary)),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Shows a value that is displayed only once (temporary password, invitation
/// code), large, with a copy button.
Future<void> showOnceDialog(
  BuildContext context, {
  required String title,
  required String value,
  required String explanation,
}) {
  final copied = context.trRead(en: 'Copied', ar: 'تم النسخ');
  final copyLabel = context.trRead(en: 'Copy', ar: 'نسخ');
  final done = context.trRead(en: 'Done', ar: 'تم');
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BigCode(value: value),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: value));
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(copied)));
            },
            icon: const Icon(LucideIcons.copy, size: 16),
            label: Text(copyLabel),
          ),
          const SizedBox(height: 8),
          Text(explanation, style: const TextStyle(fontSize: 13, color: SchooKeepColors.textSecondary)),
        ],
      ),
      actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(done))],
    ),
  );
}

/// A code shown large in a monospace box.
class BigCode extends StatelessWidget {
  const BigCode({super.key, required this.value});

  final String value;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        decoration: BoxDecoration(
          color: SchooKeepColors.brandGreenLight,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: SchooKeepColors.primary.withAlpha(80)),
        ),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SelectableText(
            value,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: 3,
              fontFamily: 'monospace',
              color: SchooKeepColors.primary,
            ),
          ),
        ),
      );
}

/// A row card: leading icon, title, subtitle, trailing widget.
class ListCard extends StatelessWidget {
  const ListCard({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconColor = SchooKeepColors.primary,
    this.trailing,
    this.onTap,
    this.extra,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color iconColor;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Widget? extra;

  @override
  Widget build(BuildContext context) => SchooKeepCard(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (icon != null) ...[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: iconColor.withAlpha(24), borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: SchooKeepColors.textPrimary)),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(subtitle!, style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary)),
                  ],
                  if (extra != null) ...[const SizedBox(height: 8), extra!],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ],
        ),
      );
}

/// Primary button pinned at the bottom of a form.
class BottomAction extends StatelessWidget {
  const BottomAction({super.key, required this.label, required this.onPressed, this.busy = false, this.icon});

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        color: SchooKeepColors.surface,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
        child: busy
            ? const SizedBox(height: 52, child: Center(child: CircularProgressIndicator(color: SchooKeepColors.primary)))
            : SchooKeepButton(label: label, icon: icon, onPressed: onPressed),
      );
}

// ── Labels ───────────────────────────────────────────────────────────────────

String fmtDate(BuildContext context, DateTime? d, {bool withTime = false}) {
  if (d == null) return '—';
  final local = d.toLocal();
  return DateFormat(withTime ? 'dd/MM/yyyy HH:mm' : 'dd/MM/yyyy').format(local);
}

String roleLabel(BuildContext context, String role) => switch (role) {
      'nurse' => context.tr(en: 'Nurse', ar: 'ممرض/ة'),
      'bus_driver' => context.tr(en: 'Bus driver', ar: 'سائق حافلة'),
      'parent' => context.tr(en: 'Parent', ar: 'ولي أمر'),
      _ => role,
    };

String relationshipLabel(BuildContext context, String? r) => switch (r) {
      'father' => context.tr(en: 'Father', ar: 'الأب'),
      'mother' => context.tr(en: 'Mother', ar: 'الأم'),
      'guardian' => context.tr(en: 'Guardian', ar: 'وصي'),
      'other' => context.tr(en: 'Other', ar: 'آخر'),
      null || '' => '',
      _ => r,
    };

String gradeLabel(BuildContext context, String? grade) {
  if (grade == null || grade.isEmpty) return context.tr(en: 'No grade', ar: 'بلا صف');
  return context.tr(en: 'Grade $grade', ar: 'الصف $grade');
}

String messageCategoryLabel(BuildContext context, String? c) => switch (c) {
      'health' => context.tr(en: 'Health', ar: 'صحي'),
      'attendance' => context.tr(en: 'Attendance', ar: 'حضور'),
      'transport' => context.tr(en: 'Transport', ar: 'نقل'),
      'urgent' => context.tr(en: 'Urgent', ar: 'عاجل'),
      _ => context.tr(en: 'General', ar: 'عام'),
    };

Color messageCategoryColor(String? c) => switch (c) {
      'health' => SchooKeepColors.primary,
      'attendance' => SchooKeepColors.secondary,
      'transport' => const Color(0xFF7C3AED),
      'urgent' => SchooKeepColors.error,
      _ => SchooKeepColors.textSecondary,
    };
