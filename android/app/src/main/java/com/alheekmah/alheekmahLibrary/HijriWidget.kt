package com.alheekmah.alheekmahLibrary

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Bundle
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import java.time.LocalDate
import java.time.ZoneId
import java.util.Locale

/** إعداد نسخة ودجت «التاريخ الهجري»؛ نظير `HijriConfigurationIntent` في iOS. */
data class HijriConfig(
    val showOccasion: Boolean = true,
    val showGregorian: Boolean = true,
    val showWhiteDays: Boolean = false,
    /** ألوان النظام (Material You) بدل لون التمييز، في أندرويد ١٢ فأحدث. */
    val systemColors: Boolean = false,
)

object HijriConfigStore {
    private const val FILE = "aqim_hijri_widget_config"
    private val keys = listOf("occasion_", "gregorian_", "white_", "system_colors_")

    private fun prefs(context: Context) = context.getSharedPreferences(FILE, Context.MODE_PRIVATE)

    fun load(context: Context, id: Int): HijriConfig {
        val p = prefs(context)
        val d = HijriConfig()
        return HijriConfig(
            showOccasion = p.getBoolean("occasion_$id", d.showOccasion),
            showGregorian = p.getBoolean("gregorian_$id", d.showGregorian),
            showWhiteDays = p.getBoolean("white_$id", d.showWhiteDays),
            systemColors = p.getBoolean("system_colors_$id", d.systemColors),
        )
    }

    fun save(context: Context, id: Int, config: HijriConfig) {
        prefs(context).edit()
            .putBoolean("occasion_$id", config.showOccasion)
            .putBoolean("gregorian_$id", config.showGregorian)
            .putBoolean("white_$id", config.showWhiteDays)
            .putBoolean("system_colors_$id", config.systemColors)
            .apply()
    }

    fun delete(context: Context, ids: IntArray) {
        val editor = prefs(context).edit()
        ids.forEach { id -> keys.forEach { editor.remove("$it$id") } }
        editor.apply()
    }
}

/**
 * ودجت «التاريخ الهجري»: التاريخ اليوم والمناسبة القادمة. تحسب التاريخ بنفسها فلا تتجمّد
 * والتطبيق مغلق، وتتجدّد عند منتصف الليل. نظير HijriWidget.swift.
 */
class HijriWidget : HomeWidgetProvider() {

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_DATE_CHANGED,
            Intent.ACTION_LOCALE_CHANGED -> PrayerWidget.requestUpdate(context, HijriWidget::class.java)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        appWidgetIds.forEach { update(context, appWidgetManager, it, widgetData) }
        scheduleMidnight(context)
    }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, appWidgetId: Int, newOptions: Bundle) {
        super.onAppWidgetOptionsChanged(context, manager, appWidgetId, newOptions)
        update(context, manager, appWidgetId, HomeWidgetPlugin.getData(context))
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)
        HijriConfigStore.delete(context, appWidgetIds)
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        try {
            (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(midnightIntent(context))
        } catch (_: Exception) {}
    }

    private fun update(context: Context, manager: AppWidgetManager, id: Int, prefs: SharedPreferences) {
        val size = PrayerWidget.resolveSize(context, manager, id, WidgetSize.SMALL)
        val views = buildViews(context, prefs, HijriConfigStore.load(context, id), size)
        views.setOnClickPendingIntent(com.alheekmah.aqimApp.R.id.widget_root, openCalendar(context))
        manager.updateAppWidget(id, views)
    }

    companion object {
        private const val MIDNIGHT_REQUEST = 700_001
        private const val OPEN_REQUEST = 700_002

        fun buildViews(context: Context, prefs: SharedPreferences, config: HijriConfig, size: ResolvedSize): RemoteViews {
            val lang = prefs.getString("app_language", null) ?: Locale.getDefault().language
            val text = WidgetText(context, lang)
            val state = HijriState(LocalDate.now(), HijriAdjustment.load(prefs), config.showWhiteDays)
            val palette = WidgetPalette.make(context, prefs, InstanceConfig(systemColors = config.systemColors))
            val strings = HijriStrings(prefs, text)
            return WidgetFont.fit(context, prefs, size) { font ->
                HijriRenderer(context, state, strings, text, palette, config, font, size).render(size.size)
            }
        }

        /** يفتح تقويم المناسبات في التطبيق؛ يصل إلى Flutter عبر HomeWidget.widgetClicked. */
        private fun openCalendar(context: Context): PendingIntent {
            val intent = Intent(HomeWidgetLaunchIntent.HOME_WIDGET_LAUNCH_ACTION, Uri.parse("aqim://hijri?homeWidget")).apply {
                setClassName(context.packageName, "com.alheekmah.aqimApp.MainActivity")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            return PendingIntent.getActivity(context, OPEN_REQUEST, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }

        private fun midnightIntent(context: Context): PendingIntent {
            val ids = AppWidgetManager.getInstance(context).getAppWidgetIds(ComponentName(context, HijriWidget::class.java))
            val intent = Intent(context, HijriWidget::class.java).apply {
                action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
            }
            return PendingIntent.getBroadcast(context, MIDNIGHT_REQUEST, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }

        /**
         * يجدّد الودجت بعد منتصف الليل. لا يوقظ الجهاز: يُنفَّذ حين يستيقظ، والنافذة تمنع
         * النظام من تأخيره ساعات كما يفعل بالمنبّه غير الدقيق البعيد.
         */
        private fun scheduleMidnight(context: Context) {
            try {
                val at = LocalDate.now().plusDays(1).atStartOfDay(ZoneId.systemDefault()).toInstant().toEpochMilli() + 5_000
                val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
                am.setWindow(AlarmManager.RTC, at, 10 * 60_000L, midnightIntent(context))
            } catch (_: Exception) {}
        }
    }
}
