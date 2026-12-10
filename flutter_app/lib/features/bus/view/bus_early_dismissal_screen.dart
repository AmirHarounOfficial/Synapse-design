import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/data_state.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/early_dismissal.dart';
import '../../../data/repositories/care_repository.dart';
import '../cubit/load_cubit.dart';
import '../widgets/bus_widgets.dart';

/// Children the nurse sends home early by bus on the driver's routes.
class BusEarlyDismissalScreen extends StatelessWidget {
  const BusEarlyDismissalScreen({super.key});

  static Future<List<EarlyDismissal>> _load() async {
    // The server already limits a driver to their own routes.
    final items = (await sl<CareRepository>().earlyDismissals()).items;
    return items.where((d) => d.pickupMethod == 'bus').toList();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LoadCubit<List<EarlyDismissal>>(_load, messageFor: CareRepository.messageFor),
      child: SchooKeepScaffold(
        showAiButton: false,
        scrollable: false,
        appBar: SchooKeepAppBar(
          title: context.tr(en: 'Early dismissals', ar: 'الانصراف المبكر'),
          onBack: () => context.safeBack('/bus/route'),
        ),
        body: BlocBuilder<LoadCubit<List<EarlyDismissal>>, DataState<List<EarlyDismissal>>>(
          builder: (context, state) {
            final cubit = context.read<LoadCubit<List<EarlyDismissal>>>();
            return RefreshIndicator(
              onRefresh: () => cubit.load(silent: true),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  BusDataView<List<EarlyDismissal>>(
                    state: state,
                    onRetry: cubit.load,
                    builder: (items) {
                      if (items.isEmpty) {
                        return BusEmptyView(
                          icon: LucideIcons.clock,
                          text: context.tr(
                            en: 'No early dismissals by bus on your routes.',
                            ar: 'لا يوجد انصراف مبكر بالحافلة على مساراتك.',
                          ),
                        );
                      }
                      return Column(children: [for (final d in items) _DismissalCard(dismissal: d)]);
                    },
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DismissalCard extends StatefulWidget {
  const _DismissalCard({required this.dismissal});
  final EarlyDismissal dismissal;

  @override
  State<_DismissalCard> createState() => _DismissalCardState();
}

class _DismissalCardState extends State<_DismissalCard> {
  bool _busy = false;

  Future<void> _acknowledge() async {
    setState(() => _busy = true);
    try {
      await sl<CareRepository>().acknowledgeDismissal(widget.dismissal.id);
      if (!mounted) return;
      showBusSnack(context, context.trRead(en: 'Acknowledged. The nurse can see it.', ar: 'تم التأكيد. يمكن للممرضة رؤية ذلك.'));
      await context.read<LoadCubit<List<EarlyDismissal>>>().load(silent: true);
    } catch (e) {
      if (mounted) showBusSnack(context, CareRepository.messageFor(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.dismissal;
    final name = context.isRTL && (d.studentNameAr?.isNotEmpty ?? false) ? d.studentNameAr! : (d.studentName ?? '#${d.studentId}');
    final acknowledged = d.driverAcknowledgedAt != null;
    final (statusLabel, bg, fg) = switch (d.status) {
      'completed' => (context.tr(en: 'Completed', ar: 'مكتمل'), SchooKeepColors.greenChipBg, SchooKeepColors.greenChipText),
      'cancelled' => (context.tr(en: 'Cancelled', ar: 'أُلغي'), SchooKeepColors.border, SchooKeepColors.textSecondary),
      _ when acknowledged => (context.tr(en: 'Acknowledged', ar: 'تم التأكيد'), const Color(0xFFDBEAFE), const Color(0xFF1D4ED8)),
      _ => (context.tr(en: 'Waiting for you', ar: 'بانتظارك'), SchooKeepColors.amberChipBg, SchooKeepColors.amberText),
    };
    return SchooKeepCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
              SchooKeepBadge(label: statusLabel, background: bg, foreground: fg, fontSize: 13),
            ],
          ),
          const SizedBox(height: 8),
          if (d.dismissAt != null)
            _line(LucideIcons.clock, context.tr(
              en: 'Leaves at ${fmtTime(d.dismissAt)} · ${fmtDate(d.dismissAt)}',
              ar: 'المغادرة الساعة ${fmtTime(d.dismissAt)} · ${fmtDate(d.dismissAt)}',
            )),
          if (d.busRouteName != null) _line(LucideIcons.bus, d.busRouteName!),
          _line(LucideIcons.fileText, d.reason),
          if (d.isOpen && !acknowledged) ...[
            const SizedBox(height: 12),
            if (_busy)
              const SizedBox(height: 56, child: Center(child: CircularProgressIndicator()))
            else
              SchooKeepButton(
                label: context.tr(en: 'Acknowledge', ar: 'تأكيد الاستلام'),
                icon: LucideIcons.check,
                height: 56,
                onPressed: _acknowledge,
              ),
          ],
        ],
      ),
    );
  }

  Widget _line(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: SchooKeepColors.textSecondary),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 15))),
          ],
        ),
      );
}
