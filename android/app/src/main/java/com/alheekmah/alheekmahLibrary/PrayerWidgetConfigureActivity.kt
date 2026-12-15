package com.alheekmah.alheekmahLibrary

import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.RadioGroup
import android.widget.TextView
import androidx.appcompat.app.AppCompatActivity
import com.alheekmah.aqimApp.R
import com.google.android.material.button.MaterialButton
import com.google.android.material.radiobutton.MaterialRadioButton
import com.google.android.material.switchmaterial.SwitchMaterial
import es.antonborri.home_widget.HomeWidgetPlugin
import java.util.Locale

/**
 * اختيار نمط ودجت الصلاة لكل نسخة. يفتحه المشغّل عند تعديل الودجت (ضغطة مطوّلة ← تعديل)،
 * وعند إضافتها في أندرويد ١١ فأقدم. نظير AppIntent في iOS.
 */
class PrayerWidgetConfigureActivity : AppCompatActivity() {

    private var widgetId = AppWidgetManager.INVALID_APPWIDGET_ID
    private lateinit var config: InstanceConfig
    private lateinit var size: ResolvedSize
    private lateinit var text: WidgetText

    private val styles = listOf(
        WidgetStyle.STANDARD to ("widgetStyle_standard" to "Standard"),
        WidgetStyle.FAJR to ("widgetStyle_fajr" to "Fajr"),
        WidgetStyle.MINIMAL to ("widgetStyle_minimal" to "Minimal"),
        WidgetStyle.COUNTDOWN to ("widgetStyle_countdown" to "Large countdown"),
        WidgetStyle.CUSTOM to ("widgetStyle_custom" to "Custom"),
    )

    override fun onCreate(savedInstanceState: Bundle?) {
        setTheme(R.style.WidgetConfigTheme)
        super.onCreate(savedInstanceState)
        // إن خرج المستخدم دون «تم» في أندرويد ١١ فأقدم لا تُضاف الودجت.
        setResult(RESULT_CANCELED)

        widgetId = intent?.extras?.getInt(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
            ?: AppWidgetManager.INVALID_APPWIDGET_ID
        if (widgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }

        val prefs = HomeWidgetPlugin.getData(this)
        text = WidgetText(this, prefs.getString("app_language", null) ?: Locale.getDefault().language)
        config = WidgetConfigStore.load(this, widgetId)
        val manager = AppWidgetManager.getInstance(this)
        val isSmallProvider = manager.getAppWidgetInfo(widgetId)?.provider?.className
            ?.endsWith(PrayerWidgetSmall::class.java.simpleName) == true
        size = PrayerWidget.resolveSize(this, manager, widgetId,
            if (isSmallProvider) WidgetSize.SMALL else WidgetSize.LARGE)

        setContentView(R.layout.activity_widget_configure)
        findViewById<View>(R.id.config_root).layoutDirection =
            if (text.isRtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR

        findViewById<TextView>(R.id.config_title).text = text["widgetConfigTitle", "Prayer widget"]
        title = text["widgetConfigTitle", "Prayer widget"]
        findViewById<TextView>(R.id.config_style_title).text = text["widgetStyleTitle", "Style"]
        findViewById<TextView>(R.id.config_custom_note).text =
            text["widgetCustomStyleNote", "Choose what it shows from the app: Settings, then Customize widgets."]

        val group = findViewById<RadioGroup>(R.id.config_styles)
        styles.forEachIndexed { index, (style, label) ->
            group.addView(MaterialRadioButton(this).apply {
                id = View.generateViewId()
                tag = style
                this.text = this@PrayerWidgetConfigureActivity.text[label.first, label.second]
                textAlignment = View.TEXT_ALIGNMENT_VIEW_START
                minHeight = (48 * resources.displayMetrics.density).toInt()
                isChecked = style == config.style
            }, index, ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
        }
        group.setOnCheckedChangeListener { g, checkedId ->
            val style = g.findViewById<View>(checkedId)?.tag as? WidgetStyle ?: return@setOnCheckedChangeListener
            config = config.copy(style = style)
            refresh()
        }

        bindSwitch(R.id.config_countdown, "widgetShowCountdown", "Countdown", config.showCountdown) {
            config = config.copy(showCountdown = it)
        }
        bindSwitch(R.id.config_hijri, "widgetShowHijri", "Hijri date", config.showHijri) {
            config = config.copy(showHijri = it)
        }
        bindSwitch(R.id.config_extra, "widgetShowExtraTimes", "Sunrise and night times", config.showExtraTimes) {
            config = config.copy(showExtraTimes = it)
        }
        bindSwitch(R.id.config_ramadan, "widgetRamadanMode", "Ramadan mode", config.ramadanMode) {
            config = config.copy(ramadanMode = it)
        }
        bindSwitch(R.id.config_system_colors, "widgetSystemColors", "System colors", config.systemColors) {
            config = config.copy(systemColors = it)
        }
        findViewById<TextView>(R.id.config_system_colors_hint).text =
            text["widgetSystemColorsHint", "Uses your wallpaper colors instead of the app accent."]

        findViewById<MaterialButton>(R.id.config_done).apply {
            this.text = this@PrayerWidgetConfigureActivity.text["widgetConfigDone", "Done"]
            setOnClickListener { save() }
        }
        refresh()
    }

    private fun bindSwitch(id: Int, key: String, fallback: String, value: Boolean, onChange: (Boolean) -> Unit) {
        findViewById<SwitchMaterial>(id).apply {
            text = this@PrayerWidgetConfigureActivity.text[key, fallback]
            isChecked = value
            setOnCheckedChangeListener { _, checked ->
                onChange(checked)
                refresh()
            }
        }
    }

    /** يُظهر من الخيارات ما يغيّر شيئاً في هذا المقاس والنمط، ويعيد رسم المعاينة. */
    private fun refresh() {
        val style = config.style
        val isLarge = size.size == WidgetSize.LARGE
        val hasCountdownOption = when (size.size) {
            WidgetSize.SMALL -> style == WidgetStyle.STANDARD || style == WidgetStyle.FAJR
            WidgetSize.MEDIUM -> style == WidgetStyle.STANDARD || style == WidgetStyle.FAJR
            WidgetSize.LARGE -> style != WidgetStyle.CUSTOM
        }
        visible(R.id.config_custom_note, style == WidgetStyle.CUSTOM)
        visible(R.id.config_countdown, hasCountdownOption)
        visible(R.id.config_hijri, isLarge && style != WidgetStyle.CUSTOM)
        visible(R.id.config_extra, isLarge && style != WidgetStyle.CUSTOM)
        val hasSystemColors = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S
        visible(R.id.config_system_colors, hasSystemColors)
        visible(R.id.config_system_colors_hint, hasSystemColors)
        renderPreview()
    }

    private fun visible(id: Int, show: Boolean) {
        findViewById<View>(id).visibility = if (show) View.VISIBLE else View.GONE
    }

    private fun renderPreview() {
        val container = findViewById<FrameLayout>(R.id.config_preview)
        container.removeAllViews()
        val (views, _) = PrayerWidget.buildViews(this, HomeWidgetPlugin.getData(this), config, size)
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
        WidgetConfigStore.save(this, widgetId, config)
        val manager = AppWidgetManager.getInstance(this)
        val provider = manager.getAppWidgetInfo(widgetId)?.provider
        val update = Intent(AppWidgetManager.ACTION_APPWIDGET_UPDATE).apply {
            component = provider
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, intArrayOf(widgetId))
        }
        sendBroadcast(update)
        setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId))
        finish()
    }
}
