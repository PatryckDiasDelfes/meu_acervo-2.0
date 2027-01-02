package app.meuacervo.meu_acervo

import android.content.Intent
import android.view.KeyEvent
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val READER_CHANNEL = "app.meuacervo/epub_reader"
    }

    private var readerChannel: MethodChannel? = null
    private var volumePageTurningEnabled = false
    private var previousWindowBrightness: Float? = null

    private val idleHandler = android.os.Handler(android.os.Looper.getMainLooper())
    private val releaseScreen = Runnable {
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }
    private var foreground = false

    private fun renewScreenTimeout() {
        if (!foreground) return
        if (window.attributes.flags and WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON == 0) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
        idleHandler.removeCallbacks(releaseScreen)
        idleHandler.postDelayed(releaseScreen, 10 * 60_000L)
    }

    override fun onResume() {
        super.onResume()
        foreground = true
        renewScreenTimeout()
    }

    override fun onUserInteraction() {
        super.onUserInteraction()
        renewScreenTimeout()
    }

    override fun onPause() {
        foreground = false
        idleHandler.removeCallbacks(releaseScreen)
        releaseScreen.run()
        super.onPause()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        readerChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            READER_CHANNEL,
        )
        readerChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "getApplicationBrightness" -> {
                    val override = window.attributes.screenBrightness
                    val system = android.provider.Settings.System.getInt(
                        contentResolver, android.provider.Settings.System.SCREEN_BRIGHTNESS, 128
                    ) / 255.0
                    result.success(if (override >= 0) override.toDouble() else system)
                }
                "setReaderImmersive" -> {
                    if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.R) {
                        val bars = android.view.WindowInsets.Type.systemBars()
                        window.insetsController?.apply {
                            if (call.argument<Boolean>("enabled") == true) {
                                systemBarsBehavior = android.view.WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
                                hide(bars)
                            } else {
                                show(bars)
                            }
                        }
                    }
                    result.success(null)
                }
                "setVolumePageTurningEnabled" -> {
                    volumePageTurningEnabled = call.argument<Boolean>("enabled") ?: false
                    result.success(null)
                }
                "shareSelectedText" -> {
                    val text = call.argument<String>("text")
                    val title = call.argument<String>("title") ?: "Compartilhar trecho"
                    if (text.isNullOrBlank()) {
                        result.error("EMPTY_SELECTION", "No selected text to share", null)
                    } else {
                        val intent = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, text)
                            putExtra(Intent.EXTRA_SUBJECT, title)
                        }
                        startActivity(Intent.createChooser(intent, "Compartilhar trecho"))
                        result.success(null)
                    }
                }
                "setApplicationBrightness" -> {
                    val brightness = call.argument<Double>("brightness")
                    if (brightness == null) {
                        result.error("INVALID_BRIGHTNESS", "Brightness is required", null)
                    } else {
                        if (previousWindowBrightness == null) {
                            previousWindowBrightness = window.attributes.screenBrightness
                        }
                        val attributes = window.attributes
                        attributes.screenBrightness = brightness.coerceIn(0.0, 1.0).toFloat()
                        window.attributes = attributes
                        result.success(null)
                    }
                }
                "resetApplicationBrightness" -> {
                    val attributes = window.attributes
                    attributes.screenBrightness = previousWindowBrightness
                        ?: WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
                    window.attributes = attributes
                    previousWindowBrightness = null
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val isVolumeKey = event.keyCode == KeyEvent.KEYCODE_VOLUME_UP ||
            event.keyCode == KeyEvent.KEYCODE_VOLUME_DOWN
        if (volumePageTurningEnabled && hasWindowFocus() && isVolumeKey) {
            if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0) {
                val direction = if (event.keyCode == KeyEvent.KEYCODE_VOLUME_UP) "next" else "previous"
                readerChannel?.invokeMethod("volumeKey", direction)
            }
            // Consume both key-down and key-up: enabled keys navigate pages,
            // rather than changing the device media volume.
            return true
        }
        return super.dispatchKeyEvent(event)
    }

    override fun onDestroy() {
        volumePageTurningEnabled = false
        previousWindowBrightness?.let { brightness ->
            val attributes = window.attributes
            attributes.screenBrightness = brightness
            window.attributes = attributes
        }
        previousWindowBrightness = null
        readerChannel?.setMethodCallHandler(null)
        readerChannel = null
        super.onDestroy()
    }
}
