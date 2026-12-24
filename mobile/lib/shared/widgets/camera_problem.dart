import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../services/app_settings.dart';
import '../../theme/colors.dart';
import '../../theme/dimens.dart';
import '../../theme/icons.dart';
import 'reloop_button.dart';

/// Shown in place of the camera picture when there is none.
class CameraProblem extends StatefulWidget {
  const CameraProblem({
    super.key,
    required this.error,
    required this.purpose,
    required this.onRetry,
  });

  final MobileScannerException error;

  /// What the camera is for: "memindai QR mesin".
  final String purpose;
  final VoidCallback onRetry;

  @override
  State<CameraProblem> createState() => _CameraProblemState();
}

class _CameraProblemState extends State<CameraProblem> with WidgetsBindingObserver {
  /// Only a visit to the settings may start the camera again. Android's own
  /// question pauses the app too, and would then come back forever.
  bool _visitedSettings = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_visitedSettings) return;
    _visitedSettings = false;
    widget.onRetry();
  }

  Future<void> _openSettings() async {
    _visitedSettings = true;
    final opened = await openAppSettings();
    if (opened || !mounted) return;
    _visitedSettings = false;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Buka Pengaturan HP > Aplikasi > ReLoop > Izin, lalu izinkan kamera.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final denied = widget.error.errorCode == MobileScannerErrorCode.permissionDenied;
    return ColoredBox(
      color: context.reloopBackground,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(ReLoopSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                denied ? 'Akses kamera dibutuhkan' : 'Kamera bermasalah',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: context.reloopForeground,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: ReLoopSpacing.sm),
              Text(
                denied
                    ? 'Izinkan kamera di Pengaturan untuk ${widget.purpose}.'
                    : 'Kamera tidak tersedia sekarang. Coba lagi sebentar lagi.',
                style: TextStyle(color: context.reloopMuted, fontSize: 13),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: ReLoopSpacing.lg),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: ReLoopSpacing.sm,
                children: [
                  if (denied)
                    ReLoopButton(
                      label: 'Buka Pengaturan',
                      expanded: false,
                      onPressed: _openSettings,
                    ),
                  ReLoopButton(
                    label: 'Coba lagi',
                    icon: denied ? null : ReLoopIcons.refresh,
                    variant: denied ? ReLoopButtonVariant.ghost : ReLoopButtonVariant.primary,
                    expanded: false,
                    onPressed: widget.onRetry,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
