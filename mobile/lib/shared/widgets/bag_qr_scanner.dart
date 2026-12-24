import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../theme/colors.dart';
import '../../theme/icons.dart';
import 'camera_problem.dart';
import 'scan_frame.dart';

/// Full-screen camera scanner that returns a trash-bag QR code string.
///
/// Accepts either a raw `BAG-XXXXXXXXXXXX` code or a URL/text that contains it.
Future<String?> scanBagQrCode(BuildContext context) {
  return Navigator.of(context, rootNavigator: true).push<String>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => const BagQrScannerScreen(),
    ),
  );
}

class BagQrScannerScreen extends StatefulWidget {
  const BagQrScannerScreen({super.key});

  @override
  State<BagQrScannerScreen> createState() => _BagQrScannerScreenState();
}

class _BagQrScannerScreenState extends State<BagQrScannerScreen>
    with WidgetsBindingObserver {
  late final MobileScannerController _controller;
  bool _handled = false;
  bool _torchOn = false;
  final _manualCtrl = TextEditingController();

  /// Moves the running camera to the other layout when the phone turns.
  final _cameraKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
    );
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _manualCtrl.dispose();
    _controller.dispose();
    super.dispose();
  }

  // coverage:ignore-start
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_controller.value.hasCameraPermission) return;
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(_controller.start());
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        unawaited(_controller.stop());
    }
  }
  // coverage:ignore-end

  String? _extractBagCode(String raw) {
    final trimmed = raw.trim();
    final bagMatch = RegExp(r'BAG-[A-F0-9]{12}', caseSensitive: false)
        .firstMatch(trimmed);
    if (bagMatch != null) {
      return bagMatch.group(0)!.toUpperCase();
    }
    // Allow pasting a bare code that already looks like BAG-...
    if (RegExp(r'^BAG-[A-Za-z0-9-]{6,}$').hasMatch(trimmed)) {
      return trimmed.toUpperCase();
    }
    return null;
  }

  // coverage:ignore-start
  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    final raw = capture.barcodes.firstOrNull?.rawValue;
    if (raw == null || raw.isEmpty) return;

    final code = _extractBagCode(raw);
    if (code == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('QR bukan kode trash bag. Cari kode BAG-...'),
          backgroundColor: ReLoopColors.danger,
        ),
      );
      return;
    }

    _handled = true;
    HapticFeedback.mediumImpact();
    unawaited(_controller.stop());
    if (mounted) Navigator.of(context).pop(code);
  }
  // coverage:ignore-end

  void _submitManual() {
    final code = _extractBagCode(_manualCtrl.text);
    if (code == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Format kode tidak valid. Contoh: BAG-A1B2C3D4E5F6'),
          backgroundColor: ReLoopColors.danger,
        ),
      );
      return;
    }
    _handled = true;
    Navigator.of(context).pop(code);
  }

  Future<void> _restartCamera() async {
    try {
      await _controller.stop();
      await _controller.start();
    } on Exception {
      // The camera view shows what is wrong.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // A phone held sideways has no height to spare, least of all with
            // the keyboard up.
            if (MediaQuery.sizeOf(context).height < 480 &&
                constraints.maxWidth > constraints.maxHeight) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: KeyedSubtree(key: _cameraKey, child: _buildCamera())),
                  SizedBox(
                    width: 340,
                    child: SingleChildScrollView(
                      child: Column(children: [_buildHeader(), _buildManualEntry()]),
                    ),
                  ),
                ],
              );
            }
            return Column(
              children: [
                _buildHeader(),
                Expanded(child: KeyedSubtree(key: _cameraKey, child: _buildCamera())),
                _buildManualEntry(),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildCamera() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => CameraProblem(
              error: error,
              purpose: 'memindai QR kantong',
              onRetry: () => unawaited(_restartCamera()),
            ),
          ),
          ValueListenableBuilder<MobileScannerState>(
            valueListenable: _controller,
            builder: (context, state, _) => state.error != null
                ? const SizedBox.shrink()
                : const IgnorePointer(child: ScanFrame()),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Tutup',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(ReLoopIcons.close, color: Colors.white),
          ),
          const Expanded(
            child: Text(
              'Scan QR Kantong',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
          ),
          IconButton(
            tooltip: _torchOn ? 'Matikan senter' : 'Nyalakan senter',
            // coverage:ignore-start
            onPressed: () async {
              await _controller.toggleTorch();
              if (!mounted) return;
              setState(() => _torchOn = !_torchOn);
            },
            // coverage:ignore-end
            icon: Icon(
              _torchOn ? ReLoopIcons.torchOn : ReLoopIcons.torchOff,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildManualEntry() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      color: const Color(0xFF0B1220),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Arahkan kamera ke stiker QR kantong. Kodenya dimulai dengan BAG-.',
            style: TextStyle(color: Colors.white, fontSize: 13),
          ),
          const SizedBox(height: 12),
          const Text(
            'Atau masukkan kode manual',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _manualCtrl,
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w600,
                  ),
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    hintText: 'BAG-A1B2C3D4E5F6',
                    hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.35)),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.08),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  onSubmitted: (_) => _submitManual(),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: _submitManual,
                style: FilledButton.styleFrom(
                  backgroundColor: ReLoopColors.brand500,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                ),
                child: const Text('Pakai'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
