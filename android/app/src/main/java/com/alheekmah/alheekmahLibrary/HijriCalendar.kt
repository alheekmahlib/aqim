package com.alheekmah.alheekmahLibrary

import android.content.SharedPreferences
import android.icu.text.DateFormat
import android.icu.util.Calendar
import android.icu.util.ULocale
import org.json.JSONObject
import java.time.LocalDate
import java.time.ZoneId

/**
 * التاريخ الهجري والمناسبات لودجت «التاريخ الهجري». نظير HijriCalendar.swift، والقواعد
 * في لوحة التصميم: صفحة «التاريخ الهجري» › «القواعد والتنفيذ».
 */
object HijriAdjustment {
    /** تعديل المستخدم للتاريخ في التطبيق (`adjustHijriDays`)، بالأيام. */
    /** home_widget يحفظ العدد الصغير Int والكبير Long، فيُقرأ أيّهما كان. */
    fun load(prefs: SharedPreferences): Int =
        (prefs.all["widgetHijriAdjust"] as? Number)?.toInt() ?: 0
}

/** اليوم الفعلي ظهراً بالتوقيت المحلي، فلا يقع حساب التقويم على حدّ منتصف الليل. */
private fun LocalDate.noonMillis(): Long =
    atTime(12, 0).atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()

private fun ummAlQura(date: LocalDate): Calendar =
    Calendar.getInstance(ULocale("@calendar=islamic-umalqura")).apply { timeInMillis = date.noonMillis() }

data class HijriDay(val year: Int, val month: Int, val day: Int) {
    companion object {
        /** اليوم الهجري الموافق لتاريخ فعلي، بعد تعديل المستخدم. */
        fun of(date: LocalDate, adjust: Int): HijriDay {
            val calendar = ummAlQura(date.plusDays(adjust.toLong()))
            return HijriDay(
                calendar.get(Calendar.YEAR),
                calendar.get(Calendar.MONTH) + 1,
                calendar.get(Calendar.DAY_OF_MONTH),
            )
        }
    }
}

/** من `religious_event.json` في التطبيق. التذكيرات بالصيام تبقى إشعارات ولا تُعرض هنا. */
enum class Occasion(val key: String, val ar: String, val en: String) {
    RAMADAN("ramadan", "رمضان", "Ramadan"),
    LAST_TEN("lastTen", "العشر الأواخر", "Last ten nights"),
    EID_FITR("eidFitr", "عيد الفطر", "Eid al-Fitr"),
    DHUL_HIJJAH_TEN("dhulHijjahTen", "عشر ذي الحجة", "First ten of Dhul-Hijjah"),
    ARAFAH("arafah", "يوم عرفة", "Day of Arafah"),
    EID_ADHA("eidAdha", "عيد الأضحى", "Eid al-Adha"),
    TASHREEQ("tashreeq", "أيام التشريق", "Days of Tashreeq"),
    NEW_YEAR("newYear", "رأس السنة الهجرية", "Islamic New Year"),
    ASHURA("ashura", "عاشوراء", "Ashura"),
    WHITE_DAYS("whiteDays", "أيام البيض", "White days");

    /** موسم ممتد يُعرض بـ«اليوم ٣ من ١٠»؛ غيره يوم مناسبة. */
    val isSeason: Boolean get() = this == RAMADAN || this == LAST_TEN || this == DHUL_HIJJAH_TEN

    /** طول الموسم إن كان ثابتاً، فيُرسم له شريط. آخر رمضان يُعرف بالرؤية فلا شريط له. */
    val fixedLength: Int? get() = if (this == DHUL_HIJJAH_TEN) 10 else null

    /** ترتيب اليوم داخل الموسم. */
    fun dayIndex(day: HijriDay): Int = if (this == LAST_TEN) day.day - 20 else day.day

    companion object {
        /** المناسبة التي يقع فيها اليوم؛ الأخصّ أولاً (عرفة قبل العشر، والعشر الأواخر قبل رمضان). */
        fun at(day: HijriDay, whiteDays: Boolean): Occasion? = when {
            day.month == 12 && day.day == 9 -> ARAFAH
            day.month == 12 && day.day == 10 -> EID_ADHA
            day.month == 12 && day.day in 11..13 -> TASHREEQ
            day.month == 12 && day.day in 1..8 -> DHUL_HIJJAH_TEN
            day.month == 10 && day.day in 1..3 -> EID_FITR
            day.month == 9 && day.day >= 21 -> LAST_TEN
            day.month == 9 -> RAMADAN
            day.month == 1 && day.day == 1 -> NEW_YEAR
            day.month == 1 && day.day == 10 -> ASHURA
            whiteDays && day.day in 13..15 -> WHITE_DAYS
            else -> null
        }
    }
}

class HijriState(val date: LocalDate, val adjust: Int, val whiteDays: Boolean) {
    data class Upcoming(val occasion: Occasion, val days: Int, val date: LocalDate)

    val hijri: HijriDay = HijriDay.of(date, adjust)
    val monthLength: Int = ummAlQura(date.plusDays(adjust.toLong())).getActualMaximum(Calendar.DAY_OF_MONTH)

    /** اليوم الفعلي لأول الشهر الهجري الحالي. */
    val monthStart: LocalDate = date.minusDays((hijri.day - 1).toLong())
    val current: Occasion? = Occasion.at(hijri, whiteDays)

    /**
     * أول مناسبة تبدأ بعد اليوم، متخطّيةً بقية المناسبة الجارية. أيام البيض تتكرر كل شهر،
     * فلا تأخذ مكان «القادمة»: تظهر في يومها وفي تقويم الكبيرة فقط.
     */
    val next: Upcoming? = run {
        var insideCurrent = current != null
        for (offset in 1..400) {
            val day = date.plusDays(offset.toLong())
            val occasion = Occasion.at(HijriDay.of(day, adjust), whiteDays)
            if (insideCurrent) {
                if (occasion == current) continue
                insideCurrent = false
            }
            if (occasion != null && occasion != Occasion.WHITE_DAYS) return@run Upcoming(occasion, offset, day)
        }
        null
    }

    /** اليوم الفعلي الموافق ليوم من الشهر الهجري الحالي. */
    fun gregorian(hijriDay: Int): LocalDate = monthStart.plusDays((hijriDay - 1).toLong())

    fun occasion(hijriDay: Int): Occasion? = Occasion.at(HijriDay.of(gregorian(hijriDay), adjust), whiteDays)

    /** للتنسيق بتقويم أم القرى: لحظة من اليوم المزاح بالتعديل. */
    val shiftedMillis: Long get() = date.plusDays(adjust.toLong()).noonMillis()
}

/**
 * أسماء المناسبات وعبارات الودجت بلغة التطبيق. يكتبها التطبيق بمفتاح `widgetHijriStrings`
 * (JSON) من ملفات اللغات؛ وإن غابت فمن ملف لغة التطبيق نفسه عبر [WidgetText]، ثم العربية أو الإنجليزية.
 */
class HijriStrings(prefs: SharedPreferences, private val text: WidgetText) {
    private val values: JSONObject = try {
        JSONObject(prefs.getString("widgetHijriStrings", null) ?: "{}")
    } catch (_: Exception) {
        JSONObject()
    }

    val lang: String get() = text.lang

    internal fun value(key: String, ar: String, en: String): String =
        values.optString(key, "").ifEmpty { text[key, if (lang == "ar") ar else en] }

    val today: String get() = value("widgetToday", "اليوم", "Today")
    val nextOccasion: String get() = value("widgetNextOccasion", "المناسبة القادمة", "Next occasion")

    /** «اليوم ٣ من ١٠»: ترتيب اليوم في موسم معلوم الطول. */
    fun dayOf(index: Int, total: Int): String =
        value("widgetDayOfFormat", "اليوم {n} من {of}", "Day {n} of {of}")
            .replace("{n}", number(index)).replace("{of}", number(total))

    /** «اليوم ١٢ من رمضان»: ترتيب اليوم في موسم مسمّى. */
    fun dayIn(index: Int, occasion: Occasion): String =
        value("widgetDayInFormat", "اليوم {n} من {of}", "Day {n} of {of}")
            .replace("{n}", number(index)).replace("{of}", name(occasion))

    fun dayInSeason(index: Int, occasion: Occasion): String =
        occasion.fixedLength?.let { dayOf(index, it) } ?: dayIn(index, occasion)

    fun name(occasion: Occasion): String = value("widgetOcc_${occasion.key}", occasion.ar, occasion.en)

    fun number(value: Int): String = text.digits(value.toString())

    /**
     * «غداً»، «بعد يومين»، «بعد ٣ أيام»، «بعد ٥٦ يوماً»، «بعد ١٠٠ يوم». غير العربية من ملفات لغات
     * التطبيق: العدّ يبدأ من يومين، فتكفيها صيغة جمع واحدة. لا يُستعمل RelativeDateTimeFormatter:
     * بياناته في الكردية والصومالية ناقصة.
     */
    fun relative(days: Int): String {
        if (days == 0) return today
        if (lang == "ar") {
            return when (days) {
                1 -> "غداً"
                2 -> "بعد يومين"
                else -> {
                    val rest = days % 100
                    val unit = when (rest) {
                        in 3..10 -> "أيام"
                        in 11..99 -> "يوماً"
                        else -> "يوم"
                    }
                    "بعد ${number(days)} $unit"
                }
            }
        }
        if (days == 1) return value("widgetTomorrow", "غداً", "tomorrow")
        val count = value("widgetDaysFormat", "{n} يوماً", "{n} days").replace("{n}", number(days))
        return value("widgetInFormat", "بعد %s", "in %s").replace("%s", count)
    }

    /** «رمضان بعد ٥٦ يوماً». */
    fun upcoming(next: HijriState.Upcoming): String = "${name(next.occasion)} ${relative(next.days)}"
}

// MARK: - التنسيق

private fun hijriFormat(pattern: String, lang: String) =
    android.icu.text.SimpleDateFormat(pattern, ULocale("$lang@calendar=islamic-umalqura"))

/** «رجب ١٤٤٨». */
fun formatHijriMonthYear(state: HijriState, text: WidgetText): String =
    text.digits(hijriFormat("MMMM y", text.lang).format(java.util.Date(state.shiftedMillis)))

/** «ديسمبر ٢٠٢٦ – يناير ٢٠٢٧»: الشهر الميلادي أو الشهران اللذان يقع فيهما الشهر الهجري. */
fun formatGregorianSpan(state: HijriState, text: WidgetText): String {
    val format = DateFormat.getInstanceForSkeleton("MMMMy", ULocale(text.lang))
    val first = format.format(java.util.Date(state.monthStart.noonMillis()))
    val last = format.format(java.util.Date(state.gregorian(state.monthLength).noonMillis()))
    return text.digits(if (first == last) first else "$first – $last")
}

/** «الاثنين ١٤ ديسمبر ٢٠٢٦». */
fun formatGregorianFull(date: LocalDate, text: WidgetText): String =
    text.digits(DateFormat.getInstanceForSkeleton("EEEEdMMMMy", ULocale(text.lang)).format(java.util.Date(date.noonMillis())))

fun LocalDate.widgetMillis(): Long = noonMillis()
