package com.zadaldhaker.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.PowerManager
import androidx.core.content.ContextCompat

class AdhanAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val wakeLock = pm?.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "zad_aldhaker:adhan_alarm_handoff",
        )?.apply {
            setReferenceCounted(false)
            acquire(10_000L)
        }

        try {
            val serviceIntent = Intent(context, AdhanPlayerService::class.java).apply {
                action = AdhanPlayerService.ACTION_PLAY
                putExtra(
                    AdhanPlayerService.EXTRA_PRAYER_KEY,
                    intent.getStringExtra(AdhanPlayerService.EXTRA_PRAYER_KEY) ?: "prayer",
                )
                putExtra(
                    AdhanPlayerService.EXTRA_PRAYER_NAME,
                    intent.getStringExtra(AdhanPlayerService.EXTRA_PRAYER_NAME) ?: "الصلاة",
                )
                putExtra(
                    AdhanPlayerService.EXTRA_CITY_NAME,
                    intent.getStringExtra(AdhanPlayerService.EXTRA_CITY_NAME) ?: "",
                )
                putExtra(
                    AdhanPlayerService.EXTRA_LOUD_MODE,
                    intent.getBooleanExtra(AdhanPlayerService.EXTRA_LOUD_MODE, true),
                )
            }
            ContextCompat.startForegroundService(context, serviceIntent)
        } finally {
            try {
                if (wakeLock?.isHeld == true) {
                    wakeLock.release()
                }
            } catch (_: Exception) {
            }
        }
    }
}
