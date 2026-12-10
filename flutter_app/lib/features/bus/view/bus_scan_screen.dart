import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/pickup.dart';
import '../../../data/repositories/pickup_repository.dart';
import '../cubit/handover_cubit.dart';
import '../widgets/bus_widgets.dart';

/// Scan the authorised person's QR at the stop, check who they are, then
/// release the child or refuse.
class BusScanScreen extends StatelessWidget {
  const BusScanScreen({super.key, required this.routeId, this.stopName, this.expectedStudentId, this.expectedStudentName});

  final int routeId;
  final String? stopName;
  final int? expectedStudentId;
  final String? expectedStudentName;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => HandoverCubit(sl<PickupRepository>(), routeId: routeId, stopName: stopName),
      child: BlocBuilder<HandoverCubit, HandoverState>(
        builder: (context, state) {
          return SchooKeepScaffold(
            showAiButton: false,
            scrollable: state is! HandoverScanning,
            appBar: SchooKeepAppBar(
              title: expectedStudentName == null
                  ? context.tr(en: 'Scan QR code', ar: 'مسح رمز QR')
                  : context.tr(en: 'Hand over $expectedStudentName', ar: 'تسليم $expectedStudentName'),
              onBack: () => context.safeBack('/bus/handover'),
            ),
            body: switch (state) {
              HandoverScanning() => const _ScannerView(),
              HandoverVerifying() => Padding(
                  padding: const EdgeInsets.all(48),
                  child: Column(
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      Text(context.tr(en: 'Checking the code…', ar: 'جارٍ التحقق من الرمز…'), style: const TextStyle(fontSize: 16)),
                    ],
                  ),
                ),
              HandoverRejected(:final message) => _RejectedView(message: message),
              HandoverVerified() => _ConfirmView(state: state, expectedStudentId: expectedStudentId, expectedStudentName: expectedStudentName),
              HandoverReleased(:final pickup) => _DoneView(pickup: pickup, released: true),
              HandoverDenied(:final pickup) => _DoneView(pickup: pickup, released: false),
            },
          );
        },
      ),
    );
  }
}

class _ScannerView extends StatefulWidget {
  const _ScannerView();

  @override
  State<_ScannerView> createState() => _ScannerViewState();
}

class _ScannerViewState extends State<_ScannerView> {
  final MobileScannerController _controller = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    final raw = capture.barcodes.map((b) => b.rawValue).whereType<String>().where((v) => v.isNotEmpty).firstOrNull;
    if (raw != null) context.read<HandoverCubit>().scan(raw);
  }

  Future<void> _enterByHand() async {
    final controller = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr(en: 'Enter the code', ar: 'أدخل الرمز')),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(fontSize: 18),
          decoration: InputDecoration(
            hintText: context.tr(en: 'Code under the QR', ar: 'الرمز أسفل رمز QR'),
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(context.tr(en: 'Cancel', ar: 'إلغاء'))),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: Text(context.tr(en: 'Check', ar: 'تحقق')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (code != null && code.trim().isNotEmpty && mounted) context.read<HandoverCubit>().scan(code);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(
                color: Colors.black,
                child: MobileScanner(
                  controller: _controller,
                  onDetect: _onDetect,
                  errorBuilder: (context, error, child) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        context.tr(
                          en: 'The camera is not available. Enter the code by hand below.',
                          ar: 'الكاميرا غير متاحة. أدخل الرمز يدوياً في الأسفل.',
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 16),
                      ),
                    ),
                  ),
                ),
              ),
              Center(
                child: Container(
                  width: 240,
                  height: 240,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white, width: 3),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(
          color: SchooKeepColors.surface,
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text(
                context.tr(
                  en: 'Point the camera at the QR code on the person\'s phone.',
                  ar: 'وجّه الكاميرا إلى رمز QR على هاتف الشخص.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15),
              ),
              const SizedBox(height: 12),
              SchooKeepButton(
                label: context.tr(en: 'Enter code by hand', ar: 'إدخال الرمز يدوياً'),
                icon: LucideIcons.keyboard,
                variant: SchooKeepButtonVariant.outline,
                height: 56,
                onPressed: _enterByHand,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RejectedView extends StatelessWidget {
  const _RejectedView({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                const Icon(LucideIcons.shieldClose, size: 56, color: SchooKeepColors.error),
                const SizedBox(height: 12),
                Text(
                  context.tr(en: 'Do not release the child', ar: 'لا تسلّم الطفل'),
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: SchooKeepColors.error),
                ),
                const SizedBox(height: 8),
                Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            context.tr(
              en: 'Keep the child on the bus. If nobody else can show a valid code, record "Nobody came" so the nurse and parents are told.',
              ar: 'أبقِ الطفل في الحافلة. إذا لم يُظهر أحد رمزاً صالحاً، سجّل "لم يحضر أحد" لتُبلَّغ الممرضة وأولياء الأمور.',
            ),
            style: const TextStyle(fontSize: 15, color: SchooKeepColors.textSecondary),
          ),
          const SizedBox(height: 20),
          SchooKeepButton(
            label: context.tr(en: 'Scan again', ar: 'مسح مرة أخرى'),
            icon: LucideIcons.scanLine,
            height: 60,
            onPressed: context.read<HandoverCubit>().scanAgain,
          ),
          const SizedBox(height: 10),
          SchooKeepButton(
            label: context.tr(en: 'Back to hand-over', ar: 'العودة إلى التسليم'),
            variant: SchooKeepButtonVariant.outline,
            height: 56,
            onPressed: () => context.safeBack('/bus/handover'),
          ),
        ],
      ),
    );
  }
}

class _ConfirmView extends StatelessWidget {
  const _ConfirmView({required this.state, this.expectedStudentId, this.expectedStudentName});

  final HandoverVerified state;
  final int? expectedStudentId;
  final String? expectedStudentName;

  Future<void> _deny(BuildContext context) async {
    final reasons = <(String, String)>[
      ('The person does not match the photo', 'الشخص لا يطابق الصورة'),
      ('The child did not recognise the person', 'الطفل لم يتعرّف على الشخص'),
      ('The person seemed unfit to take the child', 'بدا الشخص غير مؤهل لاستلام الطفل'),
    ];
    final controller = TextEditingController();
    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(sheetContext).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.tr(en: 'Why are you refusing?', ar: 'ما سبب الرفض؟'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            for (final r in reasons)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SchooKeepButton(
                  label: context.tr(en: r.$1, ar: r.$2),
                  variant: SchooKeepButtonVariant.outline,
                  height: 56,
                  onPressed: () => Navigator.of(sheetContext).pop(context.trRead(en: r.$1, ar: r.$2)),
                ),
              ),
            TextField(
              controller: controller,
              style: const TextStyle(fontSize: 16),
              decoration: InputDecoration(
                labelText: context.tr(en: 'Other reason', ar: 'سبب آخر'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            SchooKeepButton(
              label: context.tr(en: 'Refuse hand-over', ar: 'رفض التسليم'),
              variant: SchooKeepButtonVariant.danger,
              height: 56,
              onPressed: () {
                final text = controller.text.trim();
                if (text.isNotEmpty) Navigator.of(sheetContext).pop(text);
              },
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (reason != null && reason.isNotEmpty && context.mounted) {
      await context.read<HandoverCubit>().deny(reason);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pickup = state.pickup;
    final person = pickup.authorizedPerson;
    final student = pickup.student;
    final childName = student != null ? studentName(context, student) : '#${pickup.studentId}';
    final otherChild = expectedStudentId != null && expectedStudentId != pickup.studentId;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: SchooKeepColors.greenChipBg, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                const Icon(LucideIcons.shieldCheck, color: SchooKeepColors.greenChipText, size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.tr(
                      en: 'Valid code. Check the person matches the photo.',
                      ar: 'رمز صالح. تأكد أن الشخص يطابق الصورة.',
                    ),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: SchooKeepColors.greenChipText),
                  ),
                ),
              ],
            ),
          ),
          if (otherChild) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: SchooKeepColors.amberChipBg, borderRadius: BorderRadius.circular(12)),
              child: Text(
                context.tr(
                  en: 'This code is for $childName, not for ${expectedStudentName ?? ''}. Hand over only $childName.',
                  ar: 'هذا الرمز لـ $childName وليس لـ ${expectedStudentName ?? ''}. سلّم $childName فقط.',
                ),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: SchooKeepColors.amberText),
              ),
            ),
          ],
          const SizedBox(height: 16),
          SchooKeepCard(
            child: Column(
              children: [
                PersonAvatar(photoUrl: person?.photoUrl, initials: person?.initials ?? '?', size: 120),
                const SizedBox(height: 12),
                Text(person?.name ?? context.tr(en: 'Authorised person', ar: 'شخص مفوَّض'),
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(relationshipLabel(context, person?.relationship),
                    style: const TextStyle(fontSize: 16, color: SchooKeepColors.textSecondary)),
                if (person?.photoUrl == null || person!.photoUrl!.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      context.tr(
                        en: 'No photo on file. Ask to see an ID card.',
                        ar: 'لا توجد صورة محفوظة. اطلب رؤية بطاقة الهوية.',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 14, color: SchooKeepColors.amberText, fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SchooKeepCard(
            child: Row(
              children: [
                PersonAvatar(photoUrl: student?.photoUrl, initials: student?.initials ?? '?', size: 56),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.tr(en: 'Child', ar: 'الطفل'),
                          style: const TextStyle(fontSize: 13, color: SchooKeepColors.textSecondary)),
                      Text(childName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      Text(
                        [
                          if (student?.classLabel.isNotEmpty ?? false) context.tr(en: 'Class ${student!.classLabel}', ar: 'الصف ${student.classLabel}'),
                          ?pickup.stopName,
                        ].join(' · '),
                        style: const TextStyle(fontSize: 14, color: SchooKeepColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (state.error != null) ...[
            const SizedBox(height: 12),
            Text(state.error!, style: const TextStyle(color: SchooKeepColors.error, fontSize: 15, fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: 20),
          if (state.busy)
            const SizedBox(height: 64, child: Center(child: CircularProgressIndicator()))
          else ...[
            SchooKeepButton(
              label: context.tr(en: 'Release $childName', ar: 'تسليم $childName'),
              icon: LucideIcons.checkCircle,
              height: 64,
              onPressed: context.read<HandoverCubit>().release,
            ),
            const SizedBox(height: 10),
            SchooKeepButton(
              label: context.tr(en: 'Refuse', ar: 'رفض'),
              icon: LucideIcons.xCircle,
              variant: SchooKeepButtonVariant.danger,
              height: 56,
              onPressed: () => _deny(context),
            ),
          ],
        ],
      ),
    );
  }
}

class _DoneView extends StatelessWidget {
  const _DoneView({required this.pickup, required this.released});

  final Pickup pickup;
  final bool released;

  @override
  Widget build(BuildContext context) {
    final childName = pickup.student != null ? studentName(context, pickup.student!) : '';
    final person = pickup.authorizedPerson?.name ?? '';
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(released ? LucideIcons.checkCircle2 : LucideIcons.shieldAlert,
              size: 80, color: released ? SchooKeepColors.accent : SchooKeepColors.error),
          const SizedBox(height: 16),
          Text(
            released
                ? context.tr(en: '$childName handed over to $person', ar: 'تم تسليم $childName إلى $person')
                : context.tr(en: 'Hand-over refused', ar: 'تم رفض التسليم'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            released
                ? context.tr(
                    en: 'Recorded as dropped off at ${fmtTime(parseTime(pickup.releasedAt) ?? DateTime.now())}. The parents were notified.',
                    ar: 'سُجّل النزول الساعة ${fmtTime(parseTime(pickup.releasedAt) ?? DateTime.now())}. أُبلغ أولياء الأمور.',
                  )
                : context.tr(
                    en: '$childName stays on the bus. The parents and the school nurse were told.',
                    ar: 'يبقى $childName في الحافلة. أُبلغ أولياء الأمور وممرضة المدرسة.',
                  ),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, color: SchooKeepColors.textSecondary),
          ),
          const SizedBox(height: 28),
          SchooKeepButton(
            label: context.tr(en: 'Done', ar: 'تم'),
            height: 60,
            onPressed: () => context.safeBack('/bus/handover'),
          ),
          if (!released) ...[
            const SizedBox(height: 10),
            SchooKeepButton(
              label: context.tr(en: 'Scan another code', ar: 'مسح رمز آخر'),
              variant: SchooKeepButtonVariant.outline,
              height: 56,
              onPressed: context.read<HandoverCubit>().scanAgain,
            ),
          ],
        ],
      ),
    );
  }
}
