//
//  WidgetTheme.swift
//  prayer_widgetExtension
//
//  الألوان والخط والنصوص الثابتة للودجت، من النظام البصري المعتمد في
//  docs/plans/2026-12-14-widgets-redesign-brief.md
//

import SwiftUI
import WidgetKit

// MARK: - المظهر العام (يُختار من التطبيق ويسري على كل الودجات)

/// يكتبها التطبيق في App Group بمفتاحي `widgetAccent` و`widgetTheme`؛
/// إن غابت فالافتراضي الأخضر وحسب النظام.
struct WidgetAppearance {
    enum Accent: String { case sage, sand, sky, rose }
    enum Theme: String { case system, dark, light }

    let accent: Accent
    let theme: Theme
    var fontScale: CGFloat = 1

    static let `default` = WidgetAppearance(accent: .sage, theme: .system)

    static func load(from defaults: UserDefaults?) -> WidgetAppearance {
        WidgetAppearance(
            accent: Accent(rawValue: defaults?.string(forKey: "widgetAccent") ?? "") ?? .sage,
            theme: Theme(rawValue: defaults?.string(forKey: "widgetTheme") ?? "") ?? .system,
            fontScale: WidgetFontScale.load(from: defaults)
        )
    }
}

// MARK: - لوحة الألوان

struct WidgetPalette {
    let background: Color
    let primary: Color
    let secondary: Color
    /// الصلوات التي مضت.
    let tertiary: Color
    let accent: Color
    /// خلفية الصلاة القادمة.
    let highlight: Color
    let track: Color
    /// في الوضع الملوّن فقط تُستعمل ألواننا؛ غيره يرسمه النظام.
    let isFullColor: Bool

    static func make(appearance: WidgetAppearance,
                     colorScheme: ColorScheme,
                     renderingMode: WidgetRenderingMode) -> WidgetPalette {
        guard renderingMode == .fullColor else {
            return WidgetPalette(
                background: .clear,
                primary: .primary,
                secondary: .primary.opacity(0.7),
                tertiary: .primary.opacity(0.45),
                accent: .primary,
                highlight: .primary.opacity(0.16),
                track: .primary.opacity(0.2),
                isFullColor: false
            )
        }

        let isDark: Bool
        switch appearance.theme {
        case .dark: isDark = true
        case .light: isDark = false
        case .system: isDark = colorScheme == .dark
        }

        if isDark {
            let accent = Color(hex: darkAccentHex(appearance.accent))
            return WidgetPalette(
                background: Color(hex: "001A23"),
                primary: Color(hex: "F2F5F1"),
                secondary: Color(hex: "A9BDB5"),
                tertiary: Color(hex: "7F9690"),
                accent: accent,
                highlight: accent.opacity(0.16),
                track: Color(hex: "F2F5F1").opacity(0.14),
                isFullColor: true
            )
        } else {
            let accent = Color(hex: lightAccentHex(appearance.accent))
            return WidgetPalette(
                background: Color(hex: "F4F6F2"),
                primary: Color(hex: "0B1F24"),
                secondary: Color(hex: "4A5F62"),
                tertiary: Color(hex: "5F716D"),
                accent: accent,
                highlight: accent.opacity(0.12),
                track: Color(hex: "0B1F24").opacity(0.1),
                isFullColor: true
            )
        }
    }

    /// كل لون مختبر التباين على أرضيته (9:1 فأكثر على الداكن، 5.7:1 فأكثر على الفاتح).
    private static func darkAccentHex(_ accent: WidgetAppearance.Accent) -> String {
        switch accent {
        case .sage: return "9CC5A1"
        case .sand: return "D8C08A"
        case .sky: return "9DBFE0"
        case .rose: return "E3A9A0"
        }
    }

    private static func lightAccentHex(_ accent: WidgetAppearance.Accent) -> String {
        switch accent {
        case .sage: return "2F6B4F"
        case .sand: return "7A5A12"
        case .sky: return "2D5E8E"
        case .rose: return "9A3F36"
        }
    }
}

// MARK: - النصوص الثابتة

enum WidgetText {
    case next, inPrefix, remaining, lastThird, lastThirdStarted, prayersToday

    func localized(_ lang: String) -> String {
        let ar = lang == "ar"
        switch self {
        case .next: return ar ? "القادمة" : "Next"
        case .inPrefix: return ar ? "بعد" : "in"
        case .remaining: return ar ? "متبقٍ" : "left"
        case .lastThird: return ar ? "الثلث الأخير" : "Last third"
        case .lastThirdStarted: return ar ? "الثلث الأخير بدأ" : "Last third began"
        case .prayersToday: return ar ? "صلوات اليوم" : "Today"
        }
    }
}

// MARK: - تنسيق الوقت

/// لغة العرض مع فرض الأرقام العربية حيث يحوّلها `convertNumbers`، فيتطابق العدّاد
/// الحيّ (Text(.timer)) مع الأوقات المكتوبة؛ واللاتينية إن اختارها المستخدم.
func widgetLocale(_ lang: String) -> Locale {
    if widgetUsesLatinDigits(lang) { return Locale(identifier: "\(lang)@numbers=latn") }
    return ["ar", "ur", "fa"].contains(lang) ? Locale(identifier: "\(lang)@numbers=arab") : Locale(identifier: lang)
}

/// «٢:٥٥ م» بلا صفر بادئ، وبأرقام اللغة.
func formatPrayerTime(_ date: Date, lang: String, withPeriod: Bool = true) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: lang)
    formatter.timeZone = TimeZone.current
    formatter.dateFormat = withPeriod ? "h:mm a" : "h:mm"
    return convertNumbers(formatter.string(from: date), languageCode: lang)
}

/// «٥ رجب ١٤٤٨» بتقويم أم القرى، بعد تعديل المستخدم للتاريخ في التطبيق.
func formatHijriDate(_ date: Date, lang: String) -> String {
    let formatter = DateFormatter()
    formatter.calendar = hijriCalendar
    formatter.locale = Locale(identifier: lang)
    formatter.dateFormat = "d MMMM y"
    return convertNumbers(formatter.string(from: HijriAdjustment.shifted(date)), languageCode: lang)
}

func formatWeekday(_ date: Date, lang: String) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: lang)
    formatter.dateFormat = "EEEE"
    return formatter.string(from: date)
}

func formatGregorianDayMonth(_ date: Date, lang: String) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: lang)
    formatter.setLocalizedDateFormatFromTemplate("dMMMM")
    return convertNumbers(formatter.string(from: date), languageCode: lang)
}
