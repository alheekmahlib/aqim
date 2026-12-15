//
//  PrayerSchedule.swift
//  prayer_widgetExtension
//
//  نموذج يوم الصلاة كما تعرضه الودجت: الأوقات بتواريخ حقيقية، والقادمة، والتي مضت.
//  يُبنى من PrayerWidgetEntry دون تغيير مفاتيح البيانات المشتركة.
//

import Foundation

enum PrayerKind: Int, CaseIterable {
    case fajr, sunrise, dhuhr, asr, maghrib, isha

    var isPrayer: Bool { self != .sunrise }

    /// أيقونة لكل وقت، لا لكل فترة، فلا تظهر أيقونة القمر للظهر.
    var symbol: String {
        switch self {
        case .fajr: return "sun.horizon"
        case .sunrise: return "sunrise"
        case .dhuhr: return "sun.max"
        case .asr: return "sun.min"
        case .maghrib: return "sunset"
        case .isha: return "moon.stars"
        }
    }
}

struct ScheduleItem {
    let kind: PrayerKind
    let name: String
    let date: Date
}

struct PrayerSchedule {
    let now: Date
    let lang: String
    /// الأوقات الستة بالترتيب، والشروق منها.
    let items: [ScheduleItem]
    let midnight: ScheduleItem?
    let lastThird: ScheduleItem?
    /// الصلاة القادمة؛ تاريخها غداً إن كانت فجر الغد.
    let next: ScheduleItem
    /// بداية الفترة الحالية (وقت الصلاة السابقة).
    let intervalStart: Date

    init(entry: PrayerWidgetEntry) {
        let now = entry.date
        self.now = now
        self.lang = entry.appLanguage

        let calendar = Calendar.current
        let raw: [(PrayerKind, String, String)] = [
            (.fajr, entry.fajrName, entry.fajrDate),
            (.sunrise, entry.sunriseName, entry.sunriseDate),
            (.dhuhr, entry.dhuhrName, entry.dhuhrDate),
            (.asr, entry.asrName, entry.asrDate),
            (.maghrib, entry.maghribName, entry.maghribDate),
            (.isha, entry.ishaName, entry.ishaDate),
        ]
        let items = raw.map { kind, name, time in
            ScheduleItem(kind: kind, name: name, date: Self.today(time, now: now, calendar: calendar))
        }
        self.items = items

        midnight = convertToTime(from: entry.middleOfTheNightDate).map {
            ScheduleItem(kind: .isha, name: entry.middleOfTheNightName, date: $0)
        }
        lastThird = convertToTime(from: entry.lastThirdOfTheNightDate).map {
            ScheduleItem(kind: .isha, name: entry.lastThirdOfTheNightName, date: $0)
        }

        let prayers = items.filter { $0.kind.isPrayer }
        let fajr = prayers[0]
        if let upcoming = prayers.first(where: { $0.date > now }) {
            next = upcoming
        } else {
            next = ScheduleItem(kind: .fajr, name: fajr.name,
                                date: calendar.date(byAdding: .day, value: 1, to: fajr.date) ?? fajr.date)
        }

        if let previous = prayers.last(where: { $0.date <= now }) {
            intervalStart = previous.date
        } else {
            let isha = prayers[prayers.count - 1]
            intervalStart = calendar.date(byAdding: .day, value: -1, to: isha.date) ?? isha.date
        }
    }

    var prayers: [ScheduleItem] { items.filter { $0.kind.isPrayer } }

    func isNext(_ item: ScheduleItem) -> Bool { item.kind == next.kind }

    func isPassed(_ item: ScheduleItem) -> Bool { !isNext(item) && item.date <= now }

    var progress: Double {
        let total = next.date.timeIntervalSince(intervalStart)
        guard total > 0 else { return 0 }
        return min(max(now.timeIntervalSince(intervalStart) / total, 0), 1)
    }

    var progressRange: ClosedRange<Date> {
        intervalStart < next.date ? intervalStart...next.date : now...now.addingTimeInterval(60)
    }

    /// اسم الصلاة السابقة وطرف الشريط الأول.
    var previousName: String {
        let prayers = self.prayers
        guard let index = prayers.firstIndex(where: { $0.kind == next.kind }) else { return "" }
        return prayers[(index + prayers.count - 1) % prayers.count].name
    }

    // MARK: نمط الفجر

    var fajr: ScheduleItem { items[0] }

    var nextFajrDate: Date {
        fajr.date > now ? fajr.date : (Calendar.current.date(byAdding: .day, value: 1, to: fajr.date) ?? fajr.date)
    }

    /// تقدّم الليل من المغرب إلى الفجر؛ صفر في النهار.
    var nightProgress: Double {
        let calendar = Calendar.current
        let maghrib = items[4].date
        let start: Date
        let end: Date
        if now >= maghrib {
            start = maghrib
            end = calendar.date(byAdding: .day, value: 1, to: fajr.date) ?? fajr.date
        } else if now < fajr.date {
            start = calendar.date(byAdding: .day, value: -1, to: maghrib) ?? maghrib
            end = fajr.date
        } else {
            return 0
        }
        let total = end.timeIntervalSince(start)
        guard total > 0 else { return 0 }
        return min(max(now.timeIntervalSince(start) / total, 0), 1)
    }

    /// بدأ الثلث الأخير الليلةَ ولم يطلع الفجر بعد.
    var isInLastThird: Bool {
        guard let lastThird else { return false }
        return now >= lastThird.date && now < fajr.date
    }

    // MARK: مساعد

    /// يضع الوقت على يوم `now` لأن بعض المصادر تحمل تاريخ يوم سابق.
    private static func today(_ time: String, now: Date, calendar: Calendar) -> Date {
        guard let parsed = convertToTime(from: time) else { return now }
        let parts = calendar.dateComponents([.hour, .minute, .second], from: parsed)
        return calendar.date(bySettingHour: parts.hour ?? 0, minute: parts.minute ?? 0,
                             second: parts.second ?? 0, of: calendar.startOfDay(for: now)) ?? parsed
    }
}
