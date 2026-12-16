package ec.edu.epn.crash_sos

import android.content.Context
import android.media.AudioManager
import android.media.ToneGenerator
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val ALERT_FEEDBACK_CHANNEL = "crash_sos/alert_feedback"
        private const val ALARM_TONE_DURATION_MS = 320
        // Patrón SOS corto-largo (cabe dentro de cada pulso de 1 segundo).
        private val SOS_VIBRATION_PATTERN = longArrayOf(0, 120, 80, 120, 80, 320)
    }

    private var toneGenerator: ToneGenerator? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            ALERT_FEEDBACK_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "playAlarmPulse" -> {
                    playAlarmPulse()
                    result.success(null)
                }

                "stopAlarm" -> {
                    stopAlarmFeedback()
                    result.success(null)
                }

                "setKeepScreenOn" -> {
                    val enabled = when (val args = call.arguments) {
                        is Boolean -> args
                        is Map<*, *> -> args["enabled"] as? Boolean ?: false
                        else -> false
                    }
                    setKeepScreenOn(enabled)
                    result.success(null)
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun playAlarmPulse() {
        playAlarmTone()
        triggerSosVibration()
    }

    private fun playAlarmTone() {
        try {
            val generator = toneGenerator
                ?: ToneGenerator(AudioManager.STREAM_ALARM, 100).also {
                    toneGenerator = it
                }
            generator.startTone(
                ToneGenerator.TONE_CDMA_ALERT_CALL_GUARD,
                ALARM_TONE_DURATION_MS
            )
        } catch (_: Throwable) {
            // Fallback seguro si el dispositivo o emulador no expone STREAM_ALARM.
            releaseToneGenerator()
        }
    }

    private fun triggerSosVibration() {
        try {
            val vibrator = resolveVibrator() ?: return
            if (!vibrator.hasVibrator()) return

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val effect = VibrationEffect.createWaveform(SOS_VIBRATION_PATTERN, -1)
                vibrator.vibrate(effect)
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(SOS_VIBRATION_PATTERN, -1)
            }
        } catch (_: Throwable) {
            // Evita fallos en hardware/emuladores sin soporte de vibración.
        }
    }

    private fun stopAlarmFeedback() {
        try {
            resolveVibrator()?.cancel()
        } catch (_: Throwable) {
            // Ignora errores de cancelación en hardware no disponible.
        }
        releaseToneGenerator()
    }

    private fun releaseToneGenerator() {
        try {
            toneGenerator?.stopTone()
        } catch (_: Throwable) {
            // Ignora si el tono ya había finalizado.
        }
        try {
            toneGenerator?.release()
        } catch (_: Throwable) {
            // Ignora si el recurso ya fue liberado.
        }
        toneGenerator = null
    }

    private fun setKeepScreenOn(enabled: Boolean) {
        runOnUiThread {
            try {
                if (enabled) {
                    window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                } else {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                }
            } catch (_: Throwable) {
                // Ignora si la ventana ya no está adjunta.
            }
        }
    }

    private fun resolveVibrator(): Vibrator? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val manager = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
            manager?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }

    override fun onDestroy() {
        stopAlarmFeedback()
        super.onDestroy()
    }
}
