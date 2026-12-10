import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/models/bias_incident.dart';
import '../../../../data/repositories/bias_incident_repository.dart';
import '../widgets/school_widgets.dart';
import 'concerns_screen.dart';

/// `/nurse/school/concerns/:id`: the report, its status, private notes and
/// the resolution plan. Pops `true` when changed.
class SchoolConcernDetailScreen extends StatefulWidget {
  const SchoolConcernDetailScreen({super.key, required this.incidentId});

  final int incidentId;

  @override
  State<SchoolConcernDetailScreen> createState() => _SchoolConcernDetailScreenState();
}

class _SchoolConcernDetailScreenState extends State<SchoolConcernDetailScreen> {
  final _notes = TextEditingController();
  final _plan = TextEditingController();
  BiasIncident? _incident;
  String _status = 'submitted';
  String _severity = 'medium';
  bool _loading = true;
  String? _error;
  bool _saving = false;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _notes.dispose();
    _plan.dispose();
    super.dispose();
  }

  void _fill(BiasIncident i) {
    _incident = i;
    _status = i.status;
    _severity = i.severity;
    _notes.text = i.counselorNotes ?? '';
    _plan.text = i.resolutionPlan ?? '';
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final i = await sl<BiasIncidentRepository>().show(widget.incidentId);
      if (!mounted) return;
      setState(() {
        _fill(i);
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = BiasIncidentRepository.messageFor(e);
        });
      }
    }
  }

  Future<void> _save() async {
    if (_status == 'resolved' && _plan.text.trim().isEmpty) {
      showSnack(
        context,
        context.trRead(en: 'Write what was done before closing the report', ar: 'اكتب ما تم اتخاذه قبل إغلاق البلاغ'),
        error: true,
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final updated = await sl<BiasIncidentRepository>().updateStatus(
        widget.incidentId,
        status: _status,
        severity: _severity,
        counselorNotes: _notes.text.trim(),
        resolutionPlan: _plan.text.trim(),
      );
      if (!mounted) return;
      _changed = true;
      setState(() {
        _fill(updated);
        _saving = false;
      });
      showSnack(context, context.trRead(en: 'Report updated', ar: 'تم تحديث البلاغ'));
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, BiasIncidentRepository.messageFor(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = context.tr(en: 'Concern report', ar: 'بلاغ مخاوف');
    if (_loading) return SchoolPage(title: title, onBack: () => context.pop(_changed), body: const LoadingBox());
    if (_error != null) {
      return SchoolPage(title: title, onBack: () => context.pop(_changed), body: ErrorBox(message: _error!, onRetry: _load));
    }
    final i = _incident!;

    Widget row(String label, String? value) => value == null || value.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: SchooKeepColors.textSecondary)),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(fontSize: 14, height: 1.4)),
              ],
            ),
          );

    return SchoolPage(
      title: title,
      onBack: () => context.pop(_changed),
      bottomBar: BottomAction(label: context.tr(en: 'Save', ar: 'حفظ'), icon: LucideIcons.check, busy: _saving, onPressed: _save),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SchooKeepCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(i.studentName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    StatusPill(label: concernCategoryLabel(context, i.category), color: SchooKeepColors.secondary),
                    StatusPill(label: concernLocationLabel(context, i.location), color: SchooKeepColors.textSecondary, icon: LucideIcons.mapPin),
                    if (i.busRouteNumber != null)
                      StatusPill(label: context.tr(en: 'Bus ${i.busRouteNumber}', ar: 'حافلة ${i.busRouteNumber}'), color: SchooKeepColors.warning),
                  ]),
                  const SizedBox(height: 12),
                  row(context.tr(en: 'Reported by', ar: 'المُبلِّغ'), '${reporterRoleLabel(context, i.reporterRole)}: ${i.reporterName}'),
                  row(context.tr(en: 'Reported on', ar: 'تاريخ البلاغ'), fmtDate(context, i.createdAt, withTime: true)),
                  row(context.tr(en: 'What happened', ar: 'ما حدث'), i.description),
                  row(context.tr(en: 'Action taken at the time', ar: 'الإجراء الفوري'), i.immediateActionTaken),
                  row(context.tr(en: 'Witnesses', ar: 'الشهود'), i.witnesses),
                  if (i.resolvedAt != null) row(context.tr(en: 'Closed on', ar: 'تاريخ الإغلاق'), fmtDate(context, i.resolvedAt, withTime: true)),
                ],
              ),
            ),
            SectionLabel(context.tr(en: 'Status', ar: 'الحالة')),
            ChoiceRow<String>(
              options: [
                for (final s in ['submitted', 'under_review', 'action_plan_active', 'resolved']) (s, concernStatusLabel(context, s)),
              ],
              selected: _status,
              onSelected: (v) => setState(() => _status = v),
            ),
            SectionLabel(context.tr(en: 'Severity', ar: 'الخطورة')),
            ChoiceRow<String>(
              options: [for (final s in ['low', 'medium', 'high', 'critical']) (s, concernSeverityLabel(context, s))],
              selected: _severity,
              onSelected: (v) => setState(() => _severity = v),
            ),
            const SizedBox(height: 16),
            LabeledField(
              label: context.tr(en: 'Private notes (nurses only)', ar: 'ملاحظات خاصة (للممرضين فقط)'),
              controller: _notes,
              maxLines: 5,
              hint: context.tr(en: 'Conversations, observations, follow-up', ar: 'المحادثات والملاحظات والمتابعة'),
            ),
            LabeledField(
              label: context.tr(en: 'Resolution plan', ar: 'خطة المعالجة'),
              controller: _plan,
              maxLines: 5,
              hint: context.tr(
                en: 'What will be done, who is informed (parents, the bus driver)',
                ar: 'ما الذي سيُتخذ ومن يُبلَّغ (أولياء الأمور، سائق الحافلة)',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
