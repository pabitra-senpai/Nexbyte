package io.nexbyte.app

import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.Display
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var shareChannel: MethodChannel? = null
    private var initialText: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        drawIntoCutout()
        initialText = extractSharedText(intent)
    }

    // Held sideways, a phone with a camera cutout would otherwise keep a black bar beside it.
    // The app draws there too; Flutter reports the cutout as padding, so nothing hides under it.
    private fun drawIntoCutout() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return
        val attrs = window.attributes
        attrs.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        window.attributes = attrs
    }

    // Many phones keep an app at 60 Hz (or less) unless the app asks for a faster display mode.
    // Ask for the fastest mode of the current screen size (90 / 120 Hz where the screen has it).
    // The system still decides: power saving or the user's refresh rate setting can lower it.
    override fun onResume() {
        super.onResume()
        requestHighRefreshRate()
    }

    private fun requestHighRefreshRate() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        try {
            @Suppress("DEPRECATION")
            val screen: Display = (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) getDisplay() else windowManager.defaultDisplay)
                ?: return
            val current = screen.mode
            val best = screen.supportedModes
                .filter { it.physicalWidth == current.physicalWidth && it.physicalHeight == current.physicalHeight }
                .maxByOrNull { it.refreshRate } ?: return
            if (best.refreshRate > current.refreshRate + 1f) {
                val attrs = window.attributes
                attrs.preferredDisplayModeId = best.modeId
                window.attributes = attrs
            }
        } catch (_: Throwable) {
            // A phone that refuses simply stays at its normal rate.
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        EngineBridge.attach(this, messenger)

        // Settings > App icon: which launcher alias is on, and switching to another one.
        MethodChannel(messenger, "nexbyte/app_icon").setMethodCallHandler { call, result ->
            when (call.method) {
                "get" -> result.success(AppIcon.current(this))
                "set" -> {
                    val id = call.argument<String>("id")
                    if (id != null && AppIcon.set(this, id)) result.success(true)
                    else result.error("icon", "Could not change the app icon", null)
                }
                else -> result.notImplemented()
            }
        }

        shareChannel = MethodChannel(messenger, "nexbyte/share").also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialText" -> {
                        result.success(initialText)
                        initialText = null
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        EngineBridge.onPermissionResult(requestCode, grantResults)
    }

    // The answer of the folder picker (Settings > Download folder).
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        EngineBridge.onActivityResult(requestCode, resultCode, data)
    }

    // App already running and another app shares a link to it.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        extractSharedText(intent)?.let { shareChannel?.invokeMethod("onShared", it) }
    }

    private fun extractSharedText(intent: Intent?): String? {
        if (intent?.action == Intent.ACTION_SEND && intent.type?.startsWith("text/") == true) {
            return intent.getStringExtra(Intent.EXTRA_TEXT)
        }
        return null
    }
}
