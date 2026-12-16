//
//  HijriCalendar.swift
//  prayer_widgetExtension
//
//  حساب التاريخ الهجري والمناسبات لودجت «التاريخ الهجري»، وتعديل المستخدم
//  للتاريخ الذي يسري على كل الودجات. القواعد في لوحة التصميم:
//  صفحة «التاريخ الهجري» › «القواعد والتنفيذ».
//

import Foundation

let widgetAppGroupId = "group.alheekmah.aqimApp.prayerWidget"

#if !os(macOS)
/// مخزن الودجات المشترك مع التطبيق. ودجت macOS تعرّفه في
/// macos/prayer_widget/WidgetSharedDefaults.swift لتقرأ ملف الحمولة المشترك أولاً.
func sharedWidgetDefaults() -> UserDefaults? { UserDefaults(suiteName: widgetAppGroupId) }
#endif

// MARK: - تعديل التاريخ

/// تعديل المستخدم للتاريخ الهجري في التطبيق، بالأيام. يكتبه التطبيق بمفتاح
/// `widgetHijriAdjust` من `adjustHijriDays`، فيوافق التاريخ في الودجت ما في التطبيق.
enum HijriAdjustment {
    static func load(from defaults: UserDefaults? = sharedWidgetDefaults()) -> Int {
        defaults?.integer(forKey: "widgetHijriAdjust") ?? 0
    }

    /// اليوم الذي يُقرأ منه التاريخ الهجري: التاريخ الفعلي مزاحاً بالتعديل.
    static func shifted(_ date: Date, by days: Int = load()) -> Date {
        days == 0 ? date : Calendar.current.date(byAdding: .day, value: days, to: date) ?? date
    }
}

let hijriCalendar = Calendar(identifier: .islamicUmmAlQura)

struct HijriDay: Equatable {
    let year: Int
    let month: Int
    let day: Int

    /// اليوم الهجري الموافق لتاريخ فعلي، بعد تعديل المستخدم.
    init(_ date: Date, adjust: Int) {
        let parts = hijriCalendar.dateComponents([.year, .month, .day], from: HijriAdjustment.shifted(date, by: adjust))
        year = parts.year ?? 1448
        month = parts.month ?? 1
        day = parts.day ?? 1
    }
}

// MARK: - المناسبات

/// من `religious_event.json` في التطبيق. التذكيرات بالصيام تبقى إشعارات ولا تُعرض هنا.
enum Occasion: String, CaseIterable {
    case ramadan, lastTen, eidFitr, dhulHijjahTen, arafah, eidAdha, tashreeq, newYear, ashura, whiteDays

    /// موسم ممتد يُعرض بـ«اليوم ٣ من ١٠»؛ غيره يوم مناسبة.
    var isSeason: Bool { self == .ramadan || self == .lastTen || self == .dhulHijjahTen }

    /// طول الموسم إن كان ثابتاً، فيُرسم له شريط. آخر رمضان يُعرف بالرؤية فلا شريط له.
    var fixedLength: Int? { self == .dhulHijjahTen ? 10 : nil }

    /// ترتيب اليوم داخل الموسم.
    func dayIndex(_ day: HijriDay) -> Int {
        self == .lastTen ? day.day - 20 : day.day
    }

    /// المناسبة التي يقع فيها اليوم؛ الأخصّ أولاً (عرفة قبل العشر، والعشر الأواخر قبل رمضان).
    static func at(_ day: HijriDay, whiteDays: Bool) -> Occasion? {
        switch (day.month, day.day) {
        case (12, 9): return .arafah
        case (12, 10): return .eidAdha
        case (12, 11...13): return .tashreeq
        case (12, 1...8): return .dhulHijjahTen
        case (10, 1...3): return .eidFitr
        case (9, 21...): return .lastTen
        case (9, _): return .ramadan
        case (1, 1): return .newYear
        case (1, 10): return .ashura
        default: break
        }
        return whiteDays && (13...15).contains(day.day) ? .whiteDays : nil
    }
}

// MARK: - حالة اليوم

struct HijriState {
    struct Upcoming {
        let occasion: Occasion
        let days: Int
        let date: Date
    }

    /// بداية اليوم الفعلي.
    let date: Date
    let hijri: HijriDay
    let monthLength: Int
    /// اليوم الفعلي لأول الشهر الهجري الحالي.
    let monthStart: Date
    let current: Occasion?
    let next: Upcoming?
    let adjust: Int
    let whiteDays: Bool

    init(date: Date, adjust: Int, whiteDays: Bool) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: date)
        self.date = today
        self.adjust = adjust
        self.whiteDays = whiteDays
        hijri = HijriDay(today, adjust: adjust)
        monthLength = hijriCalendar.range(of: .day, in: .month,
                                          for: HijriAdjustment.shifted(today, by: adjust))?.count ?? 30
        monthStart = calendar.date(byAdding: .day, value: 1 - hijri.day, to: today) ?? today
        current = Occasion.at(hijri, whiteDays: whiteDays)

        // أول مناسبة تبدأ بعد اليوم، متخطّيةً بقية المناسبة الجارية. أيام البيض تتكرر كل شهر،
        // فلا تأخذ مكان «القادمة»: تظهر في يومها وفي تقويم الكبيرة فقط.
        var upcoming: Upcoming?
        var insideCurrent = current != nil
        for offset in 1...400 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { break }
            let occasion = Occasion.at(HijriDay(day, adjust: adjust), whiteDays: whiteDays)
            if insideCurrent {
                if occasion == current { continue }
                insideCurrent = false
            }
            if let occasion, occasion != .whiteDays {
                upcoming = Upcoming(occasion: occasion, days: offset, date: day)
                break
            }
        }
        next = upcoming
    }

    /// اليوم الفعلي الموافق ليوم من الشهر الهجري الحالي.
    func gregorian(forHijriDay day: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: day - 1, to: monthStart) ?? monthStart
    }

    func occasion(onHijriDay day: Int) -> Occasion? {
        Occasion.at(HijriDay(gregorian(forHijriDay: day), adjust: adjust), whiteDays: whiteDays)
    }
}

// MARK: - النصوص

/// أسماء المناسبات وعبارات الودجت بلغة التطبيق. يكتبها التطبيق بمفتاح `widgetHijriStrings`
/// (JSON) من ملفات اللغات؛ وإن غابت فالعربية أو الإنجليزية.
struct HijriStrings {
    private let values: [String: String]
    let lang: String

    static func load(from defaults: UserDefaults?, lang: String) -> HijriStrings {
        var values: [String: String] = [:]
        if let json = defaults?.string(forKey: "widgetHijriStrings"),
           let data = json.data(using: .utf8),
           let decoded = try? JSONSerialization.jsonObject(with: data) as? [String: String] {
            values = decoded
        }
        return HijriStrings(values: values, lang: lang)
    }

    func value(_ key: String, ar: String, en: String) -> String {
        if let text = values[key], !text.isEmpty { return text }
        return lang == "ar" ? ar : en
    }

    var today: String { value("widgetToday", ar: "اليوم", en: "Today") }
    var nextOccasion: String { value("widgetNextOccasion", ar: "المناسبة القادمة", en: "Next occasion") }

    /// «اليوم ٣ من ١٠»: ترتيب اليوم في موسم معلوم الطول.
    func dayOf(_ index: Int, total: Int) -> String {
        value("widgetDayOfFormat", ar: "اليوم {n} من {of}", en: "Day {n} of {of}")
            .replacingOccurrences(of: "{n}", with: number(index))
            .replacingOccurrences(of: "{of}", with: number(total))
    }

    /// «اليوم ١٢ من رمضان»: ترتيب اليوم في موسم مسمّى.
    func dayIn(_ index: Int, _ occasion: Occasion) -> String {
        value("widgetDayInFormat", ar: "اليوم {n} من {of}", en: "Day {n} of {of}")
            .replacingOccurrences(of: "{n}", with: number(index))
            .replacingOccurrences(of: "{of}", with: name(occasion))
    }

    /// ترتيب اليوم في الموسم، بالعدد إن كان طوله ثابتاً وإلا باسمه.
    func dayInSeason(_ index: Int, _ occasion: Occasion) -> String {
        occasion.fixedLength.map { dayOf(index, total: $0) } ?? dayIn(index, occasion)
    }

    func name(_ occasion: Occasion) -> String {
        let fallback: (String, String)
        switch occasion {
        case .ramadan: fallback = ("رمضان", "Ramadan")
        case .lastTen: fallback = ("العشر الأواخر", "Last ten nights")
        case .eidFitr: fallback = ("عيد الفطر", "Eid al-Fitr")
        case .dhulHijjahTen: fallback = ("عشر ذي الحجة", "First ten of Dhul-Hijjah")
        case .arafah: fallback = ("يوم عرفة", "Day of Arafah")
        case .eidAdha: fallback = ("عيد الأضحى", "Eid al-Adha")
        case .tashreeq: fallback = ("أيام التشريق", "Days of Tashreeq")
        case .newYear: fallback = ("رأس السنة الهجرية", "Islamic New Year")
        case .ashura: fallback = ("عاشوراء", "Ashura")
        case .whiteDays: fallback = ("أيام البيض", "White days")
        }
        return value("widgetOcc_\(occasion.rawValue)", ar: fallback.0, en: fallback.1)
    }

    func number(_ value: Int) -> String {
        convertNumbers(String(value), languageCode: lang)
    }

    /// «غداً»، «بعد يومين»، «بعد ٣ أيام»، «بعد ٥٦ يوماً»، «بعد ١٠٠ يوم».
    /// غير العربية من ملفات لغات التطبيق: العدّ يبدأ من يومين، فتكفيها صيغة جمع واحدة.
    /// لا يُستعمل RelativeDateTimeFormatter: بياناته في الكردية والصومالية ناقصة.
    func relative(days: Int) -> String {
        if days == 0 { return today }
        if lang == "ar" {
            switch days {
            case 1: return "غداً"
            case 2: return "بعد يومين"
            default:
                let rest = days % 100
                let unit = (3...10).contains(rest) ? "أيام" : (11...99).contains(rest) ? "يوماً" : "يوم"
                return "بعد \(number(days)) \(unit)"
            }
        }
        if days == 1 { return value("widgetTomorrow", ar: "غداً", en: "tomorrow") }
        let count = value("widgetDaysFormat", ar: "{n} يوماً", en: "{n} days")
            .replacingOccurrences(of: "{n}", with: number(days))
        return value("widgetInFormat", ar: "بعد %s", en: "in %s").replacingOccurrences(of: "%s", with: count)
    }

    /// «رمضان بعد ٥٦ يوماً».
    func upcoming(_ next: HijriState.Upcoming) -> String {
        "\(name(next.occasion)) \(relative(days: next.days))"
    }
}

// MARK: - التنسيق

/// «رجب ١٤٤٨».
func formatHijriMonthYear(_ state: HijriState, lang: String) -> String {
    let formatter = DateFormatter()
    formatter.calendar = hijriCalendar
    formatter.locale = Locale(identifier: lang)
    formatter.dateFormat = "MMMM y"
    return convertNumbers(formatter.string(from: HijriAdjustment.shifted(state.date, by: state.adjust)), languageCode: lang)
}

/// «رجب».
func formatHijriMonth(_ state: HijriState, lang: String) -> String {
    let formatter = DateFormatter()
    formatter.calendar = hijriCalendar
    formatter.locale = Locale(identifier: lang)
    formatter.dateFormat = "MMMM"
    return formatter.string(from: HijriAdjustment.shifted(state.date, by: state.adjust))
}

/// «ديسمبر ٢٠٢٦ – يناير ٢٠٢٧»: الشهر الميلادي أو الشهران اللذان يقع فيهما الشهر الهجري.
func formatGregorianSpan(_ state: HijriState, lang: String) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: lang)
    formatter.setLocalizedDateFormatFromTemplate("MMMMy")
    let first = formatter.string(from: state.monthStart)
    let last = formatter.string(from: state.gregorian(forHijriDay: state.monthLength))
    return convertNumbers(first == last ? first : "\(first) – \(last)", languageCode: lang)
}
