package com.nothink.nothink

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.WindowManager.LayoutParams.FLAG_SECURE
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The other end of `AndroidBridge` in the Dart code.
 *
 * The fingerprint prompt of local_auth only works in a FragmentActivity.
 */
class MainActivity : FlutterFragmentActivity() {
    private var channel: MethodChannel? = null
    private var launchAction: Map<String, String>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Android repeats the old intent when the app is reopened from Recents or restored.
        val isRepeat = savedInstanceState != null ||
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (!isRepeat) launchAction = readLaunchAction(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        launchAction = readLaunchAction(intent) ?: return
        channel?.invokeMethod("launchActionWaiting", null)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nothink/android").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "takeLaunchAction" -> {
                        result.success(launchAction)
                        launchAction = null
                    }
                    "updateWidget" -> {
                        AnswersWidget.save(this@MainActivity, call.arguments as String)
                        result.success(null)
                    }
                    "setPrivate" -> {
                        window.setFlags(if (call.arguments as Boolean) FLAG_SECURE else 0, FLAG_SECURE)
                        result.success(null)
                    }
                    "requestAddWidget" -> result.success(requestAddWidget())
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun readLaunchAction(intent: Intent): Map<String, String>? = when (intent.action) {
        Intent.ACTION_SEND -> intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.let {
            mapOf(
                "type" to "share",
                "value" to it.toString(),
                "title" to (intent.getStringExtra(Intent.EXTRA_SUBJECT) ?: ""),
            )
        }
        AnswersWidget.ACTION_OPEN -> mapOf(
            "type" to "open",
            "value" to (intent.getStringExtra(AnswersWidget.EXTRA_ID) ?: ""),
        )
        AnswersWidget.ACTION_SEARCH -> mapOf("type" to "search")
        AnswersWidget.ACTION_VOICE -> mapOf("type" to "voice")
        else -> null
    }

    private fun requestAddWidget(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        val manager = AppWidgetManager.getInstance(this)
        return manager.isRequestPinAppWidgetSupported &&
            manager.requestPinAppWidget(ComponentName(this, AnswersWidget::class.java), null, null)
    }
}
