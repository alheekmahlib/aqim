package com.alheekmah.alheekmahLibrary

import android.content.SharedPreferences
import org.json.JSONObject
import java.time.Instant
import java.time.ZoneId
import java.util.Calendar

/** الأوقات الستة بالترتيب. نظير `PrayerKind` في PrayerSchedule.swift. */
enum class PrayerKind(val isPrayer: Boolean, val nameKey: String, val icon: Int) {
    FAJR(true, "fajr_name", com.alheekmah.aqimApp.R.drawable.ic_w_fajr),
    SUNRISE(false, "shuroq_name", com.alheekmah.aqimApp.R.drawable.ic_w_sunrise),
    DHUHR(true, "dhuhr_name", com.alheekmah.aqimApp.R.drawable.ic_w_sun),
    ASR(true, "asr_name", com.alheekmah.aqimApp.R.drawable.ic_w_sun_low),
    MAGHRIB(true, "maghrib_name", com.alheekmah.aqimApp.R.drawable.ic_w_sunset),
    ISHA(true, "isha_name", com.alheekmah.aqimApp.R.drawable.ic_w_moon_stars),
}

data class ScheduleItem(val kind: PrayerKind, val name: String, val time: Long)

data class NightItem(val name: String, val time: Long)

/**
 * أوقات اليوم من المفتاح الشهري `monthly_prayer_times_${year}_$month` (عقد مشترك مع Dart وiOS):
 * لكل يوم "fajr|sunrise|dhuhr|asr|maghrib|isha|midnight|lastThird" بصيغة HH:mm.
 */
class PrayerSchedule private constructor(
    val now: Long,
    /** الأوقات الستة لليوم، والشروق منها. */
    val items: List<ScheduleItem>,
    val midnight: NightItem?,
    val lastThird: NightItem?,
    private val tomorrowFajr: Long,
    private val yesterdayIsha: Long,
    /** حالة رمضان إن كان الوضع مفعّلاً في هذه النسخة، وإلا null. */
    val ramadan: RamadanState?,
    private val strings: HijriStrings?,
    /** تعديل المستخدم للتاريخ الهجري (`widgetHijriAdjust`). */
    private val hijriAdjust: Int,
) {
    /** لحظة تُنسَّق هجرياً لتعطي تاريخ اليوم بعد تعديل المستخدم، كما في iOS. */
    val hijriMillis: Long
        get() = Instant.ofEpochMilli(now).atZone(ZoneId.systemDefault()).toLocalDate()
            .plusDays(hijriAdjust.toLong()).widgetMillis()

    val prayers: List<ScheduleItem> get() = items.filter { it.kind.isPrayer }

    val fajr: ScheduleItem get() = items[0]
    val sunrise: ScheduleItem get() = items[1]

    /** الصلاة القادمة؛ وقتها غداً إن كانت فجر الغد. */
    val next: ScheduleItem =
        prayers.firstOrNull { it.time > now } ?: fajr.copy(time = tomorrowFajr)

    /** بداية الفترة الحالية (وقت الصلاة السابقة). */
    val intervalStart: Long =
        prayers.lastOrNull { it.time <= now }?.time ?: yesterdayIsha

    /**
     * الموعد الأبرز في الودجت: الصلاة القادمة، أو الإفطار نهار رمضان، أو السحور (حتى الفجر) ليلاً.
     * [next] يبقى الصلاة القادمة فعلاً، لتمييز الخانات والإقامة.
     */
    val headline: ScheduleItem = when (ramadan?.window) {
        RamadanWindow.FAST -> items[4]
        RamadanWindow.NIGHT -> ScheduleItem(PrayerKind.FAJR, strings?.suhoor ?: next.name, next.time)
        else -> next
    }

    /** بداية فترة الشريط: الفجر للصيام، وإلا الصلاة السابقة. */
    private val headlineStart: Long =
        if (ramadan?.window == RamadanWindow.FAST) fajr.time else intervalStart

    fun isNext(item: ScheduleItem) = item.kind == next.kind

    fun isPassed(item: ScheduleItem) = !isNext(item) && item.time <= now

    val progress: Float
        get() {
            val total = headline.time - headlineStart
            if (total <= 0) return 0f
            return ((now - headlineStart).toFloat() / total).coerceIn(0f, 1f)
        }

    /** اسم الصلاة السابقة، طرف الشريط الأول. */
    val previousName: String
        get() {
            if (ramadan?.window == RamadanWindow.FAST) return fajr.name
            val list = prayers
            val index = list.indexOfFirst { it.kind == next.kind }
            if (index < 0) return ""
            return list[(index + list.size - 1) % list.size].name
        }

    /** وقت الموعد الأبرز نصّاً: «٥:٤٤ م»، و«حتى ٥:٤٥ ص» للسحور. */
    fun headlineTime(text: WidgetText): String {
        val time = text.time(headline.time)
        val s = strings
        return if (ramadan?.window == RamadanWindow.NIGHT && s != null) s.until(time) else time
    }

    /** «١١ رمضان» أو «ليلة ١٢ رمضان» مكان «القادمة». */
    val ramadanLabel: String? get() = ramadan?.let { strings?.ramadanDay(it) }

    /** «العشر الأواخر» من ليلة ٢١. */
    val lastTenLabel: String? get() = if (ramadan?.isLastTen == true) strings?.name(Occasion.LAST_TEN) else null

    val nextFajrTime: Long get() = if (fajr.time > now) fajr.time else tomorrowFajr

    /** تقدّم الليل من المغرب إلى الفجر؛ صفر في النهار. */
    val nightProgress: Float
        get() {
            val maghrib = items[4].time
            val (start, end) = when {
                now >= maghrib -> maghrib to tomorrowFajr
                now < fajr.time -> (maghrib - DAY) to fajr.time
                else -> return 0f
            }
            val total = end - start
            if (total <= 0) return 0f
            return ((now - start).toFloat() / total).coerceIn(0f, 1f)
        }

    /** بدأ الثلث الأخير الليلةَ ولم يطلع الفجر بعد. */
    val isInLastThird: Boolean
        get() {
            val start = lastThird?.time ?: return false
            // الثلث الأخير بعد منتصف الليل عادةً؛ وإن جاء قبله (صيف العروض العليا) فهو يمتد إلى فجر الغد.
            return if (start <= fajr.time) now >= start && now < fajr.time
            else now >= start || now < fajr.time
        }

    /** وقت إقامة الصلاة القادمة من إزاحات الإقامة (فجر، ظهر، عصر، مغرب، عشاء). */
    fun iqamaTime(offsets: List<Int>): Long? {
        val index = prayers.indexOfFirst { it.kind == next.kind }
        val minutes = offsets.getOrNull(index) ?: return null
        return next.time + minutes * 60_000L
    }

    companion object {
        private const val DAY = 86_400_000L

        /**
         * [strings] يفعّل أسماء رمضان (الإفطار والسحور)؛ و[ramadanMode] إعداد النسخة لوضع رمضان.
         * ودجت سجل الصلوات لا تمرّرهما فتبقى الأسماء كما هي.
         */
        fun load(
            prefs: SharedPreferences,
            now: Long = System.currentTimeMillis(),
            strings: HijriStrings? = null,
            ramadanMode: Boolean = false,
        ): PrayerSchedule? {
            val today = Calendar.getInstance().apply { timeInMillis = now }
            val parts = dayParts(prefs, today) ?: return null
            val adjust = HijriAdjustment.load(prefs)
            val isRamadanDay = strings != null && RamadanState.isRamadanDay(now, adjust)
            val names = PrayerKind.values().map {
                when {
                    it == PrayerKind.MAGHRIB && strings != null ->
                        if (isRamadanDay) strings.iftar
                        else strings.maghrib ?: prefs.getString(it.nameKey, null) ?: defaultName(it)
                    else -> prefs.getString(it.nameKey, null) ?: defaultName(it)
                }
            }
            val items = PrayerKind.values().mapIndexed { i, kind ->
                ScheduleItem(kind, names[i], at(today, parts[i]))
            }
            val tomorrow = (today.clone() as Calendar).apply { add(Calendar.DAY_OF_MONTH, 1) }
            val yesterday = (today.clone() as Calendar).apply { add(Calendar.DAY_OF_MONTH, -1) }
            val tomorrowFajr = dayParts(prefs, tomorrow)?.let { at(tomorrow, it[0]) } ?: (items[0].time + DAY)
            val yesterdayIsha = dayParts(prefs, yesterday)?.let { at(yesterday, it[5]) } ?: (items[5].time - DAY)
            return PrayerSchedule(
                now = now,
                items = items,
                midnight = NightItem(
                    prefs.getString("muntasaf_allayl_name", null) ?: "منتصف الليل", at(today, parts[6])
                ),
                lastThird = NightItem(
                    prefs.getString("althuluth_alakhir_name", null) ?: "الثلث الأخير", at(today, parts[7])
                ),
                tomorrowFajr = tomorrowFajr,
                yesterdayIsha = yesterdayIsha,
                ramadan = if (strings != null && ramadanMode)
                    RamadanState.at(now, items[0].time, items[4].time, items[5].time, adjust) else null,
                strings = strings,
                hijriAdjust = adjust,
            )
        }

        private fun dayParts(prefs: SharedPreferences, day: Calendar): List<String>? {
            val year = day.get(Calendar.YEAR)
            val month = day.get(Calendar.MONTH) + 1
            return try {
                val raw = prefs.getString("monthly_prayer_times_${year}_$month", null)
                    ?: prefs.getString("monthly_prayer_times", null) ?: return null
                val json = JSONObject(raw)
                if (json.getInt("year") != year || json.getInt("month") != month) return null
                val parts = json.getJSONObject("days").optString("${day.get(Calendar.DAY_OF_MONTH)}", "").split("|")
                parts.takeIf { it.size == 8 }
            } catch (_: Exception) {
                null
            }
        }

        private fun at(day: Calendar, hhmm: String): Long {
            val (h, m) = hhmm.split(":").map { it.trim().toInt() }
            return (day.clone() as Calendar).apply {
                set(Calendar.HOUR_OF_DAY, h)
                set(Calendar.MINUTE, m)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }.timeInMillis
        }

        private fun defaultName(kind: PrayerKind) = when (kind) {
            PrayerKind.FAJR -> "الفجر"
            PrayerKind.SUNRISE -> "الشروق"
            PrayerKind.DHUHR -> "الظهر"
            PrayerKind.ASR -> "العصر"
            PrayerKind.MAGHRIB -> "المغرب"
            PrayerKind.ISHA -> "العشاء"
        }
    }
}
