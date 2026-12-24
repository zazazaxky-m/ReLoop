import 'dart:io';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../shared/widgets/reloop_button.dart';
import '../../theme/colors.dart';
import '../../theme/icons.dart';

// TODO(release): swap in the real numeric App Store id once the iOS build
// is published, e.g. https://apps.apple.com/app/id<numeric-id>.
const _androidStoreUrl =
    'https://play.google.com/store/apps/details?id=id.reloop.reloop_mobile';
const _iosStoreUrl = 'https://apps.apple.com/app/id.reloop.reloopMobile';

Future<void> _openAppStore() async {
  final uri = Uri.parse(Platform.isIOS ? _iosStoreUrl : _androidStoreUrl);
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    // No browser/store app available to handle the link; nothing sensible
    // to recover to from inside a non-dismissible dialog.
  }
}

class ForceUpdateDialog extends StatelessWidget {
  final String latestVersion;
  final String? changelog;

  const ForceUpdateDialog({
    super.key,
    required this.latestVersion,
    this.changelog,
  });

  static Future<void> showIfNeeded(BuildContext context, {required String latestVersion, String? changelog}) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => ForceUpdateDialog(latestVersion: latestVersion, changelog: changelog),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(ReLoopIcons.download, color: ReLoopColors.brand500, size: 28),
            const SizedBox(width: 12),
            Text('Update Tersedia', style: TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Versi baru ReLoop sudah tersedia. Silakan update untuk melanjutkan.', style: TextStyle(color: context.reloopMuted, fontSize: 14)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.reloopBrandSoft,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: context.reloopBrandSoftStrong),
              ),
              child: Row(
                children: [
                  Icon(ReLoopIcons.info, color: ReLoopColors.brand500, size: 18),
                  const SizedBox(width: 8),
                  Text('Versi $latestVersion', style: TextStyle(fontWeight: FontWeight.w700, color: context.reloopBrandText, fontSize: 14)),
                ],
              ),
            ),
            if (changelog != null) ...[
              const SizedBox(height: 12),
              Text(changelog!, style: TextStyle(color: context.reloopMutedSoft, fontSize: 12)),
            ],
          ],
        ),
        actions: [
          ReLoopButton(
            label: 'Update Sekarang',
            icon: ReLoopIcons.download,
            onPressed: () => _openAppStore(),
          ),
        ],
      ),
    );
  }
}
