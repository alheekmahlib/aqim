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
    /// شكل الودجات: الكلاسيكي، أو «أندلسي» بعقوده وألوانه (مفتاح `widgetDesign`).
    enum Design: String { case classic, andalus }

    let accent: Accent
    let theme: Theme
    var fontScale: CGFloat = 1
    var design: Design = .classic

    static let `default` = WidgetAppearance(accent: .sage, theme: .system)

    static func load(from defaults: UserDefaults?) -> WidgetAppearance {
        WidgetAppearance(
            accent: Accent(rawValue: defaults?.string(forKey: "widgetAccent") ?? "") ?? .sage,
            theme: Theme(rawValue: defaults?.string(forKey: "widgetTheme") ?? "") ?? .system,
            fontScale: WidgetFontScale.load(from: defaults),
            design: Design(rawValue: defaults?.string(forKey: "widgetDesign") ?? "") ?? .classic
        )
    }
}

// MARK: - لوحة الألوان

/// ألوان أشكال التصميم الأندلسي، من `AndalusPalette` في التطبيق.
struct AndalusPaint {
    /// الحجر الممتلئ والحجر الفاتح بعده.
    let coral: Color
    let coralStone: Color
    /// الخانة المميّزة وما يُكتب فوقها.
    let solid: Color
    let onSolid: Color
    /// حجارة العقد الصامتة وما بينها، وفتحة الباب وتيجان الأعمدة.
    let stone: Color
    let ring: Color
    let door: Color
    let capital: Color
    /// أعلى تدرّج الأرضية، والبائكة الخافتة فيها.
    let sky: Color
    let arcade: Color

    static let light = AndalusPaint(
        coral: Color(hex: "FF5C3C"), coralStone: Color(hex: "FFD3C6"),
        solid: Color(hex: "FF6A4A"), onSolid: Color(hex: "1B0904"),
        stone: Color(hex: "F3DDD2"), ring: Color(hex: "FFFBF9"), door: Color(hex: "FFFFFF"), capital: Color(hex: "E4C5B6"),
        sky: Color(hex: "FFE3D6"), arcade: Color(hex: "F6E3DA"))

    static let dark = AndalusPaint(
        coral: Color(hex: "FF5C3C"), coralStone: Color(hex: "FFD3C6"),
        solid: Color(hex: "FF6A4A"), onSolid: Color(hex: "1B0904"),
        stone: Color(hex: "33454F"), ring: Color(hex: "22323C"), door: Color(hex: "1C2A33"), capital: Color(hex: "4A5F6A"),
        sky: Color(hex: "0E3640"), arcade: Color(hex: "18272F"))

    /// الأوضاع التي يلوّنها النظام: الشكل بشفافيات لون واحد.
    static let monochrome = AndalusPaint(
        coral: .primary, coralStone: .primary.opacity(0.4),
        solid: .primary.opacity(0.24), onSolid: .primary,
        stone: .primary.opacity(0.2), ring: .primary.opacity(0.1), door: .primary.opacity(0.06), capital: .primary.opacity(0.3),
        sky: .clear, arcade: .clear)
}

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
    /// موجود في التصميم الأندلسي وحده.
    var andalus: AndalusPaint? = nil

    /// تعبئة تحتها نص، ولون ذلك النص.
    var solid: Color { andalus?.solid ?? (isFullColor ? accent : highlight) }
    var onSolid: Color { andalus?.onSolid ?? (isFullColor ? background : primary) }
    /// تعبئة الشرائط والمقاطع.
    var fill: Color { andalus?.coral ?? accent }

    static func make(appearance: WidgetAppearance,
                     colorScheme: ColorScheme,
                     renderingMode: WidgetRenderingMode) -> WidgetPalette {
        let isAndalus = appearance.design == .andalus
        guard renderingMode == .fullColor else {
            return WidgetPalette(
                background: .clear,
                primary: .primary,
                secondary: .primary.opacity(0.7),
                tertiary: .primary.opacity(0.45),
                accent: .primary,
                highlight: .primary.opacity(0.16),
                track: .primary.opacity(0.2),
                isFullColor: false,
                andalus: isAndalus ? .monochrome : nil
            )
        }

        let isDark: Bool
        switch appearance.theme {
        case .dark: isDark = true
        case .light: isDark = false
        case .system: isDark = colorScheme == .dark
        }

        if isAndalus {
            let ink = Color(hex: isDark ? "FFFFFF" : "17130F")
            let accent = Color(hex: isDark ? "FF9A7D" : "B83013")
            return WidgetPalette(
                background: Color(hex: isDark ? "101A20" : "F9F4F2"),
                primary: ink,
                secondary: Color(hex: isDark ? "AEBFC6" : "62544D"),
                tertiary: Color(hex: isDark ? "8FA2AA" : "75665E"),
                accent: accent,
                highlight: accent.opacity(isDark ? 0.18 : 0.12),
                track: Color(hex: isDark ? "33454F" : "EADCD5"),
                isFullColor: true,
                andalus: isDark ? .dark : .light
            )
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
