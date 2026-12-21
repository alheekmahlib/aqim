package com.alheekmah.alheekmahLibrary

import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.View
import android.widget.FrameLayout
import android.widget.TextView
import androidx.appcompat.app.AppCompatActivity
import com.alheekmah.aqimApp.R
import com.google.android.material.button.MaterialButton
import com.google.android.material.switchmaterial.SwitchMaterial
import es.antonborri.home_widget.HomeWidgetPlugin
import java.util.Locale

/**
 * خيارات ودجت «سجلّ الصلوات» لكل نسخة. يفتحه المشغّل عند تعديل الودجت (ضغطة مطوّلة ← تعديل)،
 * وعند إضافتها في أندرويد ١١ فأقدم. نظير «تعديل الأداة» في iOS.
 */
class PrayerLogWidgetConfigureActivity : AppCompatActivity() {

    private var widgetId = AppWidgetManager.INVALID_APPWIDGET_ID
    private lateinit var config: PrayerLogConfig
    private lateinit var size: ResolvedSize
    private lateinit var text: WidgetText

    override fun onCreate(savedInstanceState: Bundle?) {
        setTheme(R.style.WidgetConfigTheme)
        super.onCreate(savedInstanceState)
        setResult(RESULT_CANCELED)

        widgetId = intent?.extras?.getInt(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
            ?: AppWidgetManager.INVALID_APPWIDGET_ID
        if (widgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }

        val prefs = HomeWidgetPlugin.getData(this)
        text = WidgetText(this, prefs.getString("app_language", null) ?: Locale.getDefault().language)
        config = PrayerLogConfigStore.load(this, widgetId)
        size = PrayerWidget.resolveSize(this, AppWidgetManager.getInstance(this), widgetId, WidgetSize.MEDIUM)

        setContentView(R.layout.activity_prayer_log_configure)
        findViewById<View>(R.id.config_root).layoutDirection =
            if (text.isRtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR

        val heading = text["widgetLogTitle", "Prayer log"]
        findViewById<TextView>(R.id.config_title).text = heading
        title = heading

        bindSwitch(R.id.log_times, "widgetShowTimes", "Prayer times", config.showTimes) {
            config = config.copy(showTimes = it)
        }
        bindSwitch(R.id.log_week, "widgetShowWeek", "Week and streak", config.showWeek) {
            config = config.copy(showWeek = it)
        }
        bindSwitch(R.id.config_system_colors, "widgetSystemColors", "System colors", config.systemColors) {
            config = config.copy(systemColors = it)
        }
        findViewById<TextView>(R.id.config_system_colors_hint).text =
            text["widgetSystemColorsHint", "Uses your wallpaper colors instead of the app accent."]
        val hasSystemColors = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S
        listOf(R.id.config_system_colors, R.id.config_system_colors_hint).forEach {
            findViewById<View>(it).visibility = if (hasSystemColors) View.VISIBLE else View.GONE
        }

        findViewById<MaterialButton>(R.id.config_done).apply {
            this.text = this@PrayerLogWidgetConfigureActivity.text["widgetConfigDone", "Done"]
            setOnClickListener { save() }
        }
        renderPreview()
    }

    private fun bindSwitch(id: Int, key: String, fallback: String, value: Boolean, onChange: (Boolean) -> Unit) {
        findViewById<SwitchMaterial>(id).apply {
            text = this@PrayerLogWidgetConfigureActivity.text[key, fallback]
            isChecked = value
            setOnCheckedChangeListener { _, checked ->
                onChange(checked)
                renderPreview()
            }
        }
    }

    private fun renderPreview() {
        val container = findViewById<FrameLayout>(R.id.config_preview)
        container.removeAllViews()
        val views = PrayerLogWidget.buildViews(this, HomeWidgetPlugin.getData(this), config, size, interactive = false)
        val density = resources.displayMetrics.density
        val (w, h) = when (size.size) {
            WidgetSize.SMALL -> 170 to 170
            WidgetSize.MEDIUM -> 340 to 170
            WidgetSize.LARGE -> 340 to 360
        }
        try {
            val view = views.apply(applicationContext, container)
            container.addView(view, FrameLayout.LayoutParams((w * density).toInt(), (h * density).toInt()))
        } catch (_: Exception) {
            findViewById<View>(R.id.config_preview_area).visibility = View.GONE
        }
    }

    private fun save() {
        PrayerLogConfigStore.save(this, widgetId, config)
        sendBroadcast(Intent(this, PrayerLogWidget::class.java).apply {
            action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, intArrayOf(widgetId))
        })
        setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId))
        finish()
    }
}
