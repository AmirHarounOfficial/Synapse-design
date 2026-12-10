import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/constants/jo_tokens.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/models/weather_advisory.dart';
import '../../../../data/repositories/system_repository.dart';
import '../../../system/widgets/advisory_labels.dart';
import '../cubit/load_cubit.dart';
import '../widgets/school_widgets.dart';

/// `/nurse/school/advisories`: weather and health advisories parents and
/// drivers see in their app.
class SchoolAdvisoriesScreen extends StatefulWidget {
  const SchoolAdvisoriesScreen({super.key});

  @override
  State<SchoolAdvisoriesScreen> createState() => _SchoolAdvisoriesScreenState();
}

class _SchoolAdvisoriesScreenState extends State<SchoolAdvisoriesScreen> {
  final _cubit = LoadCubit<List<WeatherAdvisory>>(() async => (await sl<SystemRepository>().advisories()).items);

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _new() async {
    final created = await context.push<bool>('/nurse/school/advisories/new');
    if (created == true) _cubit.load(quiet: true);
  }

  Future<void> _lift(WeatherAdvisory a) async {
    final ok = await confirmAction(
      context,
      title: context.trRead(en: 'Lift this advisory?', ar: 'رفع هذا التنبيه؟'),
      message: context.trRead(en: 'Parents and drivers will no longer see it.', ar: 'لن يراه أولياء الأمور والسائقون بعد الآن.'),
      confirmLabel: context.trRead(en: 'Lift', ar: 'رفع التنبيه'),
    );
    if (!ok || !mounted) return;
    try {
      await sl<SystemRepository>().setAdvisoryActive(a.id, false);
      if (!mounted) return;
      showSnack(context, context.trRead(en: 'Advisory lifted', ar: 'تم رفع التنبيه'));
      _cubit.load(quiet: true);
    } catch (e) {
      if (mounted) showSnack(context, SystemRepository.messageFor(e), error: true);
    }
  }

  Future<void> _delete(WeatherAdvisory a) async {
    final ok = await confirmAction(
      context,
      title: context.trRead(en: 'Delete this advisory?', ar: 'حذف هذا التنبيه؟'),
      message: context.trRead(en: 'It is removed from the history.', ar: 'سيُحذف من السجل.'),
      confirmLabel: context.trRead(en: 'Delete', ar: 'حذف'),
      danger: true,
    );
    if (!ok || !mounted) return;
    try {
      await sl<SystemRepository>().deleteAdvisory(a.id);
      if (!mounted) return;
      showSnack(context, context.trRead(en: 'Advisory deleted', ar: 'تم حذف التنبيه'));
      _cubit.load(quiet: true);
    } catch (e) {
      if (mounted) showSnack(context, SystemRepository.messageFor(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: SchoolPage(
        title: context.tr(en: 'Weather and health advisories', ar: 'تنبيهات الطقس والصحة'),
        actions: [BarAction(icon: LucideIcons.plus, tooltip: context.tr(en: 'New advisory', ar: 'تنبيه جديد'), onPressed: _new)],
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _SourceNote(),
            LoadView<List<WeatherAdvisory>>(
              isEmpty: (l) => l.isEmpty,
              emptyIcon: LucideIcons.cloudSun,
              emptyTitle: context.tr(en: 'No advisories', ar: 'لا توجد تنبيهات'),
              emptyAction: SchooKeepButton(
                label: context.tr(en: 'New advisory', ar: 'تنبيه جديد'),
                icon: LucideIcons.plus,
                fullWidth: false,
                height: 44,
                onPressed: _new,
              ),
              builder: (context, list) {
                final active = list.where((a) => a.active).toList();
                final past = list.where((a) => !a.active).toList();
                Widget card(WeatherAdvisory a) => ListCard(
                      icon: advisoryKindIcon(a.kind),
                      iconColor: a.active ? advisorySeverityColor(a.severity) : SchooKeepColors.textSecondary,
                      title: advisoryKindLabel(context, a.kind),
                      subtitle: context.isRTL ? (a.messageAr?.isNotEmpty == true ? a.messageAr! : a.message) : a.message,
                      extra: Wrap(spacing: 6, runSpacing: 6, children: [
                        StatusPill(label: advisorySeverityLabel(context, a.severity), color: advisorySeverityColor(a.severity)),
                        StatusPill(
                          label: context.tr(
                            en: 'From ${fmtDate(context, a.startsAt ?? a.createdAt)}',
                            ar: 'منذ ${fmtDate(context, a.startsAt ?? a.createdAt)}',
                          ),
                          color: SchooKeepColors.textSecondary,
                        ),
                      ]),
                      trailing: PopupMenuButton<String>(
                        icon: const Icon(LucideIcons.moreHorizontal, size: 18, color: SchooKeepColors.textSecondary),
                        onSelected: (v) => v == 'lift' ? _lift(a) : _delete(a),
                        itemBuilder: (ctx) => [
                          if (a.active) PopupMenuItem(value: 'lift', child: Text(context.tr(en: 'Lift', ar: 'رفع التنبيه'))),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text(context.tr(en: 'Delete', ar: 'حذف'), style: const TextStyle(color: SchooKeepColors.error)),
                          ),
                        ],
                      ),
                    );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionLabel(context.tr(en: 'Active now', ar: 'سارية الآن')),
                    if (active.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(context.tr(en: 'No active advisory.', ar: 'لا يوجد تنبيه ساري.'),
                            style: const TextStyle(color: SchooKeepColors.textSecondary)),
                      ),
                    ...active.map(card),
                    if (past.isNotEmpty) SectionLabel(context.tr(en: 'Earlier', ar: 'سابقة')),
                    ...past.map(card),
                    const SizedBox(height: 24),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SourceNote extends StatelessWidget {
  const _SourceNote();

  @override
  Widget build(BuildContext context) => SchooKeepCard(
        margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        color: SchooKeepColors.amberBg,
        borderColor: SchooKeepColors.warning.withAlpha(80),
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(LucideIcons.info, size: 16, color: SchooKeepColors.amberText),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                context.tr(
                  en: 'Check the ${JoTokens.weatherService} forecast and the ${JoTokens.healthAuthority} announcements before you publish. Parents and bus drivers see active advisories in their app.',
                  ar: 'راجع نشرة ${JoTokens.weatherServiceAr} وإعلانات ${JoTokens.healthAuthorityAr} قبل النشر. يرى أولياء الأمور وسائقو الحافلات التنبيهات السارية في تطبيقهم.',
                ),
                style: const TextStyle(fontSize: 12, color: SchooKeepColors.amberText),
              ),
            ),
          ],
        ),
      );
}

/// `/nurse/school/advisories/new`. Pops `true` when published.
class SchoolNewAdvisoryScreen extends StatefulWidget {
  const SchoolNewAdvisoryScreen({super.key});

  @override
  State<SchoolNewAdvisoryScreen> createState() => _SchoolNewAdvisoryScreenState();
}

class _SchoolNewAdvisoryScreenState extends State<SchoolNewAdvisoryScreen> {
  final _form = GlobalKey<FormState>();
  final _en = TextEditingController();
  final _ar = TextEditingController();
  String _kind = 'heat';
  String _severity = 'advisory';
  DateTime? _endsAt;
  bool _busy = false;

  @override
  void dispose() {
    _en.dispose();
    _ar.dispose();
    super.dispose();
  }

  Future<void> _pickEnd() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: now, firstDate: now, lastDate: now.add(const Duration(days: 60)));
    if (d != null) setState(() => _endsAt = DateTime(d.year, d.month, d.day, 23, 59));
  }

  Future<void> _publish() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    try {
      await sl<SystemRepository>().createAdvisory(
        kind: _kind,
        severity: _severity,
        message: _en.text.trim(),
        messageAr: _ar.text.trim(),
        startsAt: DateTime.now(),
        endsAt: _endsAt,
      );
      if (!mounted) return;
      showSnack(context, context.trRead(en: 'Advisory published', ar: 'تم نشر التنبيه'));
      context.pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, SystemRepository.messageFor(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    String? required(String? v) =>
        (v == null || v.trim().isEmpty) ? context.trRead(en: 'Write the advisory text', ar: 'اكتب نص التنبيه') : null;

    return SchoolPage(
      title: context.tr(en: 'New advisory', ar: 'تنبيه جديد'),
      bottomBar: BottomAction(label: context.tr(en: 'Publish', ar: 'نشر'), icon: LucideIcons.send, busy: _busy, onPressed: _publish),
      body: Form(
        key: _form,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _SourceNote(),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(context.tr(en: 'Kind', ar: 'النوع'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    ChoiceRow<String>(
                      options: [for (final k in advisoryKinds) (k, advisoryKindLabel(context, k))],
                      selected: _kind,
                      onSelected: (v) => setState(() => _kind = v),
                    ),
                    const SizedBox(height: 16),
                    Text(context.tr(en: 'Severity', ar: 'الدرجة'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    ChoiceRow<String>(
                      options: [for (final s in advisorySeverities) (s, advisorySeverityLabel(context, s))],
                      selected: _severity,
                      onSelected: (v) => setState(() => _severity = v),
                    ),
                    const SizedBox(height: 16),
                    LabeledField(
                      label: context.tr(en: 'Text in English', ar: 'النص بالإنجليزية'),
                      controller: _en,
                      maxLines: 4,
                      textDirection: TextDirection.ltr,
                      hint: 'Outdoor sport moves indoors today.',
                      validator: required,
                    ),
                    LabeledField(
                      label: context.tr(en: 'Text in Arabic', ar: 'النص بالعربية'),
                      controller: _ar,
                      maxLines: 4,
                      textDirection: TextDirection.rtl,
                      hint: 'تُنقل الرياضة إلى داخل المبنى اليوم.',
                      validator: required,
                    ),
                    OutlinedButton.icon(
                      onPressed: _pickEnd,
                      icon: const Icon(LucideIcons.calendarClock, size: 16),
                      label: Text(_endsAt == null
                          ? context.tr(en: 'Ends: when lifted by hand', ar: 'ينتهي: عند رفعه يدوياً')
                          : context.tr(en: 'Ends: ${fmtDate(context, _endsAt)}', ar: 'ينتهي: ${fmtDate(context, _endsAt)}')),
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44), alignment: AlignmentDirectional.centerStart),
                    ),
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
