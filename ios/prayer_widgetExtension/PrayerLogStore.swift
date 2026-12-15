//
//  PrayerLogStore.swift
//  prayer_widgetExtension
//
//  نسخة الودجت من سجلّ الصلوات. يكتبها التطبيق (`PrayerLogWidgetSync` في Dart)
//  بمفتاح `widgetPrayerLog`، وتعدّلها لمسة الودجت دون فتح التطبيق، ثم يدمجها
//  التطبيق عند عودته: لكل يوم الأحدث ختماً.
//
//  {"v":1,"days":{"2026-12-14":3},"stamps":{"2026-12-14":1797311400000},
//   "streak":{"until":"2026-12-13","days":3}}
//
//  البتّات كما في `PrayerLog`: الفجر ١، الظهر ٢، العصر ٤، المغرب ٨، العشاء ١٦.
//

import AppIntents
import Foundation
import WidgetKit

struct PrayerLogStore {
    static let key = "widgetPrayerLog"
    static let prayerCount = 5
    static let fullMask = (1 << prayerCount) - 1
    /// ما تحتفظ به الودجت من الأيام؛ والتطبيق يحتفظ بالسجلّ كاملاً.
    static let keepDays = 10

    private(set) var days: [String: Int]
    private(set) var stamps: [String: Double]
    /// الأيام المكتملة المتتالية حتى `streakUntil` (يوم أمسِ عند آخر مزامنة)، شاملةً له.
    let streakUntil: String?
    let streakDays: Int

    static func load(from defaults: UserDefaults?) -> PrayerLogStore {
        guard let json = defaults?.string(forKey: key),
              let data = json.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (root["v"] as? NSNumber)?.intValue == 1 else {
            return PrayerLogStore(days: [:], stamps: [:], streakUntil: nil, streakDays: 0)
        }
        var days: [String: Int] = [:]
        for (day, value) in root["days"] as? [String: Any] ?? [:] {
            if let mask = (value as? NSNumber)?.intValue { days[day] = mask & fullMask }
        }
        var stamps: [String: Double] = [:]
        for (day, value) in root["stamps"] as? [String: Any] ?? [:] {
            if let stamp = (value as? NSNumber)?.doubleValue { stamps[day] = stamp }
        }
        let streak = root["streak"] as? [String: Any]
        return PrayerLogStore(
            days: days,
            stamps: stamps,
            streakUntil: streak?["until"] as? String,
            streakDays: (streak?["days"] as? NSNumber)?.intValue ?? 0
        )
    }

    func save(to defaults: UserDefaults?) {
        var root: [String: Any] = ["v": 1, "days": days, "stamps": stamps]
        if let streakUntil { root["streak"] = ["until": streakUntil, "days": streakDays] }
        guard let data = try? JSONSerialization.data(withJSONObject: root),
              let json = String(data: data, encoding: .utf8) else { return }
        defaults?.set(json, forKey: Self.key)
    }

    /// «2026-12-14» بالتقويم الميلادي والمنطقة الزمنية للجهاز، كـ `PrayerLog.key`.
    static func key(for date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    func mask(_ date: Date) -> Int { days[Self.key(for: date)] ?? 0 }

    func isDone(_ date: Date, prayer: Int) -> Bool { mask(date) & (1 << prayer) != 0 }

    func count(_ date: Date) -> Int { mask(date).nonzeroBitCount }

    func isComplete(_ date: Date) -> Bool { mask(date) == Self.fullMask }

    mutating func toggle(prayer: Int, day: String, at now: Date) {
        guard (0..<Self.prayerCount).contains(prayer) else { return }
        let updated = (days[day] ?? 0) ^ (1 << prayer)
        days[day] = updated == 0 ? nil : updated
        // الختم يبقى ولو صار اليوم فارغاً: الإلغاء تعديل يجب أن يفوز في الدمج.
        stamps[day] = now.timeIntervalSince1970 * 1000
        prune(before: now)
    }

    private mutating func prune(before now: Date) {
        guard let oldest = Calendar.current.date(byAdding: .day, value: -Self.keepDays, to: now) else { return }
        let limit = Self.key(for: oldest)
        days = days.filter { $0.key >= limit }
        stamps = stamps.filter { $0.key >= limit }
    }

    /// الأيام المكتملة المتتالية حتى [date]؛ اليوم يُحسب إن اكتمل ولا يقطع السلسلة إن لم يكتمل.
    /// ما قبل نافذة الودجت يأتي من `streakDays` الذي حسبه التطبيق.
    func streak(at date: Date) -> Int {
        let calendar = Calendar.current
        var cursor = calendar.startOfDay(for: date)
        if !isComplete(cursor) {
            cursor = calendar.date(byAdding: .day, value: -1, to: cursor) ?? cursor
        }
        var total = 0
        for _ in 0...Self.keepDays {
            if Self.key(for: cursor) == streakUntil { return total + streakDays }
            guard isComplete(cursor) else { return total }
            total += 1
            cursor = calendar.date(byAdding: .day, value: -1, to: cursor) ?? cursor
        }
        return total
    }
}

// MARK: - اللمسة

/// يسجّل الصلاة أو يلغيها من الودجت. يعمل في امتداد الودجات، ثم يعيد النظام رسمها.
@available(iOS 17.0, *)
struct TogglePrayerIntent: AppIntent {
    static var title: LocalizedStringResource = "تسجيل صلاة"
    static var isDiscoverable: Bool = false

    @Parameter(title: "اليوم")
    var day: String

    @Parameter(title: "الصلاة")
    var prayer: Int

    init() {}

    init(day: String, prayer: Int) {
        self.day = day
        self.prayer = prayer
    }

    func perform() async throws -> some IntentResult {
        let now = Date()
        // ودجت لم تُرسم بعد منتصف الليل لا تسجّل في يوم مضى.
        guard day == PrayerLogStore.key(for: now) else { return .result() }
        let defaults = UserDefaults(suiteName: widgetAppGroupId)
        var store = PrayerLogStore.load(from: defaults)
        store.toggle(prayer: prayer, day: day, at: now)
        store.save(to: defaults)
        return .result()
    }
}

// MARK: - النصوص

/// يكتبها التطبيق بمفتاح `widgetPrayerLogStrings` من ملفات اللغات؛ وإن غابت فالعربية أو الإنجليزية.
struct PrayerLogStrings {
    private let values: [String: String]
    let lang: String

    static func load(from defaults: UserDefaults?, lang: String) -> PrayerLogStrings {
        var values: [String: String] = [:]
        if let json = defaults?.string(forKey: "widgetPrayerLogStrings"),
           let data = json.data(using: .utf8),
           let decoded = try? JSONSerialization.jsonObject(with: data) as? [String: String] {
            values = decoded
        }
        return PrayerLogStrings(values: values, lang: lang)
    }

    private func value(_ key: String, ar: String, en: String) -> String {
        if let text = values[key], !text.isEmpty { return text }
        return lang == "ar" ? ar : en
    }

    var title: String { value("dashboardPanel_prayer_log", ar: "صلواتي اليوم", en: "My prayers today") }
    var short: String { value("widgetLogShort", ar: "صلواتي", en: "Prayers") }
    var complete: String { value("widgetLogComplete", ar: "اكتملت صلوات اليوم", en: "All prayers done") }
    var next: String { value("widgetLogNext", ar: "القادمة", en: "Next") }
    var thisWeek: String { value("dashboardThisWeek", ar: "هذا الأسبوع", en: "This week") }
    var prayed: String { value("dashboardPrayed", ar: "أُدّيت", en: "Prayed") }
    var notYet: String { value("dashboardNotYet", ar: "لم يدخل وقتها", en: "Not yet") }
    var now: String { value("dashboardPrayerNow", ar: "وقتها الآن", en: "Now") }
    var notLogged: String { value("dashboardNotLogged", ar: "لم تُسجَّل", en: "Not logged") }

    func number(_ value: Int) -> String { convertNumbers(String(value), languageCode: lang) }

    private var countFormat: String { value("widgetLogCount", ar: "{n} من {of}", en: "{n} of {of}") }

    /// «٢ من ٥».
    func count(_ done: Int) -> String {
        countFormat
            .replacingOccurrences(of: "{n}", with: number(done))
            .replacingOccurrences(of: "{of}", with: number(PrayerLogStore.prayerCount))
    }

    /// ما يحيط بالعدد في «{n} من {of}»، ليُكتب العدد كبيراً وحده.
    var countParts: (before: String, after: String) {
        let parts = countFormat
            .replacingOccurrences(of: "{of}", with: number(PrayerLogStore.prayerCount))
            .components(separatedBy: "{n}")
        guard parts.count == 2 else { return ("", " / \(number(PrayerLogStore.prayerCount))") }
        return (parts[0].trimmingCharacters(in: .whitespaces), parts[1].trimmingCharacters(in: .whitespaces))
    }

    /// «صلّيت العصر».
    func prayedButton(_ prayer: String) -> String {
        value("widgetLogPrayedButton", ar: "صلّيت {prayer}", en: "Prayed {prayer}")
            .replacingOccurrences(of: "{prayer}", with: prayer)
    }

    /// «أيام مكتملة على التوالي: ٣».
    func streak(_ days: Int) -> String {
        value("widgetLogStreak", ar: "أيام مكتملة على التوالي: {n}", en: "Complete days in a row: {n}")
            .replacingOccurrences(of: "{n}", with: number(days))
    }

    /// «٤ على التوالي».
    func streakShort(_ days: Int) -> String {
        value("widgetLogStreakShort", ar: "{n} على التوالي", en: "{n} in a row")
            .replacingOccurrences(of: "{n}", with: number(days))
    }
}
