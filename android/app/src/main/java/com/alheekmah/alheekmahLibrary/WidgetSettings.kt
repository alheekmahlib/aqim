package com.alheekmah.alheekmahLibrary

import android.app.WallpaperColors
import android.app.WallpaperManager
import android.content.Context
import android.content.SharedPreferences
import android.content.res.Configuration
import android.graphics.Color
import android.os.Build

/** نمط العرض لكل ودجت. نظير `PrayerWidgetStyle` في AppIntent.swift. */
enum class WidgetStyle { STANDARD, FAJR, MINIMAL, COUNTDOWN, CUSTOM }

/** إعداد نسخة الودجت، يُختار من PrayerWidgetConfigureActivity ويُحفظ بمعرّفها. */
data class InstanceConfig(
    val style: WidgetStyle = WidgetStyle.STANDARD,
    val showCountdown: Boolean = true,
    val showHijri: Boolean = true,
    val showExtraTimes: Boolean = true,
    /** ألوان النظام (Material You) بدل لون التمييز، في أندرويد ١٢ فأحدث. */
    val systemColors: Boolean = false,
    /** وضع رمضان: الإفطار والسحور مكان الصلاة القادمة في رمضان. نظير `ramadanMode` في AppIntent.swift. */
    val ramadanMode: Boolean = true,
)

object WidgetConfigStore {
    private const val FILE = "aqim_prayer_widget_config"

    private fun prefs(context: Context) = context.getSharedPreferences(FILE, Context.MODE_PRIVATE)

    fun load(context: Context, id: Int): InstanceConfig {
        val p = prefs(context)
        val default = InstanceConfig()
        return InstanceConfig(
            style = p.getString("style_$id", null)
                ?.let { name -> WidgetStyle.values().firstOrNull { it.name == name } } ?: default.style,
            showCountdown = p.getBoolean("countdown_$id", default.showCountdown),
            showHijri = p.getBoolean("hijri_$id", default.showHijri),
            showExtraTimes = p.getBoolean("extra_$id", default.showExtraTimes),
            systemColors = p.getBoolean("system_colors_$id", default.systemColors),
            ramadanMode = p.getBoolean("ramadan_$id", default.ramadanMode),
        )
    }

    fun save(context: Context, id: Int, config: InstanceConfig) {
        prefs(context).edit()
            .putString("style_$id", config.style.name)
            .putBoolean("countdown_$id", config.showCountdown)
            .putBoolean("hijri_$id", config.showHijri)
            .putBoolean("extra_$id", config.showExtraTimes)
            .putBoolean("system_colors_$id", config.systemColors)
            .putBoolean("ramadan_$id", config.ramadanMode)
            .apply()
    }

    fun delete(context: Context, ids: IntArray) {
        val editor = prefs(context).edit()
        for (id in ids) {
            listOf("style_", "countdown_", "hijri_", "extra_", "system_colors_", "ramadan_").forEach { editor.remove("$it$id") }
        }
        editor.apply()
    }
}

// MARK: - المحتوى المخصّص (عقد مع WidgetContent.swift وwidget_content_service.dart)

enum class WidgetSize(val key: String) { SMALL("small"), MEDIUM("medium"), LARGE("large") }

enum class MainElement(val key: String) { NEXT("next"), COUNTDOWN("countdown"), HIJRI("hijri") }

enum class ContentItem(val key: String) {
    COUNTDOWN("countdown"), PROGRESS("progress"), HIJRI("hijri"), DATE("date"), SUNRISE("sunrise"),
    MIDNIGHT("midnight"), LAST_THIRD("lastThird"), IQAMA("iqama"), CITY("city"), PRAYERS("prayers");

    /** يأخذ عرض الودجت كاملاً في المتوسطة بدل عمود الأسطر. */
    val isBlock: Boolean get() = this == PROGRESS || this == PRAYERS
}

data class ContentLayout(val main: MainElement, val items: List<ContentItem>) {
    companion object {
        fun fallback(size: WidgetSize) = when (size) {
            WidgetSize.SMALL -> ContentLayout(MainElement.NEXT, listOf(ContentItem.COUNTDOWN, ContentItem.PROGRESS))
            WidgetSize.MEDIUM -> ContentLayout(
                MainElement.NEXT, listOf(ContentItem.COUNTDOWN, ContentItem.PROGRESS, ContentItem.PRAYERS)
            )
            WidgetSize.LARGE -> ContentLayout(
                MainElement.NEXT,
                listOf(ContentItem.COUNTDOWN, ContentItem.PROGRESS, ContentItem.HIJRI, ContentItem.PRAYERS, ContentItem.LAST_THIRD),
            )
        }

        /** "main:item,item"؛ يُسقط المجهول والمكرر وما يكرر العنصر البارز، والصلوات في الصغيرة. */
        fun parse(raw: String?, size: WidgetSize): ContentLayout {
            if (raw.isNullOrEmpty()) return fallback(size)
            val parts = raw.split(":", limit = 2)
            val main = MainElement.values().firstOrNull { it.key == parts[0] } ?: return fallback(size)
            val items = mutableListOf<ContentItem>()
            parts.getOrNull(1)?.split(",")?.forEach { key ->
                val item = ContentItem.values().firstOrNull { it.key == key } ?: return@forEach
                when {
                    item in items -> {}
                    item == ContentItem.COUNTDOWN && main == MainElement.COUNTDOWN -> {}
                    item == ContentItem.HIJRI && main == MainElement.HIJRI -> {}
                    item == ContentItem.PRAYERS && size == WidgetSize.SMALL -> {}
                    else -> items += item
                }
            }
            return ContentLayout(main, items)
        }
    }
}

class WidgetContent(prefs: SharedPreferences) {
    val small = ContentLayout.parse(prefs.getString("widgetLayout_small", null), WidgetSize.SMALL)
    val medium = ContentLayout.parse(prefs.getString("widgetLayout_medium", null), WidgetSize.MEDIUM)
    val large = ContentLayout.parse(prefs.getString("widgetLayout_large", null), WidgetSize.LARGE)
    val city: String = prefs.getString("widgetCity", null).orEmpty()
    val iqamaLabel: String = prefs.getString("widgetIqamaLabel", null).orEmpty()
    val iqamaOffsets: List<Int> = prefs.getString("widgetIqamaOffsets", null)
        ?.split(",")?.mapNotNull { it.trim().toIntOrNull() }?.takeIf { it.size == 5 }
        ?: listOf(25, 15, 15, 10, 15)

    fun layout(size: WidgetSize) = when (size) {
        WidgetSize.SMALL -> small
        WidgetSize.MEDIUM -> medium
        WidgetSize.LARGE -> large
    }
}

// MARK: - الألوان (نظير WidgetPalette في WidgetTheme.swift)

/**
 * نمط أرضية الودجت (مفتاح `widgetBackground`، أندرويد وحده): صلبة، وزجاجية
 * (أرضية نصف شفافة بلمعة وحافة فاتحة)، وشفافة تماماً. القيمة القديمة
 * `clear` كانت أرضية بشفافية ٦٠٪، فتُقرأ زجاجيةً.
 */
enum class BackgroundStyle(val alpha: Float) {
    SOLID(1f), GLASS(0.42f), TRANSPARENT(0f);

    companion object {
        fun parse(raw: String?): BackgroundStyle = when (raw) {
            "glass", "clear" -> GLASS
            "transparent" -> TRANSPARENT
            else -> SOLID
        }
    }
}

/** لون بنسختين: نهارية وليلية. في المظهر الثابت تتساويان. */
data class Tone(val day: Int, val night: Int) {
    constructor(color: Int) : this(color, color)

    fun withAlpha(alpha: Float) = Tone(applyAlpha(day, alpha), applyAlpha(night, alpha))

    private fun applyAlpha(color: Int, alpha: Float) =
        Color.argb((Color.alpha(color) * alpha).toInt(), Color.red(color), Color.green(color), Color.blue(color))
}

class WidgetPalette(
    /** حسب الجهاز: يبدّل المشغّل اللونين بنفسه عند تغيّر الوضع الليلي (أندرويد ١٢ فأحدث). */
    val followsSystem: Boolean,
    /** الوضع الحالي، للرسم في الصور ولما قبل أندرويد ١٢. */
    val isDarkNow: Boolean,
    val background: Tone,
    val primary: Tone,
    val secondary: Tone,
    val tertiary: Tone,
    val accent: Tone,
    val backgroundStyle: BackgroundStyle,
    /** موجود في التصميم الأندلسي وحده (مفتاح `widgetDesign`). */
    val andalus: AndalusTones? = null,
) {
    /** تعبئة تحتها نص، ولون ذلك النص. */
    val solid: Tone get() = andalus?.solid ?: accent
    val onSolid: Tone get() = andalus?.onSolid ?: background
    /** تعبئة الشرائط والمقاطع. */
    val bar: Tone get() = andalus?.coral ?: accent

    /** أي خلفية غير الصلبة: لون النص يتبع ورق الجدران لا المظهر. */
    val clearBackground: Boolean get() = backgroundStyle != BackgroundStyle.SOLID

    /** شفافية الأرضية (0..255) حسب نمط الخلفية. */
    val backgroundAlpha: Int get() = (backgroundStyle.alpha * 255).toInt()

    /** يطبّق شفافية الأرضية وطبقة الزجاج على جذر widget_root. */
    fun applyBackground(root: android.widget.RemoteViews) {
        root.setInt(com.alheekmah.aqimApp.R.id.widget_bg, "setImageAlpha", backgroundAlpha)
        root.setViewVisibility(
            com.alheekmah.aqimApp.R.id.widget_glass,
            if (backgroundStyle == BackgroundStyle.GLASS) android.view.View.VISIBLE else android.view.View.GONE
        )
    }

    /**
     * تدرّج التصميم الأندلسي فوق الأرضية الصلبة، ومعه البائكة إن أُعطيت أبعاد الودجت في [arcade].
     * المشغّل يعيد تطبيق الواجهة على القائمة، فيُخفيان صراحةً في غيره.
     */
    fun applyBackdrop(root: android.widget.RemoteViews, art: AndalusArt?, arcade: ResolvedSize?) {
        val sky = com.alheekmah.aqimApp.R.id.widget_sky
        val row = com.alheekmah.aqimApp.R.id.widget_arcade
        val tones = andalus?.takeIf { !clearBackground }
        root.setViewVisibility(sky, if (tones != null) android.view.View.VISIBLE else android.view.View.GONE)
        root.setViewVisibility(row, android.view.View.GONE)
        if (tones == null) return
        if (followsSystem && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            root.setColorInt(sky, "setColorFilter", tones.sky.day, tones.sky.night)
        } else {
            root.setInt(sky, "setColorFilter", now(tones.sky))
        }
        if (arcade != null) art?.arcade(root, row, arcade.widthDp, arcade.heightDp)
    }

    val track: Tone get() = primary.withAlpha(0.14f)

    fun now(tone: Tone) = if (isDarkNow) tone.night else tone.day

    companion object {
        private val dark = listOf(0xFF001A23, 0xFFF2F5F1, 0xFFA9BDB5, 0xFF7F9690).map { it.toInt() }
        private val light = listOf(0xFFF4F6F2, 0xFF0B1F24, 0xFF4A5F62, 0xFF5F716D).map { it.toInt() }

        private fun accentHex(name: String?, isDark: Boolean): Int = when (name) {
            "sand" -> if (isDark) 0xFFD8C08A else 0xFF7A5A12
            "sky" -> if (isDark) 0xFF9DBFE0 else 0xFF2D5E8E
            "rose" -> if (isDark) 0xFFE3A9A0 else 0xFF9A3F36
            else -> if (isDark) 0xFF9CC5A1 else 0xFF2F6B4F
        }.toInt()


        /** هل ورق الجدران فاتح يناسبه نص داكن؟ لا يحتاج إذناً؛ ويعدّه داكناً إن تعذّرت معرفته. */
        private fun wallpaperIsLight(context: Context): Boolean = try {
            val colors = WallpaperManager.getInstance(context).getWallpaperColors(WallpaperManager.FLAG_SYSTEM)
            when {
                colors == null -> false
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.S ->
                    colors.colorHints and WallpaperColors.HINT_SUPPORTS_DARK_TEXT != 0
                else -> colors.primaryColor.luminance() > 0.5f
            }
        } catch (_: Exception) {
            false
        }

        fun make(context: Context, prefs: SharedPreferences, config: InstanceConfig): WidgetPalette {
            val theme = prefs.getString("widgetTheme", "system")
            val systemIsDark = (context.resources.configuration.uiMode and
                Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
            val backgroundStyle = BackgroundStyle.parse(prefs.getString("widgetBackground", null))
            val clear = backgroundStyle != BackgroundStyle.SOLID
            // على الخلفية الشفافة يظهر ورق الجدران من خلفها، فلون النص يتبعه لا المظهر:
            // نص داكن على ورق فاتح، ونص فاتح على ورق داكن.
            val followsSystem = !clear && theme != "dark" && theme != "light"
            val isDarkNow = when {
                clear -> !wallpaperIsLight(context)
                theme == "dark" -> true
                theme == "light" -> false
                else -> systemIsDark
            }

            val isAndalus = prefs.getString("widgetDesign", null) == "andalus"
            fun both(day: Int, night: Int): Tone = when {
                followsSystem -> Tone(day, night)
                isDarkNow -> Tone(night)
                else -> Tone(day)
            }

            val lights = if (isAndalus) AndalusTones.light else light
            val darks = if (isAndalus) AndalusTones.dark else dark
            fun pick(index: Int): Tone = both(lights[index], darks[index])
            var andalus = if (isAndalus) AndalusTones.make(::both) else null

            var background = pick(0)
            var primary = pick(1)
            var secondary = pick(2)
            var tertiary = pick(3)
            val accentName = prefs.getString("widgetAccent", "sage")
            var accent = when {
                isAndalus -> pick(4)
                followsSystem -> Tone(accentHex(accentName, false), accentHex(accentName, true))
                else -> Tone(accentHex(accentName, isDarkNow))
            }

            if (config.systemColors && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                fun sys(day: Int, night: Int): Tone = both(context.getColor(day), context.getColor(night))
                background = sys(android.R.color.system_neutral1_50, android.R.color.system_neutral1_900)
                primary = sys(android.R.color.system_neutral1_900, android.R.color.system_neutral1_50)
                secondary = sys(android.R.color.system_neutral2_700, android.R.color.system_neutral2_200)
                tertiary = sys(android.R.color.system_neutral2_500, android.R.color.system_neutral2_400)
                accent = sys(android.R.color.system_accent1_600, android.R.color.system_accent1_200)
                if (isAndalus) andalus = AndalusTones(
                    coral = accent,
                    coralStone = sys(android.R.color.system_accent1_200, android.R.color.system_accent1_600),
                    solid = accent, onSolid = background,
                    stone = sys(android.R.color.system_neutral2_100, android.R.color.system_neutral2_700),
                    ring = sys(android.R.color.system_neutral1_10, android.R.color.system_neutral2_800),
                    door = sys(android.R.color.system_neutral1_0, android.R.color.system_neutral1_800),
                    capital = sys(android.R.color.system_neutral2_200, android.R.color.system_neutral2_600),
                    sky = sys(android.R.color.system_accent1_100, android.R.color.system_accent1_800),
                    arcade = sys(android.R.color.system_neutral2_100, android.R.color.system_neutral2_800),
                )
            }
            return WidgetPalette(followsSystem, isDarkNow, background, primary, secondary, tertiary, accent, backgroundStyle,
                andalus)
        }
    }
}
