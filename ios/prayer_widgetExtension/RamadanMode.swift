//
//  RamadanMode.swift
//  prayer_widgetExtension
//
//  وضع رمضان في ودجت أوقات الصلاة: يتبدّل وحده في رمضان ثم يعود. القواعد في لوحة التصميم:
//  صفحة «وضع رمضان» › «القواعد والتنفيذ».
//

import Foundation

/// أين نحن من يوم رمضان. نهاراً الإفطار، وبين المغرب والعشاء الصلاة القادمة كالعادة،
/// ومن العشاء إلى الفجر السحور.
struct RamadanState: Equatable {
    enum Window: Equatable {
        case fast, evening, night
    }

    let window: Window
    /// يوم الصيام المعروض: يوم اليوم نهاراً، ويوم الغد بعد المغرب لأن الليلة تسبق نهارها.
    let day: Int

    var isLastTen: Bool { day >= 21 }

    /// من عشاء آخر يوم في شعبان إلى مغرب آخر يوم من رمضان؛ فليلة العيد بلا سحور.
    /// `fajr` و`maghrib` و`isha` أوقات يوم `now`.
    static func at(now: Date, fajr: Date, maghrib: Date, isha: Date, adjust: Int,
                   calendar: Calendar = .current) -> RamadanState? {
        if now < maghrib {
            let today = HijriDay(now, adjust: adjust)
            guard today.month == 9 else { return nil }
            return RamadanState(window: now < fajr ? .night : .fast, day: today.day)
        }
        guard let next = calendar.date(byAdding: .day, value: 1, to: now) else { return nil }
        let tomorrow = HijriDay(next, adjust: adjust)
        guard tomorrow.month == 9 else { return nil }
        return RamadanState(window: now < isha ? .evening : .night, day: tomorrow.day)
    }
}

// MARK: - النصوص

/// من `widgetHijriStrings`؛ يكتبها `HijriWidgetService` من ملفات لغات التطبيق.
extension HijriStrings {
    /// «الإفطار»: اسم المغرب في رمضان، كما في التطبيق.
    var iftar: String { value("ramadanMaghribName", ar: "الإفطار", en: "Iftar") }

    /// اسم المغرب في غير رمضان. فارغ إن لم يكتبه التطبيق بعد، فيبقى الاسم المخزَّن.
    var maghrib: String? { value("Maghrib", ar: "", en: "").nilIfEmpty }

    var suhoor: String { value("widgetSuhoor", ar: "السحور", en: "Suhoor") }

    /// «حتى ٥:٤٥ ص».
    func until(_ time: String) -> String {
        value("widgetUntilFormat", ar: "حتى {t}", en: "until {t}").replacingOccurrences(of: "{t}", with: time)
    }

    /// «١١ رمضان» نهاراً، و«ليلة ١٢ رمضان» بعد المغرب.
    func ramadanDay(_ state: RamadanState) -> String {
        let format = state.window == .fast
            ? value("widgetRamadanDayFormat", ar: "{n} رمضان", en: "Ramadan {n}")
            : value("widgetRamadanNightFormat", ar: "ليلة {n} رمضان", en: "Night of Ramadan {n}")
        return format.replacingOccurrences(of: "{n}", with: number(state.day))
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
