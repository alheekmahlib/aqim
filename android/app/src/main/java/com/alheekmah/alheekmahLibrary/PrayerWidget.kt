package com.alheekmah.alheekmahLibrary

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.Configuration
import android.os.Build
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import com.alheekmah.aqimApp.R
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import java.util.Locale

/**
 * ودجت الصلاة. الصنفان PrayerWidget (٤×٤ افتراضياً) وPrayerWidgetSmall (٢×٢) يتشاركان كل شيء،
 * ويختار المقاس من أبعاد الودجت الفعلية. نمط العرض لكل نسخة من PrayerWidgetConfigureActivity،
 * والمظهر والمحتوى المخصّص من صفحة «تخصيص الودجات» في التطبيق.
 */
open class PrayerWidget : HomeWidgetProvider() {

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_DATE_CHANGED,
            Intent.ACTION_LOCALE_CHANGED -> requestUpdate(context, this::class.java)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        appWidgetIds.forEach { updateAppWidget(context, appWidgetManager, it, widgetData) }
    }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, appWidgetId: Int, newOptions: Bundle) {
        super.onAppWidgetOptionsChanged(context, manager, appWidgetId, newOptions)
        updateAppWidget(context, manager, appWidgetId, HomeWidgetPlugin.getData(context))
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)
        WidgetConfigStore.delete(context, appWidgetIds)
        appWidgetIds.forEach { id ->
            cancelAlarm(context, id)
            cancelAlarm(context, id + REFRESH_OFFSET)
        }
    }

    protected open fun updateAppWidget(context: Context, manager: AppWidgetManager, appWidgetId: Int, prefs: SharedPreferences) {
        val size = resolveSize(context, manager, appWidgetId, defaultSize)
        val (views, schedule) = buildViews(context, prefs, WidgetConfigStore.load(context, appWidgetId), size)

        val open = Intent(Intent.ACTION_MAIN).apply {
            setClassName(context.packageName, "com.alheekmah.aqimApp.MainActivity")
            addCategory(Intent.CATEGORY_LAUNCHER)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            putExtra("widgetClicked", "PrayerWidget")
        }
        views.setOnClickPendingIntent(
            R.id.widget_root,
            PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE),
        )
        manager.updateAppWidget(appWidgetId, views)

        if (schedule != null) {
            // عند الصلاة القادمة ينتقل التمييز والعدّاد؛ والشريط والتاريخ يُحدَّثان كل ربع ساعة والجهاز مستيقظ.
            scheduleAlarm(context, appWidgetId, schedule.next.time + 1_000, wakeup = true)
            scheduleAlarm(context, appWidgetId + REFRESH_OFFSET, System.currentTimeMillis() + REFRESH_INTERVAL,
                wakeup = false, widgetId = appWidgetId)
        }
    }

    /** مقاس الودجت قبل أن يعطي المشغّل أبعادها. */
    protected open val defaultSize: WidgetSize get() = WidgetSize.LARGE

    private fun alarmIntent(context: Context, requestCode: Int, widgetId: Int): PendingIntent {
        val intent = Intent(context, this::class.java).apply {
            action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, intArrayOf(widgetId))
        }
        return PendingIntent.getBroadcast(context, requestCode, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    private fun scheduleAlarm(context: Context, requestCode: Int, at: Long, wakeup: Boolean, widgetId: Int = requestCode) {
        try {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val pending = alarmIntent(context, requestCode, widgetId)
            if (!wakeup) {
                // لا يوقظ الجهاز: يُنفَّذ حين يستيقظ، فلا يستهلك البطارية.
                am.set(AlarmManager.RTC, at, pending)
                return
            }
            // المنبّه الدقيق يحتاج SCHEDULE_EXACT_ALARM (مرفوض افتراضياً من أندرويد ١٤)؛ دونه منبّه غير دقيق.
            val canScheduleExact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || am.canScheduleExactAlarms()
            if (canScheduleExact) am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pending)
            else am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pending)
        } catch (_: Exception) {}
    }

    private fun cancelAlarm(context: Context, requestCode: Int) {
        try {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            am.cancel(alarmIntent(context, requestCode, requestCode))
        } catch (_: Exception) {}
    }

    companion object {
        private const val REFRESH_OFFSET = 500_000
        private const val REFRESH_INTERVAL = 15 * 60_000L

        /** المقاس وعرض المحتوى (dp) من أبعاد الودجت في الاتجاه الحالي. */
        fun resolveSize(context: Context, manager: AppWidgetManager, appWidgetId: Int, fallback: WidgetSize): ResolvedSize {
            val options = manager.getAppWidgetOptions(appWidgetId)
            val landscape = context.resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
            val width = options.getInt(
                if (landscape) AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH else AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH
            )
            val height = options.getInt(
                if (landscape) AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT else AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT
            )
            if (width <= 0 || height <= 0) return ResolvedSize.of(fallback)
            val size = when {
                width >= 250 && height >= 300 -> WidgetSize.LARGE
                width >= 250 && height >= 110 -> WidgetSize.MEDIUM
                else -> WidgetSize.SMALL
            }
            return ResolvedSize(size, (width - 32).coerceAtLeast(80), width, height)
        }

        /** واجهة الودجت لإعداد ومقاس معيّنين؛ تستعملها شاشة اختيار النمط للمعاينة أيضاً. */
        fun buildViews(
            context: Context,
            prefs: SharedPreferences,
            config: InstanceConfig,
            size: ResolvedSize,
        ): Pair<RemoteViews, PrayerSchedule?> {
            val lang = prefs.getString("app_language", null) ?: Locale.getDefault().language
            val text = WidgetText(context, lang)
            val palette = WidgetPalette.make(context, prefs, config)
            val schedule = PrayerSchedule.load(prefs, strings = HijriStrings(prefs, text), ramadanMode = config.ramadanMode)
            val views = if (schedule != null) {
                WidgetFont.fit(context, prefs, size) { font ->
                    WidgetRenderer(context, schedule, palette, text, WidgetContent(prefs), config, size, font)
                        .render(size.size)
                }
            } else {
                emptyState(context, text, palette)
            }
            return views to schedule
        }

        fun emptyState(context: Context, text: WidgetText, palette: WidgetPalette): RemoteViews {
            val root = RemoteViews(context.packageName, R.layout.widget_root)
            root.setInt(R.id.widget_bg, "setColorFilter", palette.now(palette.background))
            palette.applyBackground(root)
            palette.applyBackdrop(root, art = null, arcade = null)
            root.setInt(R.id.widget_root, "setLayoutDirection",
                if (text.isRtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR)
            val message = RemoteViews(context.packageName, R.layout.wp_caption_center)
            message.setTextViewText(R.id.t, text["widgetNoData", "Open the app to load prayer times"])
            message.setInt(R.id.t, "setTextColor", palette.now(palette.secondary))
            root.removeAllViews(R.id.widget_content)
            root.addView(R.id.widget_content, message)
            root.setInt(R.id.widget_content, "setGravity", android.view.Gravity.CENTER)
            return root
        }

        /** يطلب تحديث كل نسخ مزوّد الودجت. */
        fun requestUpdate(context: Context, provider: Class<*>) {
            try {
                val ids = AppWidgetManager.getInstance(context).getAppWidgetIds(ComponentName(context, provider))
                if (ids.isEmpty()) return
                context.sendBroadcast(Intent(context, provider).apply {
                    action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                })
            } catch (_: Exception) {}
        }
    }
}

/** المقاس وأبعاد الودجت الكاملة، وعرض محتواها بعد الحواف. */
data class ResolvedSize(val size: WidgetSize, val contentWidthDp: Int, val widthDp: Int, val heightDp: Int) {
    companion object {
        fun of(size: WidgetSize) = when (size) {
            WidgetSize.SMALL -> ResolvedSize(size, 138, 170, 170)
            WidgetSize.MEDIUM -> ResolvedSize(size, 300, 332, 170)
            WidgetSize.LARGE -> ResolvedSize(size, 300, 332, 378)
        }
    }
}
