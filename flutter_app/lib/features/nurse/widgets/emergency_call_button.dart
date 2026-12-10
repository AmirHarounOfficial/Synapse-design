import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/jo_tokens.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/launch.dart';

/// Full-width red (or outline) button with Jordan's single emergency number
/// ([JoTokens.emergencyNumber], 911). Opens the phone's dialler; where the
/// device cannot call (web, desktop) it shows the number large and copies it.
class EmergencyCallButton extends StatelessWidget {
  const EmergencyCallButton({super.key, this.variant = EmergencyCallVariant.danger});

  final EmergencyCallVariant variant;

  Future<void> _show(BuildContext context) async {
    if (await Launch.call(JoTokens.emergencyNumber)) return;
    await Clipboard.setData(const ClipboardData(text: JoTokens.emergencyNumber));
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr(en: 'Call emergency services', ar: 'الاتصال بالطوارئ')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(JoTokens.emergencyNumber,
                style: TextStyle(fontSize: 48, fontWeight: FontWeight.w800, color: SchooKeepColors.error)),
            const SizedBox(height: 8),
            Text(
              ctx.tr(
                en: 'Dial ${JoTokens.emergencyNumber} from your phone (ambulance, civil defence and police). The number is copied.',
                ar: 'اتصل بالرقم ${JoTokens.emergencyNumber} من هاتفك (الإسعاف والدفاع المدني والشرطة). تم نسخ الرقم.',
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(ctx.tr(en: 'Close', ar: 'إغلاق'))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final label = context.tr(
      en: 'Emergency · Call ${JoTokens.emergencyNumber}',
      ar: 'طوارئ · اتصل بالرقم ${JoTokens.emergencyNumber}',
    );
    final isDanger = variant == EmergencyCallVariant.danger;
    final bg = isDanger ? SchooKeepColors.error : SchooKeepColors.surface;
    final fg = isDanger ? Colors.white : SchooKeepColors.error;

    return SizedBox(
      width: double.infinity,
      height: 52,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: isDanger ? BorderSide.none : const BorderSide(color: SchooKeepColors.error, width: 2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _show(context),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(LucideIcons.phoneCall, size: 20, color: fg),
              const SizedBox(width: 8),
              Flexible(child: Text(label, style: TextStyle(color: fg, fontSize: 14, fontWeight: FontWeight.bold))),
            ],
          ),
        ),
      ),
    );
  }
}

enum EmergencyCallVariant { danger, outline }
