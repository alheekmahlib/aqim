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
import com.alheekmah.aqimApp.R
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import java.time.LocalDate
import java.time.ZoneId
import java.util.Locale

/**
 * ودجت «سجلّ الصلوات»: يسجّل المستخدم الصلاة بلمسة بعد أدائها دون فتح التطبيق.
 * نظير PrayerLogWidget.swift؛ واللمسة هنا بثّ إلى المزوّد نفسه بدل AppIntent، ولا يعمل Flutter.
 * مقاس واحد يتغيّر شكله بأبعاده: ٢×٢ و٤×٢ و٤×٤.
 */
class PrayerLogWidget : HomeWidgetProvider() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_TOGGLE) {
            toggle(context, intent)
            return
        }
        super.onReceive(context, intent)
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_DATE_CHANGED,
            Intent.ACTION_LOCALE_CHANGED -> PrayerWidget.requestUpdate(context, PrayerLogWidget::class.java)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        appWidgetIds.forEach { update(context, appWidgetManager, it, widgetData) }
        scheduleRefresh(context, widgetData)
    }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, appWidgetId: Int, newOptions: Bundle) {
        super.onAppWidgetOptionsChanged(context, manager, appWidgetId, newOptions)
        update(context, manager, appWidgetId, HomeWidgetPlugin.getData(context))
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)
        PrayerLogConfigStore.delete(context, appWidgetIds)
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        try {
            (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(refreshIntent(context))
        } catch (_: Exception) {}
    }

    /** يقلب الصلاة في السجلّ المشترك ثم يعيد رسم كل النسخ فوراً. */
    private fun toggle(context: Context, intent: Intent) {
        val prayer = intent.getIntExtra(EXTRA_PRAYER, -1)
        val day = intent.getStringExtra(EXTRA_DAY) ?: return
        val today = LocalDate.now()
        // ودجت لم تُرسم بعد منتصف الليل لا تسجّل في يوم مضى.
        if (day == PrayerLogStore.key(today)) {
            val prefs = HomeWidgetPlugin.getData(context)
            val store = PrayerLogStore.load(prefs)
            store.toggle(prayer, day, System.currentTimeMillis(), today)
            store.save(prefs)
        }
        updateAll(context)
    }

    private fun update(context: Context, manager: AppWidgetManager, id: Int, prefs: SharedPreferences) {
        val size = PrayerWidget.resolveSize(context, manager, id, WidgetSize.MEDIUM)
        val views = buildViews(context, prefs, PrayerLogConfigStore.load(context, id), size, interactive = true)
        views.setOnClickPendingIntent(R.id.widget_root, openApp(context))
        manager.updateAppWidget(id, views)
    }

    private fun updateAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val prefs = HomeWidgetPlugin.getData(context)
        manager.getAppWidgetIds(ComponentName(context, PrayerLogWidget::class.java))
            .forEach { update(context, manager, it, prefs) }
    }

    companion object {
        const val ACTION_TOGGLE = "com.alheekmah.aqimApp.PRAYER_LOG_TOGGLE"
        private const val EXTRA_PRAYER = "prayer"
        private const val EXTRA_DAY = "day"
        private const val REFRESH_REQUEST = 710_001
        private const val OPEN_REQUEST = 710_002
        private const val TOGGLE_REQUEST = 710_100

        /** واجهة الودجت لإعداد ومقاس معيّنين؛ وشاشة الخيارات تستعملها للمعاينة بلا لمس. */
        fun buildViews(
            context: Context,
            prefs: SharedPreferences,
            config: PrayerLogConfig,
            size: ResolvedSize,
            interactive: Boolean,
        ): RemoteViews {
            val lang = prefs.getString("app_language", null) ?: Locale.getDefault().language
            val text = WidgetText(context, lang)
            val palette = WidgetPalette.make(context, prefs, InstanceConfig(systemColors = config.systemColors))
            val now = System.currentTimeMillis()
            // The Hijri strings name Maghrib by the date («الإفطار» on Ramadan days, as on iOS)
            // instead of whatever name the app last saved.
            val schedule = PrayerSchedule.load(prefs, now, strings = HijriStrings(prefs, text))
                ?: return PrayerWidget.emptyState(context, text, palette)
            val model = PrayerLogModel(
                now = now,
                today = LocalDate.now(),
                prayers = schedule.prayers,
                store = PrayerLogStore.load(prefs),
                strings = PrayerLogStrings(text),
                text = text,
                config = config,
            )
            val toggle: ((Int) -> PendingIntent)? = if (interactive) { index -> toggleIntent(context, model.day, index) } else null
            return WidgetFont.fit(context, prefs, size) { font ->
                PrayerLogRenderer(context, model, palette, toggle, font, size).render(size.size)
            }
        }

        /** لمسة صلاة: بثّ صريح إلى المزوّد، رمز طلب لكل صلاة كي لا تتشارك الإضافات. */
        private fun toggleIntent(context: Context, day: String, prayer: Int): PendingIntent {
            val intent = Intent(context, PrayerLogWidget::class.java).apply {
                action = ACTION_TOGGLE
                putExtra(EXTRA_DAY, day)
                putExtra(EXTRA_PRAYER, prayer)
            }
            return PendingIntent.getBroadcast(context, TOGGLE_REQUEST + prayer, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }

        /** يفتح بطاقة «صلواتي اليوم» في التطبيق. */
        private fun openApp(context: Context): PendingIntent {
            val intent = Intent(HomeWidgetLaunchIntent.HOME_WIDGET_LAUNCH_ACTION, Uri.parse("aqim://prayer-log?homeWidget")).apply {
                setClassName(context.packageName, "com.alheekmah.aqimApp.MainActivity")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            return PendingIntent.getActivity(context, OPEN_REQUEST, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }

        private fun refreshIntent(context: Context): PendingIntent {
            val ids = AppWidgetManager.getInstance(context).getAppWidgetIds(ComponentName(context, PrayerLogWidget::class.java))
            val intent = Intent(context, PrayerLogWidget::class.java).apply {
                action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
            }
            return PendingIntent.getBroadcast(context, REFRESH_REQUEST, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }

        /**
         * يعيد الرسم عند أقرب أذان باقٍ اليوم لتنفتح صلاته، وإلا بعد منتصف الليل ليبدأ يوم جديد.
         * لا يوقظ الجهاز: يُنفَّذ حين يستيقظ، وهو وقت النظر إلى الشاشة.
         */
        private fun scheduleRefresh(context: Context, prefs: SharedPreferences) {
            try {
                val now = System.currentTimeMillis()
                val midnight = LocalDate.now().plusDays(1).atStartOfDay(ZoneId.systemDefault()).toInstant().toEpochMilli() + 5_000
                val nextPrayer = PrayerSchedule.load(prefs, now)?.prayers?.firstOrNull { it.time > now }?.time?.plus(1_000)
                val at = nextPrayer?.coerceAtMost(midnight) ?: midnight
                val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
                am.setWindow(AlarmManager.RTC, at, 60_000L, refreshIntent(context))
            } catch (_: Exception) {}
        }
    }
}
