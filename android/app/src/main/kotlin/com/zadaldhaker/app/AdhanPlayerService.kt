package com.zadaldhaker.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import kotlin.math.roundToInt

class AdhanPlayerService : Service() {
    companion object {
        const val ACTION_PLAY = "com.zadaldhaker.app.action.PLAY_ADHAN"
        const val ACTION_STOP = "com.zadaldhaker.app.action.STOP_ADHAN"

        const val EXTRA_PRAYER_KEY = "prayer_key"
        const val EXTRA_PRAYER_NAME = "prayer_name"
        const val EXTRA_CITY_NAME = "city_name"
        const val EXTRA_LOUD_MODE = "loud_mode"

        private const val CHANNEL_ID = "adhan_playback_channel_v1"
        private const val NOTIFICATION_ID = 3901
        private const val MAX_WAKELOCK_MS = 4 * 60 * 1000L

        @Volatile
        var isPlaying: Boolean = false
            private set

        @Volatile
        var activePrayerName: String? = null
            private set

        @Volatile
        var stateListener: ((Boolean, String?) -> Unit)? = null
    }

    private var mediaPlayer: MediaPlayer? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var audioManager: AudioManager? = null
    private var focusRequest: AudioFocusRequest? = null
    private var previousAlarmVolume: Int? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    private val legacyAudioFocusListener = AudioManager.OnAudioFocusChangeListener { focusChange ->
        if (focusChange == AudioManager.AUDIOFOCUS_LOSS ||
            focusChange == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT
        ) {
            stopAndFinish()
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopAndFinish()
                return START_NOT_STICKY
            }
            ACTION_PLAY, null -> {
                val prayerKey = intent?.getStringExtra(EXTRA_PRAYER_KEY) ?: "prayer"
                val prayerName = intent?.getStringExtra(EXTRA_PRAYER_NAME) ?: "الصلاة"
                val cityName = intent?.getStringExtra(EXTRA_CITY_NAME) ?: ""
                val loudMode = intent?.getBooleanExtra(EXTRA_LOUD_MODE, true) ?: true
                startAdhanPlayback(prayerKey, prayerName, cityName, loudMode)
            }
        }
        return START_NOT_STICKY
    }

    private fun startAdhanPlayback(
        prayerKey: String,
        prayerName: String,
        cityName: String,
        loudMode: Boolean,
    ) {
        stopPlayerOnly()
        ensureChannel()

        val notification = buildNotification(prayerKey, prayerName, cityName)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }

        acquireWakeLock()
        audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        requestAudioFocus(loudMode)

        if (loudMode) {
            boostAlarmVolumeIfNeeded()
        }

        try {
            val afd = resources.openRawResourceFd(R.raw.adhan_sound)
            val player = MediaPlayer()
            val usage = if (loudMode) {
                AudioAttributes.USAGE_ALARM
            } else {
                AudioAttributes.USAGE_MEDIA
            }
            player.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(usage)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
            player.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            afd.close()
            player.setVolume(1.0f, 1.0f)
            player.setOnCompletionListener {
                stopAndFinish()
            }
            player.setOnErrorListener { _, _, _ ->
                stopAndFinish()
                true
            }
            player.prepare()
            player.start()
            mediaPlayer = player

            isPlaying = true
            activePrayerName = prayerName
            notifyStateChanged(true, prayerName)
        } catch (_: Exception) {
            stopAndFinish()
        }
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return

        val channel = NotificationChannel(
            CHANNEL_ID,
            "أذان الصلوات الخمس",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "تشغيل صوت الأذان الكامل عند دخول وقت الصلاة"
            setSound(null, null)
            enableVibration(true)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }
        manager.createNotificationChannel(channel)
    }

    private fun buildNotification(
        prayerKey: String,
        prayerName: String,
        cityName: String,
    ): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("adhan_payload", "prayer_monitor_$prayerKey")
        }
        val openPending = PendingIntent.getActivity(
            this,
            NOTIFICATION_ID,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val stopIntent = Intent(this, AdhanPlayerService::class.java).apply {
            action = ACTION_STOP
        }
        val stopPending = PendingIntent.getService(
            this,
            NOTIFICATION_ID + 1,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val subtitle = if (cityName.isNotEmpty()) {
            "$cityName • حيّ على الصلاة، حيّ على الفلاح"
        } else {
            "حيّ على الصلاة، حيّ على الفلاح"
        }

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_notify)
            .setColor(0xFF0A2E1C.toInt())
            .setContentTitle("حان الآن وقت أذان $prayerName")
            .setContentText(subtitle)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setContentIntent(openPending)
            .addAction(0, "إيقاف الأذان", stopPending)
            .build()
    }

    private fun acquireWakeLock() {
        releaseWakeLock()
        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return
        wakeLock = pm.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "zad_aldhaker:adhan_playback",
        ).apply {
            setReferenceCounted(false)
            acquire(MAX_WAKELOCK_MS)
        }
    }

    private fun releaseWakeLock() {
        try {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
            }
        } catch (_: Exception) {
        } finally {
            wakeLock = null
        }
    }

    private fun requestAudioFocus(loudMode: Boolean) {
        val am = audioManager ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val usage = if (loudMode) {
                AudioAttributes.USAGE_ALARM
            } else {
                AudioAttributes.USAGE_MEDIA
            }
            val attrs = AudioAttributes.Builder()
                .setUsage(usage)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(attrs)
                .setOnAudioFocusChangeListener(legacyAudioFocusListener)
                .build()
            focusRequest = req
            am.requestAudioFocus(req)
        } else {
            @Suppress("DEPRECATION")
            am.requestAudioFocus(
                legacyAudioFocusListener,
                if (loudMode) AudioManager.STREAM_ALARM else AudioManager.STREAM_MUSIC,
                AudioManager.AUDIOFOCUS_GAIN_TRANSIENT,
            )
        }
    }

    private fun abandonAudioFocus() {
        val am = audioManager ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focusRequest?.let { am.abandonAudioFocusRequest(it) }
            focusRequest = null
        } else {
            @Suppress("DEPRECATION")
            am.abandonAudioFocus(legacyAudioFocusListener)
        }
    }

    private fun boostAlarmVolumeIfNeeded() {
        val am = audioManager ?: return
        try {
            val maxVol = am.getStreamMaxVolume(AudioManager.STREAM_ALARM)
            val currentVol = am.getStreamVolume(AudioManager.STREAM_ALARM)
            val targetVol = (maxVol * 0.90).roundToInt().coerceAtLeast(1)
            if (currentVol < targetVol) {
                previousAlarmVolume = currentVol
                am.setStreamVolume(AudioManager.STREAM_ALARM, targetVol, 0)
            }
        } catch (_: SecurityException) {
            previousAlarmVolume = null
        } catch (_: Exception) {
            previousAlarmVolume = null
        }
    }

    private fun restoreAlarmVolume() {
        val prev = previousAlarmVolume ?: return
        previousAlarmVolume = null
        try {
            audioManager?.setStreamVolume(AudioManager.STREAM_ALARM, prev, 0)
        } catch (_: Exception) {
        }
    }

    private fun stopPlayerOnly() {
        try {
            mediaPlayer?.apply {
                if (isPlaying) stop()
                reset()
                release()
            }
        } catch (_: Exception) {
        } finally {
            mediaPlayer = null
        }
    }

    private fun stopAndFinish() {
        stopPlayerOnly()
        restoreAlarmVolume()
        abandonAudioFocus()
        releaseWakeLock()
        isPlaying = false
        activePrayerName = null
        notifyStateChanged(false, null)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    private fun notifyStateChanged(playing: Boolean, prayerName: String?) {
        mainHandler.post {
            stateListener?.invoke(playing, prayerName)
        }
    }

    override fun onDestroy() {
        stopPlayerOnly()
        restoreAlarmVolume()
        abandonAudioFocus()
        releaseWakeLock()
        isPlaying = false
        activePrayerName = null
        notifyStateChanged(false, null)
        super.onDestroy()
    }
}
