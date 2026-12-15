package com.alheekmah.alheekmahLibrary

import java.time.Instant
import java.time.ZoneId

/**
 * وضع رمضان في ودجت الصلاة. نظير RamadanMode.swift، والقواعد في لوحة التصميم: صفحة «وضع رمضان».
 * من الفجر إلى المغرب يتصدّر الإفطار، ومن العشاء إلى الفجر السحور، وبين المغرب والعشاء الصلاة القادمة.
 */
enum class RamadanWindow { FAST, EVENING, NIGHT }

data class RamadanState(val window: RamadanWindow, val day: Int) {
    val isLastTen: Boolean get() = day >= 21

    companion object {
        /**
         * من مغرب آخر شعبان إلى مغرب آخر رمضان؛ ليلة العيد خارجه. بعد المغرب يُعدّ اليوم الهجري التالي،
         * فتكون «ليلة ١٢ رمضان» بعد مغرب يوم ١١.
         */
        fun at(now: Long, fajr: Long, maghrib: Long, isha: Long, adjust: Int): RamadanState? {
            val today = Instant.ofEpochMilli(now).atZone(ZoneId.systemDefault()).toLocalDate()
            if (now < maghrib) {
                val hijri = HijriDay.of(today, adjust)
                if (hijri.month != 9) return null
                return RamadanState(if (now < fajr) RamadanWindow.NIGHT else RamadanWindow.FAST, hijri.day)
            }
            val hijri = HijriDay.of(today.plusDays(1), adjust)
            if (hijri.month != 9) return null
            return RamadanState(if (now < isha) RamadanWindow.EVENING else RamadanWindow.NIGHT, hijri.day)
        }

        /** اليوم نفسه من رمضان، فيُسمّى المغرب «الإفطار» ولو أُطفئ الوضع. */
        fun isRamadanDay(now: Long, adjust: Int): Boolean {
            val today = Instant.ofEpochMilli(now).atZone(ZoneId.systemDefault()).toLocalDate()
            return HijriDay.of(today, adjust).month == 9
        }
    }
}

/** «الإفطار»: اسم المغرب في رمضان، كما في التطبيق. */
val HijriStrings.iftar: String get() = value("ramadanMaghribName", "الإفطار", "Iftar")

/** اسم المغرب في غير رمضان؛ فارغ إن لم يكتبه التطبيق بعد، فيبقى الاسم المخزَّن. */
val HijriStrings.maghrib: String? get() = value("Maghrib", "", "").ifEmpty { null }

val HijriStrings.suhoor: String get() = value("widgetSuhoor", "السحور", "Suhoor")

/** «حتى ٥:٤٥ ص». */
fun HijriStrings.until(time: String): String =
    value("widgetUntilFormat", "حتى {t}", "until {t}").replace("{t}", time)

/** «١١ رمضان» نهاراً، و«ليلة ١٢ رمضان» بعد المغرب. */
fun HijriStrings.ramadanDay(state: RamadanState): String {
    val format = if (state.window == RamadanWindow.FAST) value("widgetRamadanDayFormat", "{n} رمضان", "Ramadan {n}")
    else value("widgetRamadanNightFormat", "ليلة {n} رمضان", "Night of Ramadan {n}")
    return format.replace("{n}", number(state.day))
}
