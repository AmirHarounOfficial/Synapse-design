import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/data_state.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/bus_route.dart';
import '../../../data/models/student.dart';
import '../../../data/repositories/bias_incident_repository.dart';
import '../../../data/repositories/bus_repository.dart';
import '../cubit/bus_day_cubit.dart';
import '../cubit/load_cubit.dart';
import '../widgets/bus_widgets.dart';
import 'bus_reports_screen.dart';

/// Riders of all the driver's routes, with the route each rides.
typedef _Riders = List<({Student student, BusRoute route})>;

/// New concern report about a child on the bus or at a stop. The reporter
/// is taken from the account on the server.
class BusReportFormScreen extends StatelessWidget {
  const BusReportFormScreen({super.key});

  static Future<_Riders> _loadRiders() async {
    final repo = sl<BusRepository>();
    final routes = (await repo.list()).items;
    final full = await Future.wait(routes.map((r) => repo.show(r.id)));
    final seen = <int>{};
    final out = <({Student student, BusRoute route})>[];
    for (final r in full) {
      for (final s in r.students) {
        if (seen.add(s.id)) out.add((student: s, route: r));
      }
    }
    out.sort((a, b) => a.student.name.compareTo(b.student.name));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LoadCubit<_Riders>(_loadRiders, messageFor: BusRepository.messageFor),
      child: SchooKeepScaffold(
        showAiButton: false,
        appBar: SchooKeepAppBar(
          title: context.tr(en: 'Report a concern', ar: 'الإبلاغ عن مشكلة'),
          onBack: () => context.safeBack('/bus/reports'),
        ),
        body: BlocBuilder<LoadCubit<_Riders>, DataState<_Riders>>(
          builder: (context, state) => BusDataView<_Riders>(
            state: state,
            onRetry: context.read<LoadCubit<_Riders>>().load,
            builder: (riders) => riders.isEmpty
                ? BusEmptyView(
                    icon: LucideIcons.users,
                    text: context.tr(en: 'There are no children on your routes yet.', ar: 'لا يوجد أطفال على مساراتك بعد.'),
                  )
                : _Form(riders: riders),
          ),
        ),
      ),
    );
  }
}

class _Form extends StatefulWidget {
  const _Form({required this.riders});
  final _Riders riders;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  final _formKey = GlobalKey<FormState>();
  final _busNumber = TextEditingController();
  final _description = TextEditingController();
  final _action = TextEditingController();
  final _witnesses = TextEditingController();
  int? _studentId;
  String _location = 'bus';
  String _category = 'bullying';
  String _severity = 'medium';
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    final day = context.read<BusDayCubit>().state;
    final current = day is DataLoaded<BusDay> ? day.data.current : null;
    _busNumber.text = current?.busNumber ?? widget.riders.first.route.busNumber ?? '';
  }

  @override
  void dispose() {
    _busNumber.dispose();
    _description.dispose();
    _action.dispose();
    _witnesses.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_studentId == null) {
      showBusSnack(context, context.trRead(en: 'Choose the child.', ar: 'اختر الطفل.'), error: true);
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _sending = true);
    String? opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    try {
      await sl<BiasIncidentRepository>().create(
        studentId: _studentId!,
        location: _location,
        busRouteNumber: opt(_busNumber),
        category: _category,
        severity: _severity,
        description: _description.text.trim(),
        immediateActionTaken: opt(_action),
        witnesses: opt(_witnesses),
      );
      if (!mounted) return;
      showBusSnack(context, context.trRead(en: 'Report sent to the school nurse.', ar: 'أُرسل البلاغ إلى ممرضة المدرسة.'));
      if (context.canPop()) {
        context.pop(true);
      } else {
        context.go('/bus/reports');
      }
    } catch (e) {
      if (mounted) showBusSnack(context, BiasIncidentRepository.messageFor(e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  InputDecoration _deco(String label) => InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      );

  Widget _choices(List<(String, String)> options, String value, ValueChanged<String> onChanged) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final o in options)
          ChoiceChip(
            label: Text(o.$2, style: const TextStyle(fontSize: 15)),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            selected: value == o.$1,
            onSelected: (_) => onChanged(o.$1),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<int>(
              initialValue: _studentId,
              isExpanded: true,
              itemHeight: 56,
              decoration: _deco(context.tr(en: 'Child', ar: 'الطفل')),
              items: [
                for (final r in widget.riders)
                  DropdownMenuItem(
                    value: r.student.id,
                    child: Text('${studentName(context, r.student)} · ${r.route.busNumber ?? r.route.name}',
                        overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (id) => setState(() {
                _studentId = id;
                final match = widget.riders.where((r) => r.student.id == id).firstOrNull;
                if (match?.route.busNumber != null) _busNumber.text = match!.route.busNumber!;
              }),
            ),
            const SizedBox(height: 16),
            BusSectionTitle(context.tr(en: 'Where', ar: 'المكان')),
            _choices([
              ('bus', context.tr(en: 'On the bus', ar: 'في الحافلة')),
              ('bus_stop', context.tr(en: 'At the bus stop', ar: 'عند موقف الحافلة')),
            ], _location, (v) => setState(() => _location = v)),
            const SizedBox(height: 12),
            TextFormField(
              controller: _busNumber,
              style: const TextStyle(fontSize: 16),
              decoration: _deco(context.tr(en: 'Bus number', ar: 'رقم الحافلة')),
            ),
            const SizedBox(height: 16),
            BusSectionTitle(context.tr(en: 'What happened', ar: 'ماذا حدث')),
            _choices([for (final c in busConcernCategories) (c.$1, context.tr(en: c.$2, ar: c.$3))], _category,
                (v) => setState(() => _category = v)),
            const SizedBox(height: 16),
            BusSectionTitle(context.tr(en: 'How serious', ar: 'درجة الخطورة')),
            _choices([
              ('low', context.tr(en: 'Low', ar: 'منخفضة')),
              ('medium', context.tr(en: 'Medium', ar: 'متوسطة')),
              ('high', context.tr(en: 'High', ar: 'عالية')),
              ('critical', context.tr(en: 'Critical', ar: 'حرجة')),
            ], _severity, (v) => setState(() => _severity = v)),
            const SizedBox(height: 16),
            TextFormField(
              controller: _description,
              minLines: 4,
              maxLines: 8,
              maxLength: 5000,
              style: const TextStyle(fontSize: 16),
              decoration: _deco(context.tr(en: 'Describe what happened', ar: 'صف ما حدث')),
              validator: (v) => (v == null || v.trim().length < 10)
                  ? context.trRead(en: 'Please write at least a few words.', ar: 'يرجى كتابة بضع كلمات على الأقل.')
                  : null,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _action,
              minLines: 2,
              maxLines: 4,
              style: const TextStyle(fontSize: 16),
              decoration: _deco(context.tr(en: 'What you did (optional)', ar: 'ما الإجراء الذي اتخذته (اختياري)')),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _witnesses,
              style: const TextStyle(fontSize: 16),
              decoration: _deco(context.tr(en: 'Witnesses (optional)', ar: 'الشهود (اختياري)')),
            ),
            const SizedBox(height: 20),
            if (_sending)
              const SizedBox(height: 60, child: Center(child: CircularProgressIndicator()))
            else
              SchooKeepButton(
                label: context.tr(en: 'Send to the nurse', ar: 'إرسال إلى الممرضة'),
                icon: LucideIcons.send,
                height: 60,
                onPressed: _submit,
              ),
          ],
        ),
      ),
    );
  }
}
