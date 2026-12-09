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

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        readerChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            READER_CHANNEL,
        )
        readerChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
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
