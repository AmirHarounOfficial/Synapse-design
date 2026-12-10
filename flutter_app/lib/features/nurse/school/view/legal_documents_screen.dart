import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/constants/jo_tokens.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../widgets/school_widgets.dart';

/// `/nurse/school/legal`: privacy and data protection under Jordanian law.
///
/// The law and authority names come from [JoTokens] and are marked "to be
/// checked" until someone who knows the Jordanian rules confirms them.
class SchoolLegalDocumentsScreen extends StatelessWidget {
  const SchoolLegalDocumentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final law = context.tr(en: JoTokens.dataProtectionLaw, ar: JoTokens.dataProtectionLawAr);
    final health = context.tr(en: JoTokens.healthAuthority, ar: JoTokens.healthAuthorityAr);
    final education = context.tr(en: JoTokens.educationAuthority, ar: JoTokens.educationAuthorityAr);

    final sections = <(IconData, String, String)>[
      (
        LucideIcons.shieldCheck,
        context.tr(en: 'Data protection', ar: 'حماية البيانات'),
        context.tr(
          en: 'SchooKeep processes the personal and health data of students, parents and staff under the $law. Health data is sensitive data: it is used only to care for the student at school.',
          ar: 'يعالج SchooKeep البيانات الشخصية والصحية للطلاب وأولياء الأمور والموظفين وفق $law. البيانات الصحية بيانات حساسة، ولا تُستخدم إلا لرعاية الطالب في المدرسة.',
        ),
      ),
      (
        LucideIcons.users,
        context.tr(en: 'Who sees what', ar: 'من يرى ماذا'),
        context.tr(
          en: 'Nurses see the health records of the school. A parent sees only their own children. A bus driver sees only the riders of their routes, without health details. Every change is recorded in the audit log.',
          ar: 'يرى الممرضون السجلات الصحية للمدرسة. لا يرى ولي الأمر إلا أبناءه. ولا يرى سائق الحافلة إلا ركّاب خطوطه دون التفاصيل الصحية. تُسجَّل كل التغييرات في سجل التدقيق.',
        ),
      ),
      (
        LucideIcons.fileSignature,
        context.tr(en: 'Consent', ar: 'الموافقة'),
        context.tr(
          en: 'Parents give consent when they join with the school\'s invitation code, and they authorise each medication themselves. They can ask the school nurse for a copy of their child\'s data or for a correction.',
          ar: 'يمنح أولياء الأمور موافقتهم عند الانضمام برمز دعوة المدرسة، ويوافقون بأنفسهم على كل دواء. ويمكنهم طلب نسخة من بيانات أبنائهم أو تصحيحها من ممرض المدرسة.',
        ),
      ),
      (
        LucideIcons.stethoscope,
        context.tr(en: 'Health and education rules', ar: 'الأنظمة الصحية والتعليمية'),
        context.tr(
          en: 'School health follows the instructions of the $health and the $education.',
          ar: 'تتبع الصحة المدرسية تعليمات $health و$education.',
        ),
      ),
      (
        LucideIcons.archive,
        context.tr(en: 'Keeping and deleting records', ar: 'حفظ السجلات وحذفها'),
        context.tr(
          en: 'Records are kept while the student is enrolled and for the period the authorities require (to be checked). Parents can ask the school nurse to delete records that are no longer needed.',
          ar: 'تُحفظ السجلات طوال فترة تسجيل الطالب وللمدة التي تشترطها الجهات المختصة (للتحقق). ويمكن لأولياء الأمور أن يطلبوا من ممرض المدرسة حذف السجلات التي لم تعد لازمة.',
        ),
      ),
    ];

    return SchoolPage(
      title: context.tr(en: 'Legal documents', ar: 'الوثائق القانونية'),
      body: Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SchooKeepCard(
              margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              color: SchooKeepColors.amberBg,
              borderColor: SchooKeepColors.warning.withAlpha(80),
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(LucideIcons.alertTriangle, size: 16, color: SchooKeepColors.amberText),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.tr(
                        en: 'To be checked: the names of the law and authorities below are our best understanding and must be confirmed by a legal adviser in Jordan before use.',
                        ar: 'للتحقق: أسماء القانون والجهات أدناه حسب فهمنا الحالي، ويجب أن يؤكدها مستشار قانوني في الأردن قبل الاعتماد عليها.',
                      ),
                      style: const TextStyle(fontSize: 12, color: SchooKeepColors.amberText),
                    ),
                  ),
                ],
              ),
            ),
            ListCard(
              icon: LucideIcons.scale,
              title: law,
              subtitle: context.tr(en: 'Hashemite Kingdom of Jordan · to be checked', ar: 'المملكة الأردنية الهاشمية · للتحقق'),
            ).padTop(16),
            for (final (icon, heading, text) in sections)
              SchooKeepCard(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Icon(icon, size: 18, color: SchooKeepColors.primary),
                      const SizedBox(width: 8),
                      Expanded(child: Text(heading, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
                    ]),
                    const SizedBox(height: 8),
                    Text(text, style: const TextStyle(fontSize: 13, height: 1.5, color: SchooKeepColors.textPrimary)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

extension on Widget {
  Widget padTop(double top) => Padding(padding: EdgeInsets.only(top: top), child: this);
}
