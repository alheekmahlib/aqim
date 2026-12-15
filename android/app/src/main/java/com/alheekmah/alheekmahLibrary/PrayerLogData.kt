package com.alheekmah.alheekmahLibrary

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONObject
import java.time.LocalDate

/**
 * نسخة الودجت من سجلّ الصلوات؛ نظير `PrayerLogStore` في PrayerLogStore.swift.
 * يكتبها التطبيق (`PrayerLogWidgetService` في Dart) بمفتاح `widgetPrayerLog`، وتعدّلها لمسة الودجت
 * دون فتح التطبيق، ثم يدمجها التطبيق عند عودته: لكل يوم الأحدث ختماً.
 *
 * {"v":1,"days":{"2026-12-14":3},"stamps":{"2026-12-14":1797311400000},"streak":{"until":"2026-12-13","days":3}}
 *
 * البتّات كما في `PrayerLog`: الفجر ١، الظهر ٢، العصر ٤، المغرب ٨، العشاء ١٦.
 */
class PrayerLogStore private constructor(
    private val days: MutableMap<String, Int>,
    private val stamps: MutableMap<String, Long>,
    /** الأيام المكتملة المتتالية حتى هذا اليوم (أمسِ عند آخر مزامنة)، شاملةً له. */
    private val streakUntil: String?,
    private val streakDays: Int,
) {
    fun mask(date: LocalDate) = days[key(date)] ?: 0

    fun isDone(date: LocalDate, prayer: Int) = mask(date) and (1 shl prayer) != 0

    fun count(date: LocalDate) = Integer.bitCount(mask(date))

    fun isComplete(date: LocalDate) = mask(date) == FULL_MASK

    fun toggle(prayer: Int, day: String, now: Long, today: LocalDate) {
        if (prayer !in 0 until PRAYER_COUNT) return
        val updated = (days[day] ?: 0) xor (1 shl prayer)
        if (updated == 0) days.remove(day) else days[day] = updated
        // الختم يبقى ولو صار اليوم فارغاً: الإلغاء تعديل يجب أن يفوز في الدمج.
        stamps[day] = now
        val oldest = key(today.minusDays(KEEP_DAYS.toLong()))
        days.keys.removeAll { it < oldest }
        stamps.keys.removeAll { it < oldest }
    }

    /** الأيام المكتملة المتتالية حتى [today]؛ اليوم يُحسب إن اكتمل ولا يقطع السلسلة إن لم يكتمل. */
    fun streak(today: LocalDate): Int {
        var cursor = if (isComplete(today)) today else today.minusDays(1)
        var total = 0
        repeat(KEEP_DAYS + 1) {
            if (key(cursor) == streakUntil) return total + streakDays
            if (!isComplete(cursor)) return total
            total++
            cursor = cursor.minusDays(1)
        }
        return total
    }

    /** يُكتب فوراً (commit): قد يقرؤه التطبيق في اللحظة نفسها. */
    fun save(prefs: SharedPreferences) {
        val root = JSONObject()
            .put("v", 1)
            .put("days", JSONObject(days as Map<*, *>))
            .put("stamps", JSONObject(stamps as Map<*, *>))
        if (streakUntil != null) root.put("streak", JSONObject().put("until", streakUntil).put("days", streakDays))
        prefs.edit().putString(KEY, root.toString()).commit()
    }

    companion object {
        const val KEY = "widgetPrayerLog"
        const val PRAYER_COUNT = 5
        const val FULL_MASK = (1 shl PRAYER_COUNT) - 1
        /** ما تحتفظ به الودجت من الأيام؛ والتطبيق يحتفظ بالسجلّ كاملاً. */
        const val KEEP_DAYS = 10

        /** «2026-12-14» بالمنطقة الزمنية للجهاز، كـ `PrayerLog.key`. */
        fun key(date: LocalDate): String = date.toString()

        fun load(prefs: SharedPreferences): PrayerLogStore {
            val empty = PrayerLogStore(mutableMapOf(), mutableMapOf(), null, 0)
            return try {
                val root = JSONObject(prefs.getString(KEY, null) ?: return empty)
                if (root.optInt("v") != 1) return empty
                val days = mutableMapOf<String, Int>()
                root.optJSONObject("days")?.let { json ->
                    json.keys().forEach { days[it] = json.optInt(it) and FULL_MASK }
                }
                val stamps = mutableMapOf<String, Long>()
                root.optJSONObject("stamps")?.let { json ->
                    json.keys().forEach { stamps[it] = json.optDouble(it).toLong() }
                }
                val streak = root.optJSONObject("streak")
                PrayerLogStore(days, stamps, streak?.optString("until")?.ifEmpty { null }, streak?.optInt("days") ?: 0)
            } catch (_: Exception) {
                empty
            }
        }
    }
}

/** خيارات نسخة ودجت «سجلّ الصلوات»؛ نظير `PrayerLogConfigurationIntent` في iOS. */
data class PrayerLogConfig(
    val showTimes: Boolean = true,
    /** الأسبوع والسلسلة في الكبيرة. */
    val showWeek: Boolean = true,
    val systemColors: Boolean = false,
)

object PrayerLogConfigStore {
    private const val FILE = "aqim_prayer_log_widget_config"
    private val keys = listOf("times_", "week_", "system_colors_")

    private fun prefs(context: Context) = context.getSharedPreferences(FILE, Context.MODE_PRIVATE)

    fun load(context: Context, id: Int): PrayerLogConfig {
        val p = prefs(context)
        val d = PrayerLogConfig()
        return PrayerLogConfig(
            showTimes = p.getBoolean("times_$id", d.showTimes),
            showWeek = p.getBoolean("week_$id", d.showWeek),
            systemColors = p.getBoolean("system_colors_$id", d.systemColors),
        )
    }

    fun save(context: Context, id: Int, config: PrayerLogConfig) {
        prefs(context).edit()
            .putBoolean("times_$id", config.showTimes)
            .putBoolean("week_$id", config.showWeek)
            .putBoolean("system_colors_$id", config.systemColors)
            .apply()
    }

    fun delete(context: Context, ids: IntArray) {
        val editor = prefs(context).edit()
        ids.forEach { id -> keys.forEach { editor.remove("$it$id") } }
        editor.apply()
    }
}

/** نصوص الودجت من ملفات ترجمة التطبيق، بالمفاتيح نفسها التي يكتبها التطبيق لـ iOS. */
class PrayerLogStrings(private val text: WidgetText) {
    val title get() = text["dashboardPanel_prayer_log", "My prayers today"]
    val complete get() = text["widgetLogComplete", "All prayers done"]
    val next get() = text["widgetLogNext", "Next"]
    val thisWeek get() = text["dashboardThisWeek", "This week"]
    val prayed get() = text["dashboardPrayed", "Prayed"]
    val notYet get() = text["dashboardNotYet", "Not yet"]
    val now get() = text["dashboardPrayerNow", "Now"]
    val notLogged get() = text["dashboardNotLogged", "Not logged"]

    fun number(value: Int) = text.digits(value.toString())

    private val countFormat get() = text["widgetLogCount", "{n} of {of}"]

    /** «٢ من ٥». */
    fun count(done: Int) = countFormat
        .replace("{n}", number(done))
        .replace("{of}", number(PrayerLogStore.PRAYER_COUNT))

    /** ما يحيط بالعدد في «{n} من {of}»، ليُكتب العدد كبيراً وحده. */
    val countParts: Pair<String, String>
        get() {
            val parts = countFormat.replace("{of}", number(PrayerLogStore.PRAYER_COUNT)).split("{n}")
            if (parts.size != 2) return "" to "/ ${number(PrayerLogStore.PRAYER_COUNT)}"
            return parts[0].trim() to parts[1].trim()
        }

    /** «صلّيت العصر». */
    fun prayedButton(prayer: String) = text["widgetLogPrayedButton", "Prayed {prayer}"].replace("{prayer}", prayer)

    /** «أيام مكتملة على التوالي: ٣». */
    fun streak(days: Int) = text["widgetLogStreak", "Complete days in a row: {n}"].replace("{n}", number(days))

    /** «٤ على التوالي». */
    fun streakShort(days: Int) = text["widgetLogStreakShort", "{n} in a row"].replace("{n}", number(days))
}

/** حالة خانة الصلاة، كما في بطاقة «صلواتي اليوم». */
enum class SlotState { DONE, CURRENT, MISSED, LOCKED }

/** ما تعرضه الودجت الآن؛ نظير `PrayerLogModel` في PrayerLogWidget.swift. */
class PrayerLogModel(
    val now: Long,
    val today: LocalDate,
    /** الصلوات الخمس بلا الشروق، بترتيب البتّات. */
    val prayers: List<ScheduleItem>,
    val store: PrayerLogStore,
    val strings: PrayerLogStrings,
    val text: WidgetText,
    val config: PrayerLogConfig,
) {
    val day = PrayerLogStore.key(today)

    /** آخر صلاة دخل وقتها اليوم؛ لا شيء قبل الفجر. */
    private val currentIndex: Int? = prayers.indexOfLast { it.time <= now }.takeIf { it >= 0 }

    val count get() = store.count(today)
    val isComplete get() = store.isComplete(today)
    val streak get() = store.streak(today)
    val countText get() = strings.count(count)

    fun state(index: Int): SlotState = when {
        store.isDone(today, index) -> SlotState.DONE
        prayers[index].time > now -> SlotState.LOCKED
        index == currentIndex -> SlotState.CURRENT
        else -> SlotState.MISSED
    }

    fun stateText(index: Int) = when (state(index)) {
        SlotState.DONE -> strings.prayed
        SlotState.CURRENT -> strings.now
        SlotState.MISSED -> strings.notLogged
        SlotState.LOCKED -> strings.notYet
    }

    fun time(index: Int, period: Boolean) = text.time(prayers[index].time, period)

    fun description(index: Int) = "${prayers[index].name} ${time(index, true)}، ${stateText(index)}"

    /** زرّ الصغيرة: الصلاة الحاضرة إن لم تُسجَّل. */
    val smallTarget: Int? get() = currentIndex?.takeIf { state(it) == SlotState.CURRENT }

    /** أقرب صلاة لم يدخل وقتها اليوم. */
    val nextIndex: Int? get() = prayers.indexOfFirst { it.time > now }.takeIf { it >= 0 }

    /** آخر سبعة أيام، واليوم آخرها. */
    val week: List<LocalDate> get() = (6 downTo 0).map { today.minusDays(it.toLong()) }
}
