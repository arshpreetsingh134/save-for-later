package dev.saveforlater.save_for_later

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode

/**
 * Receives shares from other apps. It runs the Dart function `shareMain`
 * (not the full app) on a transparent surface, so only a small "Saved"
 * confirmation shows over the sharing app before this activity finishes.
 */
class ShareActivity : FlutterActivity() {
    override fun getDartEntrypointFunctionName(): String = "shareMain"

    override fun getBackgroundMode(): BackgroundMode = BackgroundMode.transparent
}
