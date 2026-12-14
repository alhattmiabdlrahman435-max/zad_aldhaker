package com.zadaldhaker.app

import android.Manifest
import android.app.Activity
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.speech.RecognitionListener
import android.speech.RecognitionService
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Silent native Android SpeechRecognizer bridge for Quran recitation.
 *
 * Key improvements over generic speech_to_text:
 * - Prefers Google Search's SpeechRecognizer service over GoogleTTSRecognitionService when present.
 * - Temporarily mutes notification/system beep streams around start/stop/cancel so Android's
 *   recognition chime ("طن ططن") does not interrupt recitation.
 * - Configures long speech/silence timeouts and continuous partial results for Arabic.
 */
class QuranSpeechBridge(private val activity: Activity) :
    MethodChannel.MethodCallHandler,
    EventChannel.StreamHandler {

    companion object {
        private const val TAG = "QuranSpeechBridge"
        const val METHOD_CHANNEL = "com.zadaldhaker.app/quran_speech"
        const val EVENT_CHANNEL = "com.zadaldhaker.app/quran_speech_events"
        private const val REQ_RECORD_AUDIO = 4412

        private val GOOGLE_SEARCH_RECOGNITION_COMPONENT = ComponentName(
            "com.google.android.googlequicksearchbox",
            "com.google.android.voicesearch.serviceapi.GoogleRecognitionService",
        )
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val audioManager = activity.getSystemService(Context.AUDIO_SERVICE) as AudioManager

    private var eventSink: EventChannel.EventSink? = null
    private var recognizer: SpeechRecognizer? = null
    private var usingFallbackDefaultRecognizer = false

    private var pendingPermissionResult: MethodChannel.Result? = null
    private var mutedNotification = false
    private var mutedSystem = false
    private var unmuteRunnable: Runnable? = null

    private var lastPartialText: String = ""
    private var lastRmsEmitMs: Long = 0L

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "initialize" -> handleInitialize(result)
            "startListening" -> {
                val locale = call.argument<String>("locale") ?: "ar-SA"
                val preferOffline = call.argument<Boolean>("preferOffline") ?: false
                handleStartListening(locale, preferOffline, result)
            }
            "stopListening" -> {
                mainHandler.post {
                    muteSystemBeepsTemporarily(350L)
                    try {
                        recognizer?.stopListening()
                    } catch (e: Exception) {
                        Log.w(TAG, "stopListening error: ${e.message}")
                    }
                    result.success(null)
                }
            }
            "cancel" -> {
                mainHandler.post {
                    muteSystemBeepsTemporarily(350L)
                    try {
                        recognizer?.cancel()
                    } catch (e: Exception) {
                        Log.w(TAG, "cancel error: ${e.message}")
                    }
                    result.success(null)
                }
            }
            "vibrateError" -> {
                vibrateErrorPattern()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    @Suppress("DEPRECATION")
    private fun vibrateErrorPattern() {
        try {
            val vibrator: Vibrator? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val mgr = activity.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                mgr?.defaultVibrator
            } else {
                activity.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }
            if (vibrator == null || !vibrator.hasVibrator()) return
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator.vibrate(
                    VibrationEffect.createWaveform(longArrayOf(0L, 85L, 55L, 115L), -1),
                )
            } else {
                vibrator.vibrate(longArrayOf(0L, 85L, 55L, 115L), -1)
            }
        } catch (e: Exception) {
            Log.w(TAG, "vibrateErrorPattern failed: ${e.message}")
        }
    }

    private fun hasRecordAudioPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            activity,
            Manifest.permission.RECORD_AUDIO,
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun handleInitialize(result: MethodChannel.Result) {
        if (!SpeechRecognizer.isRecognitionAvailable(activity)) {
            Log.w(TAG, "SpeechRecognizer.isRecognitionAvailable returned false")
            result.success(false)
            return
        }
        if (hasRecordAudioPermission()) {
            result.success(true)
            return
        }
        pendingPermissionResult?.success(false)
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(Manifest.permission.RECORD_AUDIO),
            REQ_RECORD_AUDIO,
        )
    }

    fun onRequestPermissionsResult(
        requestCode: Int,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != REQ_RECORD_AUDIO) return false
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        pendingPermissionResult?.success(granted)
        pendingPermissionResult = null
        return true
    }

    private fun handleStartListening(
        locale: String,
        preferOffline: Boolean,
        result: MethodChannel.Result,
    ) {
        if (!hasRecordAudioPermission()) {
            result.error("PERMISSION_DENIED", "RECORD_AUDIO permission not granted", null)
            return
        }
        mainHandler.post {
            try {
                lastPartialText = ""
                ensureRecognizer()
                val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                    putExtra(
                        RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                        RecognizerIntent.LANGUAGE_MODEL_FREE_FORM,
                    )
                    putExtra(RecognizerIntent.EXTRA_LANGUAGE, locale)
                    putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                    putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 3)
                    putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, activity.packageName)
                    putExtra(
                        RecognizerIntent.EXTRA_SPEECH_INPUT_MINIMUM_LENGTH_MILLIS,
                        60_000L,
                    )
                    putExtra(
                        RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS,
                        10_000L,
                    )
                    putExtra(
                        RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS,
                        8_000L,
                    )
                    if (preferOffline) {
                        putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
                    }
                }
                muteSystemBeepsTemporarily(700L)
                recognizer?.startListening(intent)
                emitEvent(mapOf("type" to "status", "status" to "listening"))
                result.success(true)
            } catch (e: Exception) {
                Log.e(TAG, "startListening failed: ${e.message}", e)
                restoreSystemBeepsNow()
                result.error("START_FAILED", e.message ?: "Failed to start recognizer", null)
            }
        }
    }

    private fun ensureRecognizer() {
        if (recognizer != null) return

        val googleServiceInfo = try {
            val probe = Intent(RecognitionService.SERVICE_INTERFACE).apply {
                component = GOOGLE_SEARCH_RECOGNITION_COMPONENT
            }
            activity.packageManager.resolveService(probe, 0)
        } catch (_: Exception) {
            null
        }

        val instance = if (!usingFallbackDefaultRecognizer && googleServiceInfo != null) {
            Log.i(TAG, "Creating SpeechRecognizer with GoogleRecognitionService")
            SpeechRecognizer.createSpeechRecognizer(activity, GOOGLE_SEARCH_RECOGNITION_COMPONENT)
        } else {
            Log.i(TAG, "Creating default SpeechRecognizer")
            usingFallbackDefaultRecognizer = true
            SpeechRecognizer.createSpeechRecognizer(activity)
        }

        instance.setRecognitionListener(createRecognitionListener())
        recognizer = instance
    }

    private fun destroyRecognizer() {
        try {
            recognizer?.destroy()
        } catch (_: Exception) {
        }
        recognizer = null
    }

    private fun createRecognitionListener(): RecognitionListener {
        return object : RecognitionListener {
            override fun onReadyForSpeech(params: Bundle?) {
                // Keep beep muted slightly past onReadyForSpeech so any delayed chime is suppressed.
                muteSystemBeepsTemporarily(180L)
                emitEvent(mapOf("type" to "ready"))
            }

            override fun onBeginningOfSpeech() {
                emitEvent(mapOf("type" to "status", "status" to "listening"))
            }

            override fun onRmsChanged(rmsdB: Float) {
                val now = System.currentTimeMillis()
                if (now - lastRmsEmitMs < 65L) return
                lastRmsEmitMs = now
                emitEvent(mapOf("type" to "rms", "db" to rmsdB.toDouble()))
            }

            override fun onBufferReceived(buffer: ByteArray?) {}

            override fun onEndOfSpeech() {
                muteSystemBeepsTemporarily(250L)
                emitEvent(mapOf("type" to "status", "status" to "end_of_speech"))
            }

            override fun onError(error: Int) {
                restoreSystemBeepsNow()
                val errorName = mapErrorName(error)
                Log.w(TAG, "SpeechRecognizer onError: $error ($errorName)")

                // If GoogleRecognitionService failed to bind/execute with client or permission
                // error on this device, fall back to the default system SpeechRecognizer once.
                if (!usingFallbackDefaultRecognizer &&
                    (error == SpeechRecognizer.ERROR_CLIENT ||
                        error == SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS)
                ) {
                    usingFallbackDefaultRecognizer = true
                    destroyRecognizer()
                }

                val permanent = error == SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS ||
                    error == SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED ||
                    error == SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE ||
                    error == SpeechRecognizer.ERROR_RECOGNIZER_BUSY

                emitEvent(
                    mapOf(
                        "type" to "error",
                        "code" to error,
                        "name" to errorName,
                        "permanent" to permanent,
                    ),
                )
            }

            override fun onResults(results: Bundle?) {
                val matches = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                val best = matches?.firstOrNull()?.trim().orEmpty()
                val text = if (best.isNotEmpty()) best else lastPartialText
                if (text.isNotEmpty()) {
                    emitEvent(mapOf("type" to "final", "text" to text))
                }
                emitEvent(mapOf("type" to "status", "status" to "stopped"))
            }

            override fun onPartialResults(partialResults: Bundle?) {
                val matches =
                    partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                val text = matches?.firstOrNull()?.trim().orEmpty()
                if (text.isNotEmpty() && text != lastPartialText) {
                    lastPartialText = text
                    emitEvent(mapOf("type" to "partial", "text" to text))
                }
            }

            override fun onEvent(eventType: Int, params: Bundle?) {}
        }
    }

    private fun mapErrorName(code: Int): String {
        return when (code) {
            SpeechRecognizer.ERROR_NETWORK_TIMEOUT -> "error_network_timeout"
            SpeechRecognizer.ERROR_NETWORK -> "error_network"
            SpeechRecognizer.ERROR_AUDIO -> "error_audio"
            SpeechRecognizer.ERROR_SERVER -> "error_server"
            SpeechRecognizer.ERROR_CLIENT -> "error_client"
            SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "error_speech_timeout"
            SpeechRecognizer.ERROR_NO_MATCH -> "error_no_match"
            SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "error_recognizer_busy"
            SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "error_insufficient_permissions"
            SpeechRecognizer.ERROR_TOO_MANY_REQUESTS -> "error_too_many_requests"
            SpeechRecognizer.ERROR_SERVER_DISCONNECTED -> "error_server_disconnected"
            SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED -> "error_language_not_supported"
            SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE -> "error_language_unavailable"
            else -> "error_unknown_$code"
        }
    }

    private fun emitEvent(payload: Map<String, Any>) {
        mainHandler.post {
            eventSink?.success(payload)
        }
    }

    private fun muteSystemBeepsTemporarily(durationMs: Long) {
        unmuteRunnable?.let { mainHandler.removeCallbacks(it) }

        if (!mutedNotification) {
            mutedNotification = tryMuteStream(AudioManager.STREAM_NOTIFICATION)
        }
        if (!mutedSystem) {
            mutedSystem = tryMuteStream(AudioManager.STREAM_SYSTEM)
        }

        val runnable = Runnable { restoreSystemBeepsNow() }
        unmuteRunnable = runnable
        mainHandler.postDelayed(runnable, durationMs)
    }

    private fun tryMuteStream(stream: Int): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
                audioManager.isStreamMute(stream)
            ) {
                false
            } else {
                audioManager.adjustStreamVolume(stream, AudioManager.ADJUST_MUTE, 0)
                true
            }
        } catch (_: SecurityException) {
            false
        } catch (_: Exception) {
            false
        }
    }

    private fun restoreSystemBeepsNow() {
        unmuteRunnable?.let { mainHandler.removeCallbacks(it) }
        unmuteRunnable = null

        if (mutedNotification) {
            try {
                audioManager.adjustStreamVolume(
                    AudioManager.STREAM_NOTIFICATION,
                    AudioManager.ADJUST_UNMUTE,
                    0,
                )
            } catch (_: Exception) {
            }
            mutedNotification = false
        }
        if (mutedSystem) {
            try {
                audioManager.adjustStreamVolume(
                    AudioManager.STREAM_SYSTEM,
                    AudioManager.ADJUST_UNMUTE,
                    0,
                )
            } catch (_: Exception) {
            }
            mutedSystem = false
        }
    }

    fun dispose() {
        restoreSystemBeepsNow()
        destroyRecognizer()
        pendingPermissionResult = null
        eventSink = null
    }
}
