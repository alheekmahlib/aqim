package com.alheekmah.aqimApp

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.util.Log
import org.json.JSONObject

/** إنذار أذان واحد كما وصل من Dart. */
data class AdhanAlarmData(
    val id: Int,
    val triggerAtMillis: Long,
    val filePath: String?,
    val notifId: Int?,
    val notifTitle: String?,
    val notifText: String?,
    val stopActionLabel: String?
) {
    fun toJson(): String = JSONObject()
        .put("id", id)
        .put("triggerAt", triggerAtMillis)
        .put("filePath", filePath)
        .put("notifId", notifId)
        .put("title", notifTitle)
        .put("text", notifText)
        .put("stop", stopActionLabel)
        .toString()

    companion object {
        fun fromJson(raw: String): AdhanAlarmData {
            val json = JSONObject(raw)
            fun text(key: String) = if (json.isNull(key)) null else json.getString(key)
            return AdhanAlarmData(
                id = json.getInt("id"),
                triggerAtMillis = json.getLong("triggerAt"),
                filePath = text("filePath"),
                notifId = if (json.isNull("notifId")) null else json.getInt("notifId"),
                notifTitle = text("title"),
                notifText = text("text"),
                stopActionLabel = text("stop")
            )
        }
    }
}

/**
 * منبّهات تشغيل الأذان. تُحفظ نسخة منها لأن أندرويد يمسح المنبّهات عند
 * إعادة التشغيل، ويُسقط الدقيقة منها عند سحب إذنها.
 */
object AdhanAlarms {
    private const val TAG = "AdhanAlarms"
    private const val ACTION_ALARM = "com.alheekmah.aqimApp.ADAN_ALARM"
    private const val PREFS = "adhan_alarms"

    private fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun alarmManager(context: Context): AlarmManager =
        context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    fun canScheduleExact(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            alarmManager(context).canScheduleExactAlarms()

    fun schedule(context: Context, alarms: List<AdhanAlarmData>) {
        val editor = prefs(context).edit()
        try {
            for (alarm in alarms) {
                arm(context, alarm)
                editor.putString(alarm.id.toString(), alarm.toJson())
            }
        } finally {
            editor.apply()
        }
    }

    fun cancel(context: Context, ids: List<Int>) {
        val manager = alarmManager(context)
        val editor = prefs(context).edit()
        for (id in ids) {
            // filterEquals يتجاهل الإضافات؛ نفس المعرف يلغي الإنذار نفسه.
            manager.cancel(pendingIntent(context, id, null))
            editor.remove(id.toString())
        }
        editor.apply()
    }

    /** يعيد تسليح المحفوظ القادم ويحذف ما فات وقته. */
    fun rearm(context: Context) {
        val now = System.currentTimeMillis()
        val editor = prefs(context).edit()
        for ((key, raw) in prefs(context).all) {
            try {
                val alarm = AdhanAlarmData.fromJson(raw as String)
                if (alarm.triggerAtMillis > now) arm(context, alarm) else editor.remove(key)
            } catch (e: Exception) {
                Log.w(TAG, "Failed re-arming adhan alarm $key", e)
            }
        }
        editor.apply()
    }

    private fun arm(context: Context, alarm: AdhanAlarmData) {
        val manager = alarmManager(context)
        val pending = pendingIntent(context, alarm.id, alarm)
        val at = alarm.triggerAtMillis
        if (canScheduleExact(context)) {
            try {
                manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pending)
                return
            } catch (e: SecurityException) {
                // سُحب الإذن بين الفحص والجدولة؛ تراجع لجدولة مرنة.
                Log.w(TAG, "Exact alarm denied", e)
            }
        }
        manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pending)
    }

    private fun pendingIntent(context: Context, id: Int, alarm: AdhanAlarmData?): PendingIntent {
        val intent = Intent(context, AdhanAlarmReceiver::class.java)
            .setAction(ACTION_ALARM)
            .putExtra(AdhanPlaybackService.EXTRA_FILE_PATH, alarm?.filePath)
            .putExtra(AdhanPlaybackService.EXTRA_NOTIF_TITLE, alarm?.notifTitle)
            .putExtra(AdhanPlaybackService.EXTRA_NOTIF_TEXT, alarm?.notifText)
            .putExtra(AdhanPlaybackService.EXTRA_STOP_ACTION_LABEL, alarm?.stopActionLabel)
        alarm?.notifId?.let { intent.putExtra(AdhanPlaybackService.EXTRA_NOTIF_ID, it) }
        return PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
    }
}
