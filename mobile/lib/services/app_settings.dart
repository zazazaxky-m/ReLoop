import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the page of this app in the settings of the phone. After two refusals
/// Android no longer asks for a permission, so this is the only way back.
///
/// The Android side is in `MainActivity.kt`.
Future<bool> openAppSettings() async {
  try {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return await launchUrl(Uri.parse('app-settings:'));
    }
    const channel = MethodChannel('id.reloop/app_settings');
    return await channel.invokeMethod<bool>('open') ?? false;
  } on Exception catch (error) {
    debugPrint('App settings did not open: $error');
    return false;
  }
}
