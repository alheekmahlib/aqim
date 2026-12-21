//
//  WidgetFont.swift
//  prayer_widgetExtension
//
//  حجم خط الودجات بمقياس واحد يختاره المستخدم من التطبيق (مفتاح `widgetFontScale`).
//  نظير WidgetFont.kt في أندرويد. ودجات شاشة القفل يضبطها النظام فلا يشملها.
//

import SwiftUI
import WidgetKit

enum WidgetFontScale {
    static let range: ClosedRange<CGFloat> = 0.8...1.4
    static let step: CGFloat = 0.05

    static func load(from defaults: UserDefaults?) -> CGFloat {
        guard let value = Double(defaults?.string(forKey: "widgetFontScale") ?? ""), value.isFinite else { return 1 }
        return min(max(CGFloat(value), range.lowerBound), range.upperBound)
    }
}

private struct WidgetFontScaleKey: EnvironmentKey {
    static let defaultValue: CGFloat = 1
}

extension EnvironmentValues {
    var widgetFontScale: CGFloat {
        get { self[WidgetFontScaleKey.self] }
        set { self[WidgetFontScaleKey.self] = newValue }
    }
}

/// يعرض المحتوى بالحجم المطلوب، أو بأكبر حجم دونه يتسع له ارتفاع الودجت؛ فالحدّ يتبع عدد
/// العناصر. وعرضاً يصغر النص حتى حجمه الأصلي قبل أن يُقَصّ.
struct WidgetFontFit<Content: View>: View {
    let scale: CGFloat
    @Environment(\.widgetFamily) private var family
    @ViewBuilder let content: () -> Content

    var body: some View {
        if scale == 1 || !isHomeWidget {
            content()
        } else if scale < 1 {
            content().environment(\.widgetFontScale, scale)
        } else {
            ViewThatFits(in: .vertical) {
                ForEach(candidates, id: \.self) { candidate in
                    content()
                        .lineLimit(candidate > 1 ? 1 : nil)
                        .minimumScaleFactor(1 / candidate)
                        .environment(\.widgetFontScale, candidate)
                }
            }
        }
    }

    /// شاشة القفل يضبط النظام أحجامها.
    private var isHomeWidget: Bool {
        [.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge].contains(family)
    }

    private var candidates: [CGFloat] {
        let steps = Int(((scale - 1) / WidgetFontScale.step).rounded())
        return (0...steps).reversed().map { 1 + CGFloat($0) * WidgetFontScale.step }
    }
}

/// أنماط النص المستعملة في الودجات وأحجامها الافتراضية في كل منصة.
enum WidgetTextStyle {
    case caption, footnote, subheadline, title3

    var font: Font {
        switch self {
        case .caption: return .caption
        case .footnote: return .footnote
        case .subheadline: return .subheadline
        case .title3: return .title3
        }
    }

    var size: CGFloat {
        #if os(macOS)
        switch self {
        case .caption, .footnote: return 10
        case .subheadline: return 11
        case .title3: return 15
        }
        #else
        switch self {
        case .caption: return 12
        case .footnote: return 13
        case .subheadline: return 15
        case .title3: return 20
        }
        #endif
    }
}

private struct WidgetFontModifier: ViewModifier {
    @Environment(\.widgetFontScale) private var scale
    let size: CGFloat
    let weight: Font.Weight

    func body(content: Content) -> some View {
        content.font(.system(size: size * scale, weight: weight))
    }
}

private struct WidgetTextStyleModifier: ViewModifier {
    @Environment(\.widgetFontScale) private var scale
    /// يتبع حجم النص في إعدادات الجهاز كما تتبعه الأنماط الأصلية.
    @ScaledMetric(relativeTo: .footnote) private var unit: CGFloat = 1
    let style: WidgetTextStyle
    let weight: Font.Weight

    func body(content: Content) -> some View {
        content.font(scale == 1
                     ? style.font.weight(weight)
                     : .system(size: style.size * unit * scale, weight: weight))
    }
}

private struct WidgetMinScaleModifier: ViewModifier {
    @Environment(\.widgetFontScale) private var scale
    let factor: CGFloat

    func body(content: Content) -> some View {
        content.minimumScaleFactor(min(factor / scale, 1))
    }
}

private struct WidgetFrameModifier: ViewModifier {
    @Environment(\.widgetFontScale) private var scale
    let width: CGFloat?
    let height: CGFloat?
    let alignment: Alignment
    let share: CGFloat

    func body(content: Content) -> some View {
        // لا تصغر الصفوف مع الخط الصغير، فتبقى المسافات كما هي.
        let factor = 1 + max(scale - 1, 0) * share
        content.frame(width: width.map { $0 * factor }, height: height.map { $0 * factor }, alignment: alignment)
    }
}

extension View {
    func widgetFont(_ size: CGFloat, _ weight: Font.Weight = .regular) -> some View {
        modifier(WidgetFontModifier(size: size, weight: weight))
    }

    func widgetFont(_ style: WidgetTextStyle, _ weight: Font.Weight = .regular) -> some View {
        modifier(WidgetTextStyleModifier(style: style, weight: weight))
    }

    /// أصغر ما ينكمش إليه النص، محسوباً من حجمه الأصلي لا المكبَّر.
    func widgetMinScale(_ factor: CGFloat) -> some View {
        modifier(WidgetMinScaleModifier(factor: factor))
    }

    /// إطار يكبر مع الخط؛ [share] حصته من التكبير: أقل من ١ حين يزاحم غيره أو كانت فيه فسحة.
    func widgetFrame(width: CGFloat? = nil, height: CGFloat? = nil,
                     alignment: Alignment = .center, share: CGFloat = 1) -> some View {
        modifier(WidgetFrameModifier(width: width, height: height, alignment: alignment, share: share))
    }
}
