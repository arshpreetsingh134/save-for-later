package dev.saveforlater.save_for_later

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The main app. Links from the Saved confirmation (sfl://card/<id>,
 * sfl://connect) are passed to Dart over a channel, so they open a page on
 * top of the app instead of going through Flutter's route handling.
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pending: String? = null

    private fun linkOf(intent: Intent?): String? =
        intent?.data?.takeIf { it.scheme == "sfl" }?.toString()

    override fun onCreate(savedInstanceState: Bundle?) {
        pending = linkOf(intent)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "saveforlater/link")
        channel?.setMethodCallHandler { call, result ->
            if (call.method == "initial") {
                result.success(pending)
                pending = null
            } else {
                result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        linkOf(intent)?.let { channel?.invokeMethod("link", it) }
    }
}
