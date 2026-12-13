package com.zadaldhaker.app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

object AdhanScheduler {
    private const val PREFS_NAME = "adhan_scheduler_prefs"
    private const val KEY_ALARMS_JSON = "scheduled_alarms_json"
    private const val KEY_LOUD_MODE = "loud_mode"
    private const val MIN_REQUEST_CODE = 3000
    private const val MAX_REQUEST_CODE = 3099
    private const val TEST_REQUEST_CODE = 3099

    fun canScheduleExactAlarms(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return false
        return am.canScheduleExactAlarms()
    }

    fun scheduleAlarms(
        context: Context,
        alarms: List<Map<String, Any?>>,
        loudMode: Boolean,
    ) {
        cancelAllInternal(context)

        val jsonArray = JSONArray()
        for (item in alarms) {
            val requestCode = (item["requestCode"] as? Number)?.toInt() ?: continue
            val triggerAtMillis = (item["triggerAtMillis"] as? Number)?.toLong() ?: continue
            val prayerKey = item["prayerKey"] as? String ?: continue
            val prayerName = item["prayerName"] as? String ?: continue
            val cityName = item["cityName"] as? String ?: ""

            val obj = JSONObject().apply {
                put("requestCode", requestCode)
                put("triggerAtMillis", triggerAtMillis)
                put("prayerKey", prayerKey)
                put("prayerName", prayerName)
                put("cityName", cityName)
            }
            jsonArray.put(obj)
        }

        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_ALARMS_JSON, jsonArray.toString())
            .putBoolean(KEY_LOUD_MODE, loudMode)
            .apply()

        rescheduleFromStorage(context)
    }

    fun rescheduleFromStorage(context: Context) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_ALARMS_JSON, null) ?: return
        val loudMode = prefs.getBoolean(KEY_LOUD_MODE, true)
        val now = System.currentTimeMillis()

        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val obj = arr.getJSONObject(i)
                val triggerAtMillis = obj.optLong("triggerAtMillis", 0L)
                if (triggerAtMillis <= now) continue

                scheduleSingle(
                    context = context,
                    requestCode = obj.getInt("requestCode"),
                    triggerAtMillis = triggerAtMillis,
                    prayerKey = obj.optString("prayerKey", "prayer"),
                    prayerName = obj.optString("prayerName", "الصلاة"),
                    cityName = obj.optString("cityName", ""),
                    loudMode = loudMode,
                )
            }
        } catch (_: Exception) {
        }
    }

    fun scheduleTestAlarm(
        context: Context,
        seconds: Int,
        prayerName: String,
        cityName: String,
        loudMode: Boolean,
    ) {
        val triggerAt = System.currentTimeMillis() + (seconds.coerceAtLeast(1) * 1000L)
        scheduleSingle(
            context = context,
            requestCode = TEST_REQUEST_CODE,
            triggerAtMillis = triggerAt,
            prayerKey = "test",
            prayerName = prayerName,
            cityName = cityName,
            loudMode = loudMode,
        )
    }

    fun cancelAll(context: Context) {
        cancelAllInternal(context)
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .remove(KEY_ALARMS_JSON)
            .apply()
    }

    private fun cancelAllInternal(context: Context) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        for (code in MIN_REQUEST_CODE..MAX_REQUEST_CODE) {
            val intent = Intent(context, AdhanAlarmReceiver::class.java)
            val pi = PendingIntent.getBroadcast(
                context,
                code,
                intent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
            )
            if (pi != null) {
                am.cancel(pi)
                pi.cancel()
            }
        }
    }

    private fun scheduleSingle(
        context: Context,
        requestCode: Int,
        triggerAtMillis: Long,
        prayerKey: String,
        prayerName: String,
        cityName: String,
        loudMode: Boolean,
    ) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return

        val alarmIntent = Intent(context, AdhanAlarmReceiver::class.java).apply {
            putExtra(AdhanPlayerService.EXTRA_PRAYER_KEY, prayerKey)
            putExtra(AdhanPlayerService.EXTRA_PRAYER_NAME, prayerName)
            putExtra(AdhanPlayerService.EXTRA_CITY_NAME, cityName)
            putExtra(AdhanPlayerService.EXTRA_LOUD_MODE, loudMode)
        }
        val alarmPending = PendingIntent.getBroadcast(
            context,
            requestCode,
            alarmIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val showIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("adhan_payload", "prayer_monitor_$prayerKey")
        }
        val showPending = PendingIntent.getActivity(
            context,
            requestCode,
            showIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        if (canScheduleExactAlarms(context)) {
            val info = AlarmManager.AlarmClockInfo(triggerAtMillis, showPending)
            am.setAlarmClock(info, alarmPending)
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, alarmPending)
        } else {
            am.set(AlarmManager.RTC_WAKEUP, triggerAtMillis, alarmPending)
        }
    }
}
