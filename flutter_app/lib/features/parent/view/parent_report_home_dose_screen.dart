import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/api_error.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/auth_user.dart';
import '../../../data/models/home_dose_report.dart';
import '../../../data/models/medication.dart';
import '../../../data/repositories/care_repository.dart';
import '../../../data/repositories/medication_repository.dart';
import '../widgets/labels.dart';
import '../widgets/load_cubit.dart';
import '../widgets/parent_ui.dart';
import 'parent_medications_screen.dart';

/// `/parent/app/report-home-dose`: tell the nurse a medicine was given at home
/// (so it is not given twice), and see past reports and whether the nurse saw
/// them.
class ParentReportHomeDoseScreen extends StatelessWidget {
  const ParentReportHomeDoseScreen({super.key});

  @override
  Widget build(BuildContext context) => ParentPage(
        title: context.tr(en: 'Dose given at home', ar: 'جرعة أُعطيت بالمنزل'),
        onBack: () => context.safeBack('/parent/app/medications'),
        body: ChildScope(
          builder: (context, child) => LoadView<(List<Medication>, List<HomeDoseReport>)>(
            load: () async {
              final (meds, reports) = await (
                sl<MedicationRepository>().list(studentId: child.id),
                sl<CareRepository>().homeDoseReports(studentId: child.id),
              ).wait;
              return (meds.items.where((m) => !m.isDeclined).toList(), reports.items);
            },
            builder: (context, data, reload) => _Body(child: child, meds: data.$1, reports: data.$2, reload: reload),
          ),
        ),
      );
}

class _Body extends StatefulWidget {
  const _Body({required this.child, required this.meds, required this.reports, required this.reload});

  final ChildSummary child;
  final List<Medication> meds;
  final List<HomeDoseReport> reports;
  final Future<void> Function() reload;

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  static const _other = -1;
  final _name = TextEditingController();
  final _dosage = TextEditingController();
  final _notes = TextEditingController();
  late int? _medId = widget.meds.isEmpty ? _other : widget.meds.first.id;
  DateTime _givenAt = DateTime.now();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _dosage.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: now.subtract(const Duration(days: 2)),
      lastDate: now,
      initialDate: _givenAt,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_givenAt));
    if (time == null) return;
    final picked = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (picked.isAfter(DateTime.now())) {
      if (mounted) {
        showSnack(context, context.trRead(en: 'The time cannot be in the future.', ar: 'لا يمكن أن يكون الوقت في المستقبل.'),
            error: true);
      }
      return;
    }
    setState(() => _givenAt = picked);
  }

  Future<void> _submit() async {
    final isOther = _medId == _other;
    if (isOther && _name.text.trim().isEmpty) {
      showSnack(context, context.trRead(en: 'Type the medicine name.', ar: 'اكتب اسم الدواء.'), error: true);
      return;
    }
    if (_givenAt.isAfter(DateTime.now())) {
      showSnack(context, context.trRead(en: 'The time cannot be in the future.', ar: 'لا يمكن أن يكون الوقت في المستقبل.'),
          error: true);
      return;
    }
    final med = isOther ? null : widget.meds.firstWhere((m) => m.id == _medId);
    setState(() => _busy = true);
    try {
      await sl<CareRepository>().reportHomeDose(
        studentId: widget.child.id,
        medicationId: med?.id,
        medicationName: med?.name ?? _name.text.trim(),
        dosage: _dosage.text.trim().isEmpty ? med?.dosage : _dosage.text.trim(),
        givenAt: _givenAt,
        notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      );
      if (!mounted) return;
      showSnack(context, context.trRead(en: 'The nurse was told.', ar: 'تم إبلاغ الممرضة.'));
      _name.clear();
      _dosage.clear();
      _notes.clear();
      setState(() => _givenAt = DateTime.now());
      await widget.reload();
    } catch (e) {
      if (mounted) showSnack(context, apiErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isOther = _medId == _other;
    return RefreshIndicator(
      onRefresh: widget.reload,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          NoticeBox(
            icon: LucideIcons.info,
            text: context.tr(
              en: 'Tell the nurse when ${firstName(context, widget.child)} had a medicine at home, so it is not given again at school.',
              ar: 'أبلغ الممرضة عندما يتناول ${firstName(context, widget.child)} دواءً في المنزل حتى لا يُعطى مرة أخرى في المدرسة.',
            ),
          ),
          DropdownButtonFormField<int>(
            initialValue: _medId,
            isExpanded: true,
            decoration: fieldDecoration(context.tr(en: 'Medicine', ar: 'الدواء')),
            items: [
              for (final m in widget.meds)
                DropdownMenuItem(value: m.id, child: Text('${medicationName(context, m)} ${m.dosage ?? ''}'.trim())),
              DropdownMenuItem(value: _other, child: Text(context.tr(en: 'Another medicine…', ar: 'دواء آخر…'))),
            ],
            onChanged: (v) => setState(() => _medId = v),
          ),
          if (isOther) ...[
            const SizedBox(height: 12),
            TextField(controller: _name, decoration: fieldDecoration(context.tr(en: 'Medicine name', ar: 'اسم الدواء'))),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _dosage,
            decoration: fieldDecoration(
              context.tr(en: 'Dose given (optional)', ar: 'الجرعة المعطاة (اختياري)'),
              hint: context.tr(en: 'e.g. 5 ml', ar: 'مثلاً: 5 مل'),
            ),
          ),
          const SizedBox(height: 12),
          SchooKeepCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(LucideIcons.clock, color: SchooKeepColors.primary),
              title: Text(context.tr(en: 'Given at', ar: 'وقت الإعطاء')),
              subtitle: Text(fmtDateTime(_givenAt)),
              trailing: Text(context.tr(en: 'Change', ar: 'تغيير'), style: const TextStyle(color: SchooKeepColors.primary)),
              onTap: _pickTime,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            maxLines: 3,
            decoration: fieldDecoration(context.tr(en: 'Notes (optional)', ar: 'ملاحظات (اختياري)')),
          ),
          const SizedBox(height: 16),
          SchooKeepButton(
            label: _busy ? context.tr(en: 'Sending…', ar: 'جارٍ الإرسال…') : context.tr(en: 'Tell the nurse', ar: 'إبلاغ الممرضة'),
            icon: LucideIcons.send,
            enabled: !_busy,
            onPressed: _busy ? null : _submit,
          ),
          SectionTitle(context.tr(en: 'Earlier reports', ar: 'البلاغات السابقة')),
          if (widget.reports.isEmpty)
            Text(context.tr(en: 'No reports yet.', ar: 'لا توجد بلاغات بعد.'),
                style: const TextStyle(color: SchooKeepColors.textSecondary))
          else
            for (final r in widget.reports) HomeDoseTile(report: r),
        ],
      ),
    );
  }
}
