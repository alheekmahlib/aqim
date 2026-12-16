package com.alheekmah.alheekmahLibrary

import android.content.Context
import android.icu.util.ULocale
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * نصوص الودجت بلغة التطبيق (`app_language`)، لا لغة الجهاز: تُقرأ من ملفات ترجمة Flutter
 * نفسها في assets/locales، فلا تتكرر الترجمة في موارد أندرويد.
 */
class WidgetText(context: Context, val lang: String) {
    private val strings: JSONObject = load(context, lang) ?: load(context, "ar") ?: JSONObject()

    operator fun get(key: String, fallback: String = key): String =
        strings.optString(key, "").ifEmpty { fallback }

    val isRtl: Boolean get() = lang.lowercase(Locale.ROOT) in setOf("ar", "fa", "ur", "he", "ku")

    private val locale = Locale(lang)

    /** "٦:١٣ ص"؛ بلا «ص/م» في الخانات الضيقة. */
    fun time(millis: Long, period: Boolean = true): String =
        digits(SimpleDateFormat(if (period) "h:mm a" else "h:mm", locale).format(Date(millis)))

    fun weekday(millis: Long): String = SimpleDateFormat("EEEE", locale).format(Date(millis))

    fun gregorianDayMonth(millis: Long): String = digits(SimpleDateFormat("d MMMM", locale).format(Date(millis)))

    /** التاريخ الهجري بتقويم أم القرى، كما يحسبه iOS في formatHijriDate. */
    fun hijri(millis: Long): String {
        val format = android.icu.text.SimpleDateFormat("d MMMM y", ULocale("$lang@calendar=islamic-umalqura"))
        return digits(format.format(Date(millis)))
    }

    /** خيار «استخدام الأرقام الإنجليزية» في التطبيق، ولا يخص إلا العربية. */
    private val latinDigits: Boolean = lang == "ar" &&
        HomeWidgetPlugin.getData(context).getString("useEnglishNumbers", null) == "true"

    /** أرقام عربية في الأوقات والتاريخ للعربية والأردية والفارسية، كما في الودجت السابقة. */
    fun digits(input: String): String {
        if (latinDigits) return toLatinDigits(input)
        if (lang !in setOf("ar", "ur", "fa")) return input
        val out = StringBuilder(input.length)
        for (ch in input) out.append(if (ch in '0'..'9') '٠' + (ch - '0') else ch)
        return out.toString()
    }

    /** أرقام هندية أو فارسية ← لاتينية (قد يخرجها SimpleDateFormat للعربية). */
    private fun toLatinDigits(input: String): String {
        val out = StringBuilder(input.length)
        for (ch in input) out.append(
            when (ch) {
                in '\u0660'..'\u0669' -> '0' + (ch - '\u0660')
                in '\u06F0'..'\u06F9' -> '0' + (ch - '\u06F0')
                else -> ch
            }
        )
        return out.toString()
    }

    companion object {
        private fun load(context: Context, lang: String): JSONObject? = try {
            context.assets.open("flutter_assets/assets/locales/$lang.json").bufferedReader().use {
                JSONObject(it.readText())
            }
        } catch (_: Exception) {
            null
        }
    }
}
