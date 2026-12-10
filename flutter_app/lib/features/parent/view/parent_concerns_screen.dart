import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/jo_tokens.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/api_error.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/auth_user.dart';
import '../../../data/models/bias_incident.dart';
import '../../../data/repositories/bias_incident_repository.dart';
import '../widgets/labels.dart';
import '../widgets/load_cubit.dart';
import '../widgets/parent_data.dart';
import '../widgets/parent_ui.dart';

/// `/parent/app/concerns`: the parent's own concern reports (bullying,
/// harassment, discrimination…) and their status. The nurse follows them up.
class ParentConcernsScreen extends StatelessWidget {
  const ParentConcernsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ParentPage(
      title: context.tr(en: 'Concern reports', ar: 'البلاغات'),
      onBack: () => context.safeBack('/parent/app/home'),
      body: LoadView<List<BiasIncident>>(
        load: () => sl<BiasIncidentRepository>().list(),
        builder: (context, items, reload) => RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
            children: [
              NoticeBox(
                icon: LucideIcons.shieldAlert,
                text: context.tr(
                  en: 'Tell the school about bullying or anything that worries you, at school, on the bus or at the stop. The school nurse follows it up. If a child is in danger now, call ${JoTokens.emergencyNumber}.',
                  ar: 'أبلغ المدرسة عن التنمر أو أي أمر يقلقك في المدرسة أو في الحافلة أو عند الموقف. تتابعه ممرضة المدرسة. إذا كان طفل في خطر الآن فاتصل بالرقم ${JoTokens.emergencyNumber}.',
                ),
              ),
              SchooKeepButton(
                label: context.tr(en: 'Report a concern', ar: 'تقديم بلاغ'),
                icon: LucideIcons.plus,
                onPressed: () async {
                  await context.push('/parent/app/concerns/new');
                  await reload();
                },
              ),
              const SizedBox(height: 12),
              if (items.isEmpty)
                EmptyState(
                  icon: LucideIcons.inbox,
                  title: context.tr(en: 'No reports yet', ar: 'لا توجد بلاغات بعد'),
                )
              else
                for (final i in items)
                  Builder(builder: (context) {
                    final s = concernStatus(context, i.status);
                    return SchooKeepCard(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(optionLabel(context, concernCategories, i.category),
                                    style: const TextStyle(fontWeight: FontWeight.w700)),
                              ),
                              StatusChip(s.text, s.color),
                            ],
                          ),
                          InfoLine(LucideIcons.user, i.studentName),
                          InfoLine(
                            LucideIcons.mapPin,
                            [optionLabel(context, concernLocations, i.location), ?i.busRouteNumber].join(' · '),
                          ),
                          InfoLine(LucideIcons.clock, fmtDateTime(i.createdAt)),
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(i.description, maxLines: 4, overflow: TextOverflow.ellipsis),
                          ),
                          if (i.resolutionPlan?.isNotEmpty ?? false)
                            InfoLine(LucideIcons.clipboardCheck,
                                context.tr(en: 'School plan: ${i.resolutionPlan}', ar: 'خطة المدرسة: ${i.resolutionPlan}'),
                                color: SchooKeepColors.primary),
                        ],
                      ),
                    );
                  }),
            ],
          ),
        ),
      ),
    );
  }
}

/// `/parent/app/concerns/new`.
class ParentConcernFormScreen extends StatelessWidget {
  const ParentConcernFormScreen({super.key});

  @override
  Widget build(BuildContext context) => ParentPage(
        title: context.tr(en: 'Report a concern', ar: 'تقديم بلاغ'),
        onBack: () => context.safeBack('/parent/app/concerns'),
        body: ChildScope(builder: (context, child) => _ConcernForm(child: child)),
      );
}

class _ConcernForm extends StatefulWidget {
  const _ConcernForm({required this.child});

  final ChildSummary child;

  @override
  State<_ConcernForm> createState() => _ConcernFormState();
}

class _ConcernFormState extends State<_ConcernForm> {
  final _formKey = GlobalKey<FormState>();
  final _description = TextEditingController();
  final _witnesses = TextEditingController();
  final _action = TextEditingController();
  String _location = 'classroom';
  String _category = 'bullying';
  String _severity = 'medium';
  String? _busNumber;
  List<String> _busNumbers = const [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    routesForChild(widget.child.id).then((routes) {
      if (!mounted) return;
      final numbers = routes.map((r) => r.busNumber).nonNulls.toSet().toList();
      setState(() {
        _busNumbers = numbers;
        if (numbers.length == 1) _busNumber = numbers.first;
      });
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _description.dispose();
    _witnesses.dispose();
    _action.dispose();
    super.dispose();
  }

  bool get _onBus => _location == 'bus' || _location == 'bus_stop';

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await sl<BiasIncidentRepository>().create(
        studentId: widget.child.id,
        location: _location,
        busRouteNumber: _onBus ? _busNumber : null,
        category: _category,
        severity: _severity,
        description: _description.text.trim(),
        witnesses: _witnesses.text.trim().isEmpty ? null : _witnesses.text.trim(),
        immediateActionTaken: _action.text.trim().isEmpty ? null : _action.text.trim(),
      );
      if (!mounted) return;
      showSnack(context, context.trRead(en: 'Sent to the school nurse.', ar: 'أُرسل إلى ممرضة المدرسة.'));
      context.safeBack('/parent/app/concerns');
    } catch (e) {
      if (mounted) showSnack(context, apiErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  DropdownButtonFormField<String> _dropdown(
    String label,
    String value,
    List<({String value, String en, String ar})> options,
    ValueChanged<String> onChanged,
  ) =>
      DropdownButtonFormField<String>(
        initialValue: value,
        isExpanded: true,
        decoration: fieldDecoration(label),
        items: [for (final o in options) DropdownMenuItem(value: o.value, child: Text(context.tr(en: o.en, ar: o.ar)))],
        onChanged: (v) => onChanged(v ?? value),
      );

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          NoticeBox(
            icon: LucideIcons.user,
            text: context.tr(
              en: 'About ${childName(context, widget.child)}. Only the school nurse sees this report.',
              ar: 'بخصوص ${childName(context, widget.child)}. لا يرى هذا البلاغ سوى ممرضة المدرسة.',
            ),
          ),
          _dropdown(context.tr(en: 'What happened', ar: 'ماذا حدث'), _category, concernCategories,
              (v) => setState(() => _category = v)),
          const SizedBox(height: 12),
          _dropdown(context.tr(en: 'Where', ar: 'أين'), _location, concernLocations, (v) => setState(() => _location = v)),
          if (_onBus) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _busNumber,
              isExpanded: true,
              decoration: fieldDecoration(context.tr(en: 'Bus', ar: 'الحافلة')),
              items: [
                for (final n in _busNumbers) DropdownMenuItem(value: n, child: Text(n)),
              ],
              hint: Text(_busNumbers.isEmpty
                  ? context.tr(en: 'Not on a school bus route', ar: 'غير مسجّل في خط حافلة')
                  : context.tr(en: 'Choose the bus', ar: 'اختر الحافلة')),
              onChanged: (v) => setState(() => _busNumber = v),
            ),
          ],
          const SizedBox(height: 12),
          _dropdown(context.tr(en: 'How serious', ar: 'مدى الخطورة'), _severity, concernSeverities,
              (v) => setState(() => _severity = v)),
          const SizedBox(height: 12),
          TextFormField(
            controller: _description,
            minLines: 4,
            maxLines: 10,
            maxLength: 5000,
            validator: (v) => (v == null || v.trim().length < 10)
                ? context.trRead(en: 'Please describe what happened', ar: 'يرجى وصف ما حدث')
                : null,
            decoration: fieldDecoration(
              context.tr(en: 'Describe what happened', ar: 'صف ما حدث'),
              hint: context.tr(en: 'When, who was involved, what your child told you', ar: 'متى، ومن المعنيون، وماذا أخبرك طفلك'),
            ),
          ),
          TextFormField(
            controller: _witnesses,
            decoration: fieldDecoration(context.tr(en: 'Who saw it (optional)', ar: 'من شاهد ذلك (اختياري)')),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _action,
            decoration: fieldDecoration(context.tr(en: 'What you already did (optional)', ar: 'ما قمت به حتى الآن (اختياري)')),
          ),
          const SizedBox(height: 16),
          SchooKeepButton(
            label: _busy ? context.tr(en: 'Sending…', ar: 'جارٍ الإرسال…') : context.tr(en: 'Send to the nurse', ar: 'إرسال إلى الممرضة'),
            icon: LucideIcons.send,
            enabled: !_busy,
            onPressed: _busy ? null : _submit,
          ),
        ],
      ),
    );
  }
}
