import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/router/safe_back.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/repositories/pickup_repository.dart';
import '../../cubit/pickup_scan_cubit.dart';
import '../../widgets/nurse_ui.dart';

/// Camera QR scanner for the school gate. A recognised code opens the pickup
/// check; an unknown code shows a "do not release" warning.
class GateScanScreen extends StatelessWidget {
  const GateScanScreen({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
        create: (_) => PickupScanCubit(sl<PickupRepository>()),
        child: const _View(),
      );
}

class _View extends StatefulWidget {
  const _View();

  @override
  State<_View> createState() => _ViewState();
}

class _ViewState extends State<_View> {
  final _controller = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
  final _manualCode = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    _manualCode.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    final cubit = context.read<PickupScanCubit>();
    if (cubit.state is! ScanIdle) return;
    for (final b in capture.barcodes) {
      final raw = b.rawValue;
      if (raw != null && raw.isNotEmpty) {
        cubit.verify(raw);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SchooKeepScaffold(
      roleContext: 'nurse',
      showAiButton: false,
      scrollable: false,
      title: context.tr(en: 'Scan QR code', ar: 'مسح رمز QR'),
      onBack: () => context.safeBack('/nurse/gate'),
      body: BlocConsumer<PickupScanCubit, ScanState>(
        listener: (context, state) {
          if (state is ScanMatched) context.pushReplacement('/nurse/gate/pickup/${state.pickup.id}');
        },
        builder: (context, state) => switch (state) {
          ScanNotRecognized() => _rejected(context, null),
          ScanFailed(:final message) => _rejected(context, message),
          _ => _camera(context, state is ScanVerifying || state is ScanMatched),
        },
      ),
    );
  }

  Widget _camera(BuildContext context, bool verifying) => Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: MobileScanner(
                    controller: _controller,
                    onDetect: _onDetect,
                    errorBuilder: (context, error, _) => ColoredBox(
                      color: Colors.black,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            context.tr(
                              en: 'Camera unavailable (${error.errorCode.name}). Type the code below or release without QR.',
                              ar: 'الكاميرا غير متاحة (${error.errorCode.name}). اكتبي الرمز أدناه أو سلّمي بدون رمز QR.',
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Center(
                  child: Container(
                    width: 240,
                    height: 240,
                    decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 3), borderRadius: BorderRadius.circular(16)),
                  ),
                ),
                if (verifying) const Center(child: CircularProgressIndicator(color: Colors.white)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.tr(en: "Point the camera at the QR code on the person's phone.", ar: 'وجّهي الكاميرا إلى رمز QR على هاتف الشخص.'),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _manualCode,
                        decoration: nurseInput(context.tr(en: 'Or type the code', ar: 'أو اكتبي الرمز')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      icon: const Icon(LucideIcons.check),
                      onPressed: verifying
                          ? null
                          : () {
                              final code = _manualCode.text.trim();
                              if (code.isNotEmpty) context.read<PickupScanCubit>().verify(code);
                            },
                    ),
                  ],
                ),
                TextButton(
                  onPressed: () => context.pushReplacement('/nurse/gate/manual'),
                  child: Text(context.tr(en: 'Release without QR', ar: 'تسليم بدون رمز QR')),
                ),
              ],
            ),
          ),
        ],
      );

  Widget _rejected(BuildContext context, String? message) => Container(
        color: SchooKeepColors.error,
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(LucideIcons.xCircle, size: 80, color: Colors.white),
            const SizedBox(height: 16),
            Text(context.tr(en: 'Do not release the child', ar: 'لا تسلّمي الطفل'),
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white)),
            const SizedBox(height: 8),
            Text(
              message ??
                  context.tr(
                    en: 'This QR code is not recognised, or this person may no longer collect the child.',
                    ar: 'رمز QR غير معروف، أو لم يعد هذا الشخص مخولاً باستلام الطفل.',
                  ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 24),
            SchooKeepButton(
              label: context.tr(en: 'Scan again', ar: 'المسح مرة أخرى'),
              variant: SchooKeepButtonVariant.outline,
              onPressed: () => context.read<PickupScanCubit>().reset(),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => context.pushReplacement('/nurse/gate/manual'),
              child: Text(context.tr(en: 'Check ID and release by hand', ar: 'التحقق من الهوية والتسليم يدوياً'),
                  style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
}
