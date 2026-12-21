package com.zadaldhaker.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager

/**
 * Dedicated Section 3 (Sheikh Ali Al-Nahhas) MediaSession foreground service.
 * Keeps Quran recitation active in background / screen-off and exposes lock-screen
 * and Bluetooth headset controls (Play/Pause, Previous Ayah, Next Ayah, Stop).
 * Completely isolated from AdhanPlayerService (separate channel & notification ID).
 */
class NahhasMediaService : Service() {
    companion object {
        const val ACTION_UPDATE = "com.zadaldhaker.app.nahhas.ACTION_UPDATE"
        const val ACTION_STOP = "com.zadaldhaker.app.nahhas.ACTION_STOP"
        const val ACTION_CMD_PLAY_PAUSE = "com.zadaldhaker.app.nahhas.CMD_PLAY_PAUSE"
        const val ACTION_CMD_NEXT = "com.zadaldhaker.app.nahhas.CMD_NEXT"
        const val ACTION_CMD_PREV = "com.zadaldhaker.app.nahhas.CMD_PREV"
        const val ACTION_CMD_STOP = "com.zadaldhaker.app.nahhas.CMD_STOP"

        const val EXTRA_TITLE = "title"
        const val EXTRA_SUBTITLE = "subtitle"
        const val EXTRA_PLAYING = "playing"
        const val EXTRA_CAN_SKIP = "can_skip"

        private const val CHANNEL_ID = "nahhas_quran_media_v1"
        private const val NOTIFICATION_ID = 3951
        private const val MAX_WAKELOCK_MS = 2 * 60 * 60 * 1000L

        @Volatile
        var commandListener: ((String) -> Unit)? = null
    }

    private var mediaSession: MediaSession? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    private var currentTitle: String = "مصاحف الشيخ علي النحاس"
    private var currentSubtitle: String = "تلاوة القرآن الكريم"
    private var isPlaying: Boolean = false
    private var canSkip: Boolean = true

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        ensureChannel()
        initMediaSession()
    }

    private fun initMediaSession() {
        if (mediaSession != null) return
        val session = MediaSession(this, "NahhasQuranSession")
        session.setCallback(object : MediaSession.Callback() {
            override fun onPlay() {
                dispatchCommand("play")
            }

            override fun onPause() {
                dispatchCommand("pause")
            }

            override fun onSkipToNext() {
                dispatchCommand("next")
            }

            override fun onSkipToPrevious() {
                dispatchCommand("previous")
            }

            override fun onStop() {
                dispatchCommand("stop")
                stopAndFinish()
            }
        })
        session.isActive = true
        mediaSession = session
    }

    private fun dispatchCommand(cmd: String) {
        mainHandler.post {
            commandListener?.invoke(cmd)
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopAndFinish()
                return START_NOT_STICKY
            }
            ACTION_CMD_PLAY_PAUSE -> {
                dispatchCommand(if (isPlaying) "pause" else "play")
                return START_STICKY
            }
            ACTION_CMD_NEXT -> {
                dispatchCommand("next")
                return START_STICKY
            }
            ACTION_CMD_PREV -> {
                dispatchCommand("previous")
                return START_STICKY
            }
            ACTION_CMD_STOP -> {
                dispatchCommand("stop")
                stopAndFinish()
                return START_NOT_STICKY
            }
            ACTION_UPDATE, null -> {
                currentTitle = intent?.getStringExtra(EXTRA_TITLE) ?: currentTitle
                currentSubtitle = intent?.getStringExtra(EXTRA_SUBTITLE) ?: currentSubtitle
                isPlaying = intent?.getBooleanExtra(EXTRA_PLAYING, isPlaying) ?: isPlaying
                canSkip = intent?.getBooleanExtra(EXTRA_CAN_SKIP, canSkip) ?: canSkip
                updateSessionAndForeground()
                return START_STICKY
            }
        }
        return START_NOT_STICKY
    }

    private fun updateSessionAndForeground() {
        ensureChannel()
        initMediaSession()
        val session = mediaSession ?: return

        val actions = PlaybackState.ACTION_PLAY or
            PlaybackState.ACTION_PAUSE or
            PlaybackState.ACTION_PLAY_PAUSE or
            PlaybackState.ACTION_STOP or
            (if (canSkip) PlaybackState.ACTION_SKIP_TO_NEXT or PlaybackState.ACTION_SKIP_TO_PREVIOUS else 0L)

        val stateCode = if (isPlaying) PlaybackState.STATE_PLAYING else PlaybackState.STATE_PAUSED
        val pbState = PlaybackState.Builder()
            .setActions(actions)
            .setState(stateCode, PlaybackState.PLAYBACK_POSITION_UNKNOWN, if (isPlaying) 1.0f else 0.0f)
            .build()
        session.setPlaybackState(pbState)

        val metadata = MediaMetadata.Builder()
            .putString(MediaMetadata.METADATA_KEY_TITLE, currentTitle)
            .putString(MediaMetadata.METADATA_KEY_ARTIST, currentSubtitle)
            .putString(MediaMetadata.METADATA_KEY_ALBUM, "مصاحف الشيخ علي النحاس")
            .build()
        session.setMetadata(metadata)

        if (isPlaying) {
            acquireWakeLock()
        } else {
            releaseWakeLock()
        }

        val notification = buildNotification(session)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK,
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
        } catch (_: Exception) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(NOTIFICATION_ID, notification)
        }
    }

    private fun buildNotification(session: MediaSession): Notification {
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)?.apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentPi = if (launchIntent != null) {
            PendingIntent.getActivity(
                this,
                300,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        } else {
            null
        }

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        builder
            .setSmallIcon(android.R.drawable.ic_media_play)
            .setContentTitle(currentTitle)
            .setContentText(currentSubtitle)
            .setOngoing(isPlaying)
            .setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setCategory(Notification.CATEGORY_TRANSPORT)

        if (contentPi != null) {
            builder.setContentIntent(contentPi)
        }

        val playPauseIcon = if (isPlaying) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play
        val playPauseLabel = if (isPlaying) "إيقاف مؤقت" else "تشغيل"

        val compactIndices: IntArray
        if (canSkip) {
            builder.addAction(
                Notification.Action.Builder(
                    Icon.createWithResource(this, android.R.drawable.ic_media_previous),
                    "السابقة",
                    servicePendingIntent(ACTION_CMD_PREV, 301),
                ).build(),
            )
            builder.addAction(
                Notification.Action.Builder(
                    Icon.createWithResource(this, playPauseIcon),
                    playPauseLabel,
                    servicePendingIntent(ACTION_CMD_PLAY_PAUSE, 302),
                ).build(),
            )
            builder.addAction(
                Notification.Action.Builder(
                    Icon.createWithResource(this, android.R.drawable.ic_media_next),
                    "التالية",
                    servicePendingIntent(ACTION_CMD_NEXT, 303),
                ).build(),
            )
            builder.addAction(
                Notification.Action.Builder(
                    Icon.createWithResource(this, android.R.drawable.ic_menu_close_clear_cancel),
                    "إيقاف",
                    servicePendingIntent(ACTION_CMD_STOP, 304),
                ).build(),
            )
            compactIndices = intArrayOf(0, 1, 2)
        } else {
            builder.addAction(
                Notification.Action.Builder(
                    Icon.createWithResource(this, playPauseIcon),
                    playPauseLabel,
                    servicePendingIntent(ACTION_CMD_PLAY_PAUSE, 302),
                ).build(),
            )
            builder.addAction(
                Notification.Action.Builder(
                    Icon.createWithResource(this, android.R.drawable.ic_menu_close_clear_cancel),
                    "إيقاف",
                    servicePendingIntent(ACTION_CMD_STOP, 304),
                ).build(),
            )
            compactIndices = intArrayOf(0, 1)
        }

        val mediaStyle = Notification.MediaStyle()
            .setMediaSession(session.sessionToken)
            .setShowActionsInCompactView(*compactIndices)
        builder.setStyle(mediaStyle)

        return builder.build()
    }

    private fun servicePendingIntent(action: String, reqCode: Int): PendingIntent {
        val intent = Intent(this, NahhasMediaService::class.java).apply {
            this.action = action
        }
        return PendingIntent.getService(
            this,
            reqCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (nm.getNotificationChannel(CHANNEL_ID) != null) return
        val ch = NotificationChannel(
            CHANNEL_ID,
            "تلاوة مصاحف الشيخ علي النحاس",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "إشعار التحكم بتلاوة القراءات في الخلفية وشاشة القفل"
            setShowBadge(false)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }
        nm.createNotificationChannel(ch)
    }

    private fun acquireWakeLock() {
        try {
            if (wakeLock == null) {
                val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "zadaldhaker:NahhasAudioLock")
                wakeLock?.setReferenceCounted(false)
            }
            if (wakeLock?.isHeld != true) {
                wakeLock?.acquire(MAX_WAKELOCK_MS)
            }
        } catch (_: Exception) {
        }
    }

    private fun releaseWakeLock() {
        try {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
            }
        } catch (_: Exception) {
        }
    }

    private fun stopAndFinish() {
        releaseWakeLock()
        try {
            mediaSession?.isActive = false
            mediaSession?.release()
            mediaSession = null
        } catch (_: Exception) {
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_REMOVE)
            } else {
                @Suppress("DEPRECATION")
                stopForeground(true)
            }
        } catch (_: Exception) {
        }
        stopSelf()
    }

    override fun onDestroy() {
        releaseWakeLock()
        try {
            mediaSession?.isActive = false
            mediaSession?.release()
            mediaSession = null
        } catch (_: Exception) {
        }
        super.onDestroy()
    }
}
