//
//  WidgetContent.swift
//  prayer_widgetExtension
//
//  محتوى نمط «مخصّص»: يختاره المستخدم من التطبيق لكل مقاس (صفحة «تخصيص الودجات»).
//  العقد مع WidgetContentService في lib/core/widgets/home_widget/:
//    widgetLayout_small | widgetLayout_medium | widgetLayout_large  ←  "main:item,item"
//    widgetCity  ←  اسم المدينة
//    widgetIqamaOffsets  ←  "25,15,15,10,15" بالدقائق (فجر، ظهر، عصر، مغرب، عشاء)
//    widgetIqamaLabel  ←  «الإقامة» بلغة التطبيق
//

import Foundation
import WidgetKit

/// العنصر البارز في أعلى الودجت.
enum WidgetMainElement: String {
    case next, countdown, hijri
}

/// العناصر الثانوية بالترتيب الذي يختاره المستخدم.
enum WidgetItem: String {
    case countdown, progress, hijri, date, sunrise, midnight, lastThird, iqama, city, prayers
}

struct WidgetLayout {
    let main: WidgetMainElement
    let items: [WidgetItem]

    /// يطابق القيم الافتراضية في WidgetContentService؛ وهي شكل النمط القياسي تقريباً.
    static func fallback(for family: WidgetFamily) -> WidgetLayout {
        switch family {
        case .systemSmall:
            return WidgetLayout(main: .next, items: [.countdown, .progress])
        case .systemMedium:
            return WidgetLayout(main: .next, items: [.countdown, .progress, .prayers])
        default:
            return WidgetLayout(main: .next, items: [.countdown, .progress, .hijri, .prayers, .lastThird])
        }
    }

    /// "next:countdown,progress"؛ يتجاهل ما لا يعرفه وما يكرّر العنصر البارز.
    static func parse(_ raw: String?, family: WidgetFamily) -> WidgetLayout {
        guard let raw, !raw.isEmpty else { return fallback(for: family) }
        let parts = raw.split(separator: ":", maxSplits: 1).map(String.init)
        guard let main = WidgetMainElement(rawValue: parts.first ?? "") else { return fallback(for: family) }
        var items: [WidgetItem] = []
        if parts.count > 1 {
            for name in parts[1].split(separator: ",") {
                guard let item = WidgetItem(rawValue: String(name)), !items.contains(item) else { continue }
                if main == .countdown && item == .countdown { continue }
                if main == .hijri && item == .hijri { continue }
                if family == .systemSmall && item == .prayers { continue }
                items.append(item)
            }
        }
        return WidgetLayout(main: main, items: items)
    }
}

struct WidgetContent {
    let small: WidgetLayout
    let medium: WidgetLayout
    let large: WidgetLayout
    let city: String
    /// إزاحة الإقامة بالدقائق لكل صلاة.
    let iqamaOffsets: [PrayerKind: Int]
    let iqamaLabel: String

    func layout(for family: WidgetFamily) -> WidgetLayout {
        switch family {
        case .systemSmall: return small
        case .systemMedium: return medium
        default: return large
        }
    }

    static func load(from defaults: UserDefaults?) -> WidgetContent {
        let offsets = (defaults?.string(forKey: "widgetIqamaOffsets") ?? "")
            .split(separator: ",")
            .compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
        let kinds: [PrayerKind] = [.fajr, .dhuhr, .asr, .maghrib, .isha]
        let defaultsByKind: [PrayerKind: Int] = [.fajr: 25, .dhuhr: 15, .asr: 15, .maghrib: 10, .isha: 15]
        var iqama: [PrayerKind: Int] = defaultsByKind
        if offsets.count == kinds.count {
            for (kind, value) in zip(kinds, offsets) { iqama[kind] = value }
        }
        return WidgetContent(
            small: .parse(defaults?.string(forKey: "widgetLayout_small"), family: .systemSmall),
            medium: .parse(defaults?.string(forKey: "widgetLayout_medium"), family: .systemMedium),
            large: .parse(defaults?.string(forKey: "widgetLayout_large"), family: .systemLarge),
            city: defaults?.string(forKey: "widgetCity") ?? "",
            iqamaOffsets: iqama,
            iqamaLabel: defaults?.string(forKey: "widgetIqamaLabel") ?? ""
        )
    }
}

extension PrayerSchedule {
    /// وقت إقامة الصلاة القادمة.
    func iqamaDate(offsets: [PrayerKind: Int]) -> Date? {
        guard let minutes = offsets[next.kind] else { return nil }
        return next.date.addingTimeInterval(TimeInterval(minutes * 60))
    }

    var sunrise: ScheduleItem { items[1] }
}
