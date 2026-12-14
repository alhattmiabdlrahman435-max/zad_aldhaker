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
    }

    private var adhanChannel: MethodChannel? = null
    private var pendingAdhanPayload: String? = null
    private var quranSpeechBridge: QuranSpeechBridge? = null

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
    private var nextEmitMs: Long = 0L

    private var declinationDeg: Double = 0.0
    private val accelFiltered = FloatArray(3)
    private val magFiltered = FloatArray(3)
    private var hasAccel = false
    private var hasMag = false

    private fun ensureSensorsInitialized() {
        if (sensorManager != null) return
        sensorManager = context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        display = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            context.display
        } else {
            @Suppress("DEPRECATION")
            (context.getSystemService(Context.DISPLAY_SERVICE) as? DisplayManager)
                ?.getDisplay(Display.DEFAULT_DISPLAY)
        }
        rotationVectorSensor = sensorManager?.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
        geomagneticRotationSensor =
            sensorManager?.getDefaultSensor(Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR)
        accelerometerSensor = sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        magneticSensor = sensorManager?.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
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
            GeomagneticField(
                lat.toFloat(),
                lng.toFloat(),
                0f,
                System.currentTimeMillis(),
            ).declination.toDouble()
        } else {
            0.0
        }

        val sm = sensorManager ?: return
        val delayUs = SensorManager.SENSOR_DELAY_UI
        when {
            rotationVectorSensor != null -> {
                sm.registerListener(this, rotationVectorSensor, delayUs)
            }
            geomagneticRotationSensor != null -> {
                sm.registerListener(this, geomagneticRotationSensor, delayUs)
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
        if (sensor.type == Sensor.TYPE_MAGNETIC_FIELD ||
            sensor.type == Sensor.TYPE_ROTATION_VECTOR ||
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

        if (!matrixReady) return

        val now = SystemClock.elapsedRealtime()
        if (now < nextEmitMs) return
        nextEmitMs = now + 33L

        val worldZDotDeviceZ = rotationMatrix[8]
        val upright = abs(worldZDotDeviceZ) < 0.45f
        val rotation = display?.rotation ?: Surface.ROTATION_0

        val remapped = FloatArray(9)
        if (upright) {
            // Device is held upright; remap Y -> Z to avoid gimbal flip.
            SensorManager.remapCoordinateSystem(
                rotationMatrix,
                SensorManager.AXIS_X,
                SensorManager.AXIS_Z,
                remapped,
            )
        } else {
            val (axisX, axisY) = when (rotation) {
                Surface.ROTATION_90 -> SensorManager.AXIS_Y to SensorManager.AXIS_MINUS_X
                Surface.ROTATION_180 -> SensorManager.AXIS_MINUS_X to SensorManager.AXIS_MINUS_Y
                Surface.ROTATION_270 -> SensorManager.AXIS_MINUS_Y to SensorManager.AXIS_X
                else -> SensorManager.AXIS_X to SensorManager.AXIS_Y
            }
            SensorManager.remapCoordinateSystem(rotationMatrix, axisX, axisY, remapped)
        }

        val orientation = FloatArray(3)
        SensorManager.getOrientation(remapped, orientation)
        val magneticHeading = ((Math.toDegrees(orientation[0].toDouble()) % 360.0) + 360.0) % 360.0
        val trueHeading = (((magneticHeading + declinationDeg) % 360.0) + 360.0) % 360.0

        val accuracyDeg = when (lastAccuracyStatus) {
            SensorManager.SENSOR_STATUS_ACCURACY_HIGH -> 10.0
            SensorManager.SENSOR_STATUS_ACCURACY_MEDIUM -> 20.0
            SensorManager.SENSOR_STATUS_ACCURACY_LOW -> 40.0
            else -> -1.0
        }

        eventSink?.success(doubleArrayOf(trueHeading, trueHeading, accuracyDeg))
    }
}
