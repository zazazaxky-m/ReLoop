package id.reloop.reloop_mobile

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Called by lib/services/app_settings.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "id.reloop/app_settings")
            .setMethodCallHandler { call, result ->
                if (call.method == "open") result.success(openAppSettings()) else result.notImplemented()
            }
    }

    private fun openAppSettings(): Boolean =
        try {
            startActivity(
                Intent(
                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.fromParts("package", packageName, null),
                ),
            )
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
}
