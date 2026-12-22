package com.zadaldhaker.app

import android.content.Context
import android.content.Intent
import android.hardware.GeomagneticField
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.hardware.display.DisplayManager
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.provider.Settings
import android.view.Display
import android.view.Surface
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlin.math.abs

class MainActivity : FlutterActivity() {
    companion object {
        private const val METHOD_CHANNEL = "com.zadaldhaker.app/compass_methods"
        private const val EVENT_CHANNEL = "com.zadaldhaker.app/compass"
        private const val ADHAN_CHANNEL = "com.zadaldhaker.app/adhan"
        private const val SYSTEM_CHANNEL = "com.zadaldhaker.app/system"
        private const val NAHHAS_MEDIA_CHANNEL = "com.zadaldhaker.app/nahhas_media"
        private const val NAHHAS_PDF_CHANNEL = "com.zadaldhaker.app/nahhas_pdf"
    }

    private var adhanChannel: MethodChannel? = null
    private var pendingAdhanPayload: String? = null
    private var quranSpeechBridge: QuranSpeechBridge? = null
    private var nahhasPdfBridge: NahhasPdfBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val compassBridge = PrecisionCompassBridge(applicationContext)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasSensors" -> result.success(compassBridge.hasSensors())
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(compassBridge)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SYSTEM_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openExternalUrl" -> {
                        val url = call.argument<String>("url")
                        if (url != null && url.startsWith("https://")) {
                            try {
                                val viewIntent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(viewIntent)
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        } else {
                            result.success(false)
                        }
                    }
                    "setKeepScreenOn" -> {
                        val enable = call.argument<Boolean>("enable") ?: false
                        runOnUiThread {
                            if (enable) {
                                window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            } else {
                                window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            }
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ADHAN_CHANNEL)
        adhanChannel = channel

        AdhanPlayerService.stateListener = { playing, prayerName ->
            channel.invokeMethod(
                "onAdhanStateChanged",
                mapOf(
                    "playing" to playing,
                    "prayerName" to prayerName,
                ),
            )
        }

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "scheduleAdhanAlarms" -> {
                    @Suppress("UNCHECKED_CAST")
                    val alarms = call.argument<List<Map<String, Any?>>>("alarms") ?: emptyList()
                    val loudMode = call.argument<Boolean>("loudMode") ?: true
                    AdhanScheduler.scheduleAlarms(applicationContext, alarms, loudMode)
                    result.success(true)
                }
                "cancelAllAdhanAlarms" -> {
                    AdhanScheduler.cancelAll(applicationContext)
                    result.success(true)
                }
                "playAdhanNow" -> {
                    val prayerName = call.argument<String>("prayerName") ?: "الصلاة"
                    val cityName = call.argument<String>("cityName") ?: ""
                    val prayerKey = call.argument<String>("prayerKey") ?: "prayer"
                    val loudMode = call.argument<Boolean>("loudMode") ?: true
                    val serviceIntent = Intent(applicationContext, AdhanPlayerService::class.java).apply {
                        action = AdhanPlayerService.ACTION_PLAY
                        putExtra(AdhanPlayerService.EXTRA_PRAYER_KEY, prayerKey)
                        putExtra(AdhanPlayerService.EXTRA_PRAYER_NAME, prayerName)
                        putExtra(AdhanPlayerService.EXTRA_CITY_NAME, cityName)
                        putExtra(AdhanPlayerService.EXTRA_LOUD_MODE, loudMode)
                    }
                    ContextCompat.startForegroundService(applicationContext, serviceIntent)
                    result.success(true)
                }
                "stopAdhanNow" -> {
                    val stopIntent = Intent(applicationContext, AdhanPlayerService::class.java).apply {
                        action = AdhanPlayerService.ACTION_STOP
                    }
                    applicationContext.startService(stopIntent)
                    result.success(true)
                }
                "scheduleTestAdhan" -> {
                    val seconds = call.argument<Int>("seconds") ?: 5
                    val prayerName = call.argument<String>("prayerName") ?: "الظهر"
                    val cityName = call.argument<String>("cityName") ?: ""
                    val loudMode = call.argument<Boolean>("loudMode") ?: true
                    AdhanScheduler.scheduleTestAlarm(
                        applicationContext,
                        seconds,
                        prayerName,
                        cityName,
                        loudMode,
                    )
                    result.success(true)
                }
                "isAdhanPlaying" -> {
                    result.success(
                        mapOf(
                            "playing" to AdhanPlayerService.isPlaying,
                            "prayerName" to AdhanPlayerService.activePrayerName,
                        ),
                    )
                }
                "canScheduleExactAlarms" -> {
                    result.success(AdhanScheduler.canScheduleExactAlarms(applicationContext))
                }
                "requestExactAlarmsPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                        !AdhanScheduler.canScheduleExactAlarms(applicationContext)
                    ) {
                        try {
                            val intent = Intent(
                                Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                Uri.parse("package:$packageName"),
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                        } catch (_: Exception) {
                        }
                    }
                    result.success(AdhanScheduler.canScheduleExactAlarms(applicationContext))
                }
                "consumeLaunchPayload" -> {
                    val p = pendingAdhanPayload
                    pendingAdhanPayload = null
                    result.success(p)
                }
                else -> result.notImplemented()
            }
        }

        handleAdhanIntent(intent)

        val speechBridge = QuranSpeechBridge(this)
        quranSpeechBridge = speechBridge
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            QuranSpeechBridge.METHOD_CHANNEL,
        ).setMethodCallHandler(speechBridge)
        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            QuranSpeechBridge.EVENT_CHANNEL,
        ).setStreamHandler(speechBridge)

        val nahhasMediaChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            NAHHAS_MEDIA_CHANNEL,
        )
        NahhasMediaService.commandListener = { cmd ->
            nahhasMediaChannel.invokeMethod("onMediaCommand", mapOf("command" to cmd))
        }
        nahhasMediaChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "updateSession" -> {
                    val intent = Intent(applicationContext, NahhasMediaService::class.java).apply {
                        action = NahhasMediaService.ACTION_UPDATE
                        putExtra(NahhasMediaService.EXTRA_TITLE, call.argument<String>("title") ?: "")
                        putExtra(NahhasMediaService.EXTRA_SUBTITLE, call.argument<String>("subtitle") ?: "")
                        putExtra(NahhasMediaService.EXTRA_PLAYING, call.argument<Boolean>("playing") ?: false)
                        putExtra(NahhasMediaService.EXTRA_CAN_SKIP, call.argument<Boolean>("canSkip") ?: true)
                    }
                    try {
                        ContextCompat.startForegroundService(applicationContext, intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "stopSession" -> {
                    val stopIntent = Intent(applicationContext, NahhasMediaService::class.java).apply {
                        action = NahhasMediaService.ACTION_STOP
                    }
                    try {
                        applicationContext.startService(stopIntent)
                    } catch (_: Exception) {
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        val pdfBridge = NahhasPdfBridge()
        nahhasPdfBridge = pdfBridge
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            NAHHAS_PDF_CHANNEL,
        ).setMethodCallHandler(pdfBridge)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (quranSpeechBridge?.onRequestPermissionsResult(requestCode, grantResults) == true) {
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleAdhanIntent(intent)
    }

    private fun handleAdhanIntent(intent: Intent?) {
        val payload = intent?.getStringExtra("adhan_payload") ?: return
        if (payload.isEmpty()) return
        if (adhanChannel != null) {
            adhanChannel?.invokeMethod("onAdhanNotificationTap", payload)
            intent.removeExtra("adhan_payload")
        } else {
            pendingAdhanPayload = payload
        }
    }

    override fun onDestroy() {
        nahhasPdfBridge?.close()
        nahhasPdfBridge = null
        quranSpeechBridge?.dispose()
        quranSpeechBridge = null
        AdhanPlayerService.stateListener = null
        adhanChannel = null
        super.onDestroy()
    }
}

private class PrecisionCompassBridge(private val context: Context) :
    EventChannel.StreamHandler, SensorEventListener {

    private var sensorManager: SensorManager? = null
    private var display: Display? = null
    private var rotationVectorSensor: Sensor? = null
    private var geomagneticRotationSensor: Sensor? = null
    private var accelerometerSensor: Sensor? = null
    private var magneticSensor: Sensor? = null

    private var eventSink: EventChannel.EventSink? = null
    private var lastAccuracyStatus: Int = SensorManager.SENSOR_STATUS_ACCURACY_MEDIUM
    private var lastMagAccuracyStatus: Int = SensorManager.SENSOR_STATUS_ACCURACY_MEDIUM
    private var lastMagFieldUt: Double = 0.0
    private var hasMagFieldSample: Boolean = false
    private var nextEmitMs: Long = 0L
    private var isUprightMode: Boolean = false
    private var sensorsInitialized: Boolean = false

    private var declinationDeg: Double = 0.0
    private val accelFiltered = FloatArray(3)
    private val magFiltered = FloatArray(3)
    private var hasAccel = false
    private var hasMag = false

    private fun ensureSensorsInitialized() {
        if (sensorsInitialized) return
        sensorManager = context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        display = try {
            (context.getSystemService(Context.DISPLAY_SERVICE) as? DisplayManager)
                ?.getDisplay(Display.DEFAULT_DISPLAY)
        } catch (_: Exception) {
            null
        }
        rotationVectorSensor = sensorManager?.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
        geomagneticRotationSensor =
            sensorManager?.getDefaultSensor(Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR)
        accelerometerSensor = sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        magneticSensor = sensorManager?.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
        sensorsInitialized = true
    }

    fun hasSensors(): Boolean {
        ensureSensorsInitialized()
        return rotationVectorSensor != null ||
            geomagneticRotationSensor != null ||
            (accelerometerSensor != null && magneticSensor != null)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        ensureSensorsInitialized()
        nextEmitMs = 0L
        hasAccel = false
        hasMag = false

        val args = arguments as? Map<*, *>
        val lat = (args?.get("lat") as? Number)?.toDouble()
        val lng = (args?.get("lng") as? Number)?.toDouble()
        declinationDeg = if (lat != null && lng != null) {
            try {
                GeomagneticField(
                    lat.toFloat(),
                    lng.toFloat(),
                    0f,
                    System.currentTimeMillis(),
                ).declination.toDouble()
            } catch (_: Exception) {
                0.0
            }
        } else {
            0.0
        }

        val sm = sensorManager ?: return
        val delayUs = SensorManager.SENSOR_DELAY_UI
        hasMagFieldSample = false
        lastMagFieldUt = 0.0
        when {
            rotationVectorSensor != null -> {
                sm.registerListener(this, rotationVectorSensor, delayUs)
                // Also monitor raw magnetometer for real calibration accuracy & interference (µT).
                magneticSensor?.let { sm.registerListener(this, it, SensorManager.SENSOR_DELAY_NORMAL) }
            }
            geomagneticRotationSensor != null -> {
                sm.registerListener(this, geomagneticRotationSensor, delayUs)
                magneticSensor?.let { sm.registerListener(this, it, SensorManager.SENSOR_DELAY_NORMAL) }
            }
            accelerometerSensor != null && magneticSensor != null -> {
                sm.registerListener(this, accelerometerSensor, delayUs)
                sm.registerListener(this, magneticSensor, delayUs)
            }
        }
    }

    override fun onCancel(arguments: Any?) {
        sensorManager?.unregisterListener(this)
        eventSink = null
        nextEmitMs = 0L
    }

    override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) {
        if (sensor.type == Sensor.TYPE_MAGNETIC_FIELD) {
            lastMagAccuracyStatus = accuracy
            lastAccuracyStatus = accuracy
        } else if (sensor.type == Sensor.TYPE_ROTATION_VECTOR ||
            sensor.type == Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR
        ) {
            lastAccuracyStatus = accuracy
        }
    }

    override fun onSensorChanged(event: SensorEvent) {
        val rotationMatrix = FloatArray(9)
        var matrixReady = false

        when (event.sensor.type) {
            Sensor.TYPE_ROTATION_VECTOR, Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR -> {
                // Preserve full 4 quaternion components (x, y, z, w) so headings never flip when w < 0.
                val vec = if (event.values.size >= 4) {
                    floatArrayOf(event.values[0], event.values[1], event.values[2], event.values[3])
                } else {
                    event.values.clone()
                }
                if (vec.all { it.isFinite() }) {
                    SensorManager.getRotationMatrixFromVector(rotationMatrix, vec)
                    matrixReady = true
                }
            }
            Sensor.TYPE_ACCELEROMETER -> {
                val alpha = 0.20f
                for (i in 0..2) {
                    accelFiltered[i] = if (!hasAccel) event.values[i]
                    else accelFiltered[i] + alpha * (event.values[i] - accelFiltered[i])
                }
                hasAccel = true
                if (hasMag) {
                    val inc = FloatArray(9)
                    matrixReady = SensorManager.getRotationMatrix(
                        rotationMatrix,
                        inc,
                        accelFiltered,
                        magFiltered,
                    )
                }
            }
            Sensor.TYPE_MAGNETIC_FIELD -> {
                val mx = event.values[0].toDouble()
                val my = event.values[1].toDouble()
                val mz = event.values[2].toDouble()
                if (mx.isFinite() && my.isFinite() && mz.isFinite()) {
                    lastMagFieldUt = kotlin.math.sqrt(mx * mx + my * my + mz * mz)
                    hasMagFieldSample = true
                }
                if (event.accuracy != SensorManager.SENSOR_STATUS_NO_CONTACT) {
                    lastMagAccuracyStatus = event.accuracy
                }
                // Only compute fallback rotation matrix when rotation vector sensors are absent.
                if (rotationVectorSensor == null && geomagneticRotationSensor == null) {
                    val alpha = 0.20f
                    for (i in 0..2) {
                        magFiltered[i] = if (!hasMag) event.values[i]
                        else magFiltered[i] + alpha * (event.values[i] - magFiltered[i])
                    }
                    hasMag = true
                    if (hasAccel) {
                        val inc = FloatArray(9)
                        matrixReady = SensorManager.getRotationMatrix(
                            rotationMatrix,
                            inc,
                            accelFiltered,
                            magFiltered,
                        )
                    }
                }
            }
        }

        if (!matrixReady) return

        if (event.sensor.type == Sensor.TYPE_ROTATION_VECTOR ||
            event.sensor.type == Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR ||
            event.sensor.type == Sensor.TYPE_MAGNETIC_FIELD
        ) {
            if (event.accuracy != SensorManager.SENSOR_STATUS_NO_CONTACT) {
                lastAccuracyStatus = event.accuracy
            }
        }

        val now = SystemClock.elapsedRealtime()
        if (now < nextEmitMs) return
        nextEmitMs = now + 33L

        val worldZDotDeviceZ = rotationMatrix[8]
        // Hysteresis prevents mode chatter around ~60 deg pitch.
        isUprightMode = if (isUprightMode) {
            abs(worldZDotDeviceZ) < 0.55f
        } else {
            abs(worldZDotDeviceZ) < 0.35f
        }
        val rotation = display?.rotation ?: Surface.ROTATION_0

        // Direct vector heading: world East/North components of the pointing direction.
        // Flat: direction of the screen top; upright: direction of the phone back (-Z).
        val px: Float
        val py: Float
        val pz: Float
        if (isUprightMode) {
            px = 0f; py = 0f; pz = -1f
        } else {
            when (rotation) {
                Surface.ROTATION_90 -> { px = -1f; py = 0f; pz = 0f }
                Surface.ROTATION_180 -> { px = 0f; py = -1f; pz = 0f }
                Surface.ROTATION_270 -> { px = 1f; py = 0f; pz = 0f }
                else -> { px = 0f; py = 1f; pz = 0f }
            }
        }
        val east = rotationMatrix[0] * px + rotationMatrix[1] * py + rotationMatrix[2] * pz
        val north = rotationMatrix[3] * px + rotationMatrix[4] * py + rotationMatrix[5] * pz
        val magneticHeading = ((Math.toDegrees(Math.atan2(east.toDouble(), north.toDouble())) % 360.0) + 360.0) % 360.0
        val trueHeading = (((magneticHeading + declinationDeg) % 360.0) + 360.0) % 360.0

        val effectiveAccuracy = if (hasMagFieldSample) {
            minOf(lastAccuracyStatus, lastMagAccuracyStatus)
        } else {
            lastAccuracyStatus
        }
        val magneticInterference = hasMagFieldSample && (lastMagFieldUt < 22.0 || lastMagFieldUt > 68.0)
        val accuracyDeg = when {
            magneticInterference -> 55.0
            effectiveAccuracy == SensorManager.SENSOR_STATUS_ACCURACY_HIGH -> 10.0
            effectiveAccuracy == SensorManager.SENSOR_STATUS_ACCURACY_MEDIUM -> 20.0
            effectiveAccuracy == SensorManager.SENSOR_STATUS_ACCURACY_LOW -> 40.0
            else -> -1.0
        }

        // Encode field strength (µT) in the 2nd slot (headingForCameraMode is unused by UI)
        // when available, or trueHeading as before.
        eventSink?.success(doubleArrayOf(trueHeading, lastMagFieldUt, accuracyDeg))
    }
}
