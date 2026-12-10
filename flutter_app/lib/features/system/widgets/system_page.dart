import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/localization/l10n_ext.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';

/// Home of the signed-in role, used when a system screen has nothing to go
/// back to. The router sends `/` to the right place for the role.
void systemBack(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go('/');
  }
}

/// Full-screen page for the system states.
class SystemPage extends StatelessWidget {
  const SystemPage({super.key, required this.title, required this.body, this.showBack = true, this.bottomBar});

  final String title;
  final Widget body;
  final bool showBack;
  final Widget? bottomBar;

  @override
  Widget build(BuildContext context) => SchooKeepScaffold(
        showAiButton: false,
        appBar: SchooKeepAppBar(title: title, onBack: showBack ? () => systemBack(context) : null),
        bottomBar: bottomBar,
        body: body,
      );
}

class SystemLoading extends StatelessWidget {
  const SystemLoading({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 64),
        child: Center(child: CircularProgressIndicator(color: SchooKeepColors.primary)),
      );
}

class SystemMessage extends StatelessWidget {
  const SystemMessage({super.key, required this.icon, required this.title, this.text, this.color = SchooKeepColors.textSecondary, this.onRetry});

  final IconData icon;
  final String title;
  final String? text;
  final Color color;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 56, 24, 24),
        child: Column(
          children: [
            Icon(icon, size: 44, color: color),
            const SizedBox(height: 12),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: SchooKeepColors.textPrimary)),
            if (text != null) ...[
              const SizedBox(height: 6),
              Text(text!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: SchooKeepColors.textSecondary)),
            ],
            if (onRetry != null) ...[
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
          ],
        ),
      );
}
