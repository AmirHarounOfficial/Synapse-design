import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/data_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';

/// Small building blocks shared by the nurse screens: loading / error / empty
/// states, section titles, banners, chips, dialogs and date helpers.

/// Today as `yyyy-MM-dd` (the API's date filter format).
String nurseToday() => nurseIsoDate(DateTime.now());

String nurseIsoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _two(int v) => v.toString().padLeft(2, '0');

/// `dd/MM/yyyy` (Jordan date format).
String nurseDate(DateTime? d) => d == null ? '—' : '${_two(d.day)}/${_two(d.month)}/${d.year}';

/// `HH:mm`.
String nurseTime(DateTime? d) => d == null ? '—' : '${_two(d.hour)}:${_two(d.minute)}';

String nurseDateTime(DateTime? d) => d == null ? '—' : '${nurseDate(d)} ${nurseTime(d)}';

/// Parses an ISO string from the API into local time.
DateTime? nurseParse(String? iso) => (iso == null || iso.isEmpty) ? null : DateTime.tryParse(iso)?.toLocal();

bool nurseIsToday(DateTime? d) {
  if (d == null) return false;
  final now = DateTime.now();
  return d.year == now.year && d.month == now.month && d.day == now.day;
}

/// The name in the active language (falls back to the English name).
String nurseName(BuildContext context, String? en, String? ar) {
  final useAr = context.isRTL && ar != null && ar.isNotEmpty;
  return useAr ? ar : (en ?? '');
}

void nurseSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? SchooKeepColors.error : null,
    ));
}

/// Builds a screen body from a [DataState]: spinner, error with retry, or [builder].
class NurseAsync<T> extends StatelessWidget {
  const NurseAsync({super.key, required this.state, required this.onRetry, required this.builder});

  final DataState<T> state;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) => switch (state) {
        DataLoading<T>() => const NurseLoading(),
        DataError<T>(:final message) => NurseError(message: message, onRetry: onRetry),
        DataLoaded<T>(:final data) => builder(data),
      };
}

class NurseLoading extends StatelessWidget {
  const NurseLoading({super.key});

  @override
  Widget build(BuildContext context) =>
      const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator()));
}

class NurseError extends StatelessWidget {
  const NurseError({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.alertCircle, size: 40, color: SchooKeepColors.error),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: SchooKeepColors.textSecondary)),
            const SizedBox(height: 16),
            SchooKeepButton(
              label: context.tr(en: 'Retry', ar: 'إعادة المحاولة'),
              icon: LucideIcons.refreshCw,
              fullWidth: false,
              height: 44,
              onPressed: onRetry,
            ),
          ],
        ),
      );
}

class NurseEmpty extends StatelessWidget {
  const NurseEmpty({super.key, required this.message, this.icon = LucideIcons.inbox});

  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        child: Column(
          children: [
            Icon(icon, size: 32, color: SchooKeepColors.textSecondary),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: SchooKeepColors.textSecondary)),
          ],
        ),
      );
}

class NurseSectionTitle extends StatelessWidget {
  const NurseSectionTitle(this.title, {super.key, this.count, this.trailing, this.color});

  final String title;
  final int? count;
  final Widget? trailing;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 20, 0, 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                count == null ? title : '$title ($count)',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: color ?? SchooKeepColors.textPrimary),
              ),
            ),
            ?trailing,
          ],
        ),
      );
}

/// A coloured information box (info / warning / danger / success).
class NurseBanner extends StatelessWidget {
  const NurseBanner({super.key, required this.text, this.color = SchooKeepColors.primary, this.icon = LucideIcons.info});

  final String text;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: TextStyle(fontSize: 13, color: SchooKeepColors.textPrimary.withValues(alpha: 0.85)))),
          ],
        ),
      );
}

class NurseChip extends StatelessWidget {
  const NurseChip(this.label, {super.key, this.color = SchooKeepColors.textSecondary});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
        child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
      );
}

/// Label / value row for detail screens.
class NurseKeyValue extends StatelessWidget {
  const NurseKeyValue(this.label, this.value, {super.key});

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 130,
              child: Text(label, style: const TextStyle(fontSize: 13, color: SchooKeepColors.textSecondary)),
            ),
            Expanded(
              child: Text((value == null || value!.isEmpty) ? '—' : value!,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: SchooKeepColors.textPrimary)),
            ),
          ],
        ),
      );
}

/// A tappable list row inside a card.
class NurseTile extends StatelessWidget {
  const NurseTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.accent,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? accent;

  @override
  Widget build(BuildContext context) => SchooKeepCard(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        borderColor: accent?.withValues(alpha: 0.4) ?? SchooKeepColors.border,
        onTap: onTap,
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: SchooKeepColors.textPrimary)),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary)),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            if (trailing == null && onTap != null)
              const RtlIcon(LucideIcons.chevronRight, size: 18, color: SchooKeepColors.textSecondary),
          ],
        ),
      );
}

/// Round initials avatar.
class NurseAvatar extends StatelessWidget {
  const NurseAvatar(this.initials, {super.key, this.color = SchooKeepColors.primary, this.size = 40, this.photoUrl});

  final String initials;
  final Color color;
  final double size;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    final url = photoUrl;
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: color.withValues(alpha: 0.12),
      foregroundImage: (url != null && url.isNotEmpty) ? NetworkImage(url) : null,
      child: Text(initials, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: size * 0.35)),
    );
  }
}

/// Asks for a required text (a reason, a note). Returns null when cancelled.
Future<String?> nursePromptText(
  BuildContext context, {
  required String title,
  required String label,
  String? message,
  String? confirmLabel,
  bool required = true,
  Color confirmColor = SchooKeepColors.primary,
}) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message != null) ...[Text(message, style: const TextStyle(fontSize: 13)), const SizedBox(height: 12)],
            TextField(
              controller: controller,
              autofocus: true,
              maxLines: 3,
              minLines: 1,
              decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(ctx.tr(en: 'Cancel', ar: 'إلغاء')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: confirmColor),
            onPressed: (required && controller.text.trim().isEmpty)
                ? null
                : () => Navigator.of(ctx).pop(controller.text.trim()),
            child: Text(confirmLabel ?? ctx.tr(en: 'Confirm', ar: 'تأكيد')),
          ),
        ],
      ),
    ),
  );
}

/// Yes / no confirmation. Returns true when confirmed.
Future<bool> nurseConfirm(
  BuildContext context, {
  required String title,
  required String message,
  String? confirmLabel,
  Color confirmColor = SchooKeepColors.primary,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(ctx.tr(en: 'Cancel', ar: 'إلغاء'))),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: confirmColor),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel ?? ctx.tr(en: 'Confirm', ar: 'تأكيد')),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Standard text field decoration for nurse forms.
InputDecoration nurseInput(String label, {String? hint, Widget? suffix}) => InputDecoration(
      labelText: label,
      hintText: hint,
      suffixIcon: suffix,
      filled: true,
      fillColor: SchooKeepColors.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: SchooKeepColors.border),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    );
