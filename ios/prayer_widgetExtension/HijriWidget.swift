//
//  HijriWidget.swift
//  prayer_widgetExtension
//
//  ودجت «التاريخ الهجري والمناسبة القادمة». التصميم في لوحة التصميم:
//  صفحة «التاريخ الهجري» › «الودجت: المقاسات والحالات».
//

import AppIntents
import SwiftUI
import WidgetKit

// MARK: - الإعداد

/// ما تعرضه الدائرية في شاشة القفل.
@available(iOS 17.0, *)
enum HijriCircleContent: String, AppEnum {
    case date
    case countdown

    static var typeDisplayRepresentation: TypeDisplayRepresentation { "الدائرية في شاشة القفل" }

    static var caseDisplayRepresentations: [HijriCircleContent: DisplayRepresentation] {
        [.date: "اليوم والشهر", .countdown: "العدّ إلى المناسبة"]
    }
}

@available(iOS 17.0, *)
struct HijriConfigurationIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "التاريخ الهجري" }
    static var description: IntentDescription { "اختر ما تعرضه الأداة." }

    @Parameter(title: "المناسبة القادمة", default: true)
    var showOccasion: Bool

    @Parameter(title: "التاريخ الميلادي", default: true)
    var showGregorian: Bool

    @Parameter(title: "أيام البيض", default: false)
    var showWhiteDays: Bool

    @Parameter(title: "الدائرية في شاشة القفل", default: .date)
    var circle: HijriCircleContent

    init() {}
}

// MARK: - الخط الزمني

@available(iOS 17.0, *)
struct HijriEntry: TimelineEntry {
    let date: Date
    let state: HijriState
    let strings: HijriStrings
    let appearance: WidgetAppearance
    let configuration: HijriConfigurationIntent

    var lang: String { strings.lang }
}

@available(iOS 17.0, *)
struct HijriProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> HijriEntry {
        entry(for: Date(), configuration: HijriConfigurationIntent())
    }

    func snapshot(for configuration: HijriConfigurationIntent, in context: Context) async -> HijriEntry {
        entry(for: Date(), configuration: configuration)
    }

    /// مدخل لكل منتصف ليل في الأسبوع القادم؛ والتطبيق يعيد بناءه متى تغيّر التعديل أو اللغة.
    func timeline(for configuration: HijriConfigurationIntent, in context: Context) async -> Timeline<HijriEntry> {
        let now = Date()
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        var entries = [entry(for: now, configuration: configuration)]
        for offset in 1...7 {
            if let day = calendar.date(byAdding: .day, value: offset, to: today) {
                entries.append(entry(for: day, configuration: configuration))
            }
        }
        return Timeline(entries: entries, policy: .atEnd)
    }

    private func entry(for date: Date, configuration: HijriConfigurationIntent) -> HijriEntry {
        let defaults = UserDefaults(suiteName: widgetAppGroupId)
        let lang = defaults?.string(forKey: "appLanguage") ?? "ar"
        return HijriEntry(
            date: date,
            state: HijriState(date: date, adjust: HijriAdjustment.load(from: defaults),
                              whiteDays: configuration.showWhiteDays),
            strings: HijriStrings.load(from: defaults, lang: lang),
            appearance: WidgetAppearance.load(from: defaults),
            configuration: configuration
        )
    }
}

@available(iOS 17.0, *)
struct HijriWidget: Widget {
    // لا تُغيّر هذه القيمة بعد النشر: تغييرها يحذف الودجت من شاشات المستخدمين.
    let kind: String = "hijriWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: HijriConfigurationIntent.self, provider: HijriProvider()) { entry in
            HijriEntryView(entry: entry)
        }
        .configurationDisplayName("التاريخ الهجري")
        .description("التاريخ الهجري اليوم، والمناسبة القادمة قبل وقتها.")
        .supportedFamilies([
            .systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryCircular, .accessoryInline
        ])
    }
}

// MARK: - الواجهة

/// ما يُعرض في جهة المناسبة: يوم مناسبة، أو موسم جارٍ، أو القادمة، أو لا شيء.
private enum OccasionLine {
    case day(Occasion)
    case season(Occasion, index: Int)
    case upcoming(HijriState.Upcoming)
    case none

    init(_ state: HijriState, enabled: Bool) {
        guard enabled else { self = .none; return }
        if let current = state.current {
            self = current.isSeason ? .season(current, index: current.dayIndex(state.hijri)) : .day(current)
        } else if let next = state.next {
            self = .upcoming(next)
        } else {
            self = .none
        }
    }
}

@available(iOS 17.0, *)
struct HijriEntryView: View {
    let entry: HijriEntry

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.colorScheme) private var colorScheme

    private var palette: WidgetPalette {
        .make(appearance: entry.appearance, colorScheme: colorScheme, renderingMode: renderingMode)
    }

    private var layoutDirection: LayoutDirection {
        ["ar", "ur", "fa", "ku"].contains(entry.lang) ? .rightToLeft : .leftToRight
    }

    var body: some View {
        content
            .foregroundStyle(palette.primary)
            .environment(\.layoutDirection, layoutDirection)
            .environment(\.locale, widgetLocale(entry.lang))
            .containerBackground(for: .widget) { palette.background }
            .widgetURL(URL(string: "aqim://hijri?homeWidget"))
    }

    @ViewBuilder
    private var content: some View {
        let model = HijriModel(entry: entry)
        switch family {
        case .systemSmall: HijriSmallView(model: model, palette: palette)
        case .systemMedium: HijriMediumView(model: model, palette: palette)
        case .systemLarge, .systemExtraLarge: HijriLargeView(model: model, palette: palette)
        case .accessoryRectangular: HijriRectangularView(model: model)
        case .accessoryCircular: HijriCircularView(model: model)
        case .accessoryInline: HijriInlineView(model: model)
        @unknown default: HijriSmallView(model: model, palette: palette)
        }
    }
}

/// النصوص الجاهزة للعرض، مشتركة بين المقاسات.
@available(iOS 17.0, *)
private struct HijriModel {
    let state: HijriState
    let strings: HijriStrings
    let config: HijriConfigurationIntent
    let line: OccasionLine

    init(entry: HijriEntry) {
        state = entry.state
        strings = entry.strings
        config = entry.configuration
        line = OccasionLine(entry.state, enabled: entry.configuration.showOccasion)
    }

    var lang: String { strings.lang }
    var dayNumber: String { strings.number(state.hijri.day) }
    var monthYear: String { formatHijriMonthYear(state, lang: lang) }
    var month: String { formatHijriMonth(state, lang: lang) }
    var hijriFull: String { "\(dayNumber) \(monthYear)" }
    var weekday: String { formatWeekday(state.date, lang: lang) }

    /// «الاثنين ١٤ ديسمبر»، أو اليوم وحده إن أُخفي الميلادي.
    var weekdayLine: String {
        config.showGregorian ? "\(weekday) \(formatGregorianDayMonth(state.date, lang: lang))" : weekday
    }

    /// سطر قصير للمناسبة: «رمضان بعد ٥٦ يوماً»، أو اسم المناسبة الجارية.
    var shortOccasion: String? {
        switch line {
        case .day(let occasion): return strings.name(occasion)
        case .season(let occasion, _): return strings.name(occasion)
        case .upcoming(let next): return strings.upcoming(next)
        case .none: return nil
        }
    }

    /// ما يلي المناسبة الجارية: «عيد الأضحى غداً».
    var afterCurrent: String? { state.next.map(strings.upcoming) }

    func dateLine(_ date: Date) -> String {
        config.showGregorian
            ? "\(formatWeekday(date, lang: lang)) \(formatGregorianDayMonth(date, lang: lang))"
            : formatWeekday(date, lang: lang)
    }
}

/// شريط الموسم: خانة لكل يوم، والماضي منها مملوء.
private struct SeasonSegments: View {
    let done: Int
    let total: Int
    let palette: WidgetPalette

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<total, id: \.self) { index in
                Capsule()
                    .fill(index < done ? AnyShapeStyle(palette.accent) : AnyShapeStyle(palette.track))
                    .widgetAccentable(index < done)
            }
        }
        .frame(height: 5)
        .accessibilityElement()
        .accessibilityValue(Text("\(done)/\(total)"))
    }
}

// MARK: الصغيرة

@available(iOS 17.0, *)
private struct HijriSmallView: View {
    let model: HijriModel
    let palette: WidgetPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            top
            Spacer(minLength: 4)
            middle
            Spacer(minLength: 4)
            bottom
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    @ViewBuilder private var top: some View {
        switch model.line {
        case .day:
            Text(model.strings.today).font(.footnote).foregroundStyle(palette.secondary)
        case .season(let occasion, _) where occasion.fixedLength != nil || occasion == .lastTen:
            Text(model.strings.name(occasion))
                .font(.footnote.weight(.medium))
                .foregroundStyle(palette.accent)
                .widgetAccentable()
                .lineLimit(1)
        default:
            Text(model.weekdayLine).font(.footnote).foregroundStyle(palette.secondary).lineLimit(1)
        }
    }

    @ViewBuilder private var middle: some View {
        if case .day(let occasion) = model.line {
            Text(model.strings.name(occasion))
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(palette.accent)
                .widgetAccentable()
                .lineLimit(2)
                .minimumScaleFactor(0.6)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                Text(model.dayNumber)
                    .font(.system(size: 46, weight: .semibold))
                    .lineLimit(1)
                Text(model.monthYear)
                    .font(.system(size: 16, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
    }

    @ViewBuilder private var bottom: some View {
        switch model.line {
        case .day:
            Text(model.hijriFull).font(.footnote).foregroundStyle(palette.secondary).lineLimit(1)
                .minimumScaleFactor(0.8)
        case .season(let occasion, let index) where occasion.fixedLength != nil:
            SeasonSegments(done: index, total: occasion.fixedLength ?? 10, palette: palette)
        case .season, .upcoming:
            if let next = model.state.next, model.config.showOccasion {
                Text(model.strings.upcoming(next))
                    .font(.footnote.weight(next.days == 1 ? .semibold : .medium))
                    .foregroundStyle(palette.accent)
                    .widgetAccentable()
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
        case .none:
            if model.config.showGregorian {
                Text(formatGregorianDayMonth(model.state.date, lang: model.lang))
                    .font(.footnote).foregroundStyle(palette.tertiary)
            }
        }
    }
}

// MARK: المتوسطة

@available(iOS 17.0, *)
private struct HijriMediumView: View {
    let model: HijriModel
    let palette: WidgetPalette

    var body: some View {
        HStack(spacing: 16) {
            VStack(spacing: 2) {
                Text(model.dayNumber)
                    .font(.system(size: 44, weight: .semibold))
                    .lineLimit(1)
                Text(model.monthYear)
                    .font(.system(size: 15, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(model.weekdayLine)
                    .font(.caption)
                    .foregroundStyle(palette.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .multilineTextAlignment(.center)
            .frame(width: 118)

            Rectangle().fill(palette.track).frame(width: 1)

            VStack(alignment: .leading, spacing: 4) { side }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private var side: some View {
        switch model.line {
        case .day(let occasion):
            Text(model.strings.today).font(.caption).foregroundStyle(palette.secondary)
            Text(model.strings.name(occasion))
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(palette.accent)
                .widgetAccentable()
                .lineLimit(2)
                .minimumScaleFactor(0.6)
            if let after = model.afterCurrent {
                Text(after).font(.subheadline).foregroundStyle(palette.secondary).lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        case .season(let occasion, let index):
            Text(model.strings.name(occasion))
                .font(.system(size: 20, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let total = occasion.fixedLength {
                Text(model.strings.dayOf(index, total: total))
                    .font(.footnote).foregroundStyle(palette.secondary)
                SeasonSegments(done: index, total: total, palette: palette).padding(.vertical, 4)
            } else {
                Text(model.strings.dayIn(index, occasion))
                    .font(.footnote).foregroundStyle(palette.secondary).lineLimit(1)
            }
            if let after = model.afterCurrent {
                Text(after)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(palette.accent)
                    .widgetAccentable()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        case .upcoming(let next):
            Text(model.strings.nextOccasion).font(.caption).foregroundStyle(palette.secondary)
            Text(model.strings.name(next.occasion))
                .font(.system(size: 24, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(model.strings.relative(days: next.days))
                .font(.system(size: next.days == 1 ? 20 : 16, weight: next.days == 1 ? .semibold : .medium))
                .foregroundStyle(palette.accent)
                .widgetAccentable()
                .lineLimit(1)
            Text(model.dateLine(next.date)).font(.caption).foregroundStyle(palette.tertiary).lineLimit(1)
        case .none:
            Text(model.weekday).font(.caption).foregroundStyle(palette.secondary)
            if model.config.showGregorian {
                Text(formatGregorianFull(model.state.date, lang: model.lang))
                    .font(.system(size: 20, weight: .semibold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
            }
        }
    }
}

// MARK: الكبيرة

@available(iOS 17.0, *)
private struct HijriLargeView: View {
    let model: HijriModel
    let palette: WidgetPalette

    private var columns: Int { 7 }

    /// أول يوم في الأسبوع حسب إعداد المنطقة في الجهاز.
    private var leadingBlanks: Int {
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: model.state.monthStart)
        return (weekday - calendar.firstWeekday + 7) % 7
    }

    private var weekdaySymbols: [String] {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: model.lang)
        let symbols = formatter.veryShortStandaloneWeekdaySymbols ?? []
        guard symbols.count == 7 else { return Array(repeating: "", count: 7) }
        let first = Calendar.current.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    private var rows: [[Int?]] {
        let cells: [Int?] = Array(repeating: nil, count: leadingBlanks) + (1...model.state.monthLength).map { $0 }
        return stride(from: 0, to: cells.count, by: columns).map { start in
            let row = Array(cells[start..<min(start + columns, cells.count)])
            return row + Array(repeating: nil, count: columns - row.count)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(model.monthYear).font(.system(size: 20, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 8)
                if model.config.showGregorian {
                    Text(formatGregorianSpan(model.state, lang: model.lang))
                        .font(.caption).foregroundStyle(palette.tertiary).lineLimit(1).minimumScaleFactor(0.7)
                }
            }

            VStack(spacing: 3) {
                HStack(spacing: 4) {
                    ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                        Text(symbol).font(.caption).foregroundStyle(palette.tertiary).frame(maxWidth: .infinity)
                    }
                }
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 4) {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, day in
                            cell(day)
                        }
                    }
                    .frame(maxHeight: .infinity)
                }
            }
            .frame(maxHeight: .infinity)

            if let text = footer {
                Rectangle().fill(palette.track).frame(height: 1)
                HStack(alignment: .firstTextBaseline) {
                    Text(text.leading).font(.subheadline).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 8)
                    Text(text.trailing)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(palette.accent)
                        .widgetAccentable()
                        .lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var footer: (leading: String, trailing: String)? {
        let strings = model.strings
        switch model.line {
        case .day(let occasion):
            return (strings.name(occasion), strings.today)
        case .season(let occasion, let index):
            return (strings.name(occasion), strings.dayInSeason(index, occasion))
        case .upcoming(let next):
            return ("\(strings.nextOccasion): \(strings.name(next.occasion))", strings.relative(days: next.days))
        case .none:
            return nil
        }
    }

    @ViewBuilder
    private func cell(_ day: Int?) -> some View {
        if let day {
            let isToday = day == model.state.hijri.day
            let occasion = model.state.occasion(onHijriDay: day)
            let marked = !isToday && model.config.showOccasion && occasion.map { !$0.isSeason } == true
            VStack(spacing: 0) {
                Text(model.strings.number(day))
                    .font(.system(size: 15, weight: isToday ? .bold : .medium))
                if model.config.showGregorian {
                    Text(model.strings.number(Calendar.current.component(.day, from: model.state.gregorian(forHijriDay: day))))
                        .font(.system(size: 10.5))
                        .foregroundStyle(isToday && palette.isFullColor ? AnyShapeStyle(palette.background.opacity(0.72)) : AnyShapeStyle(palette.tertiary))
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(isToday && palette.isFullColor ? palette.background : palette.primary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                // في غير الوضع الملوّن يرسم النظام الخلفية والنص بلون واحد، فاليوم بخلفية خفيفة.
                if isToday {
                    RoundedRectangle(cornerRadius: 9)
                        .fill(palette.isFullColor ? palette.accent : palette.highlight)
                        .widgetAccentable()
                } else if marked {
                    RoundedRectangle(cornerRadius: 9).fill(palette.highlight)
                }
            }
        } else {
            Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

// MARK: شاشة القفل

@available(iOS 17.0, *)
private struct HijriRectangularView: View {
    let model: HijriModel

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Label(model.hijriFull, systemImage: "moon")
                .font(.headline)
                .widgetAccentable()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(model.weekdayLine).foregroundStyle(.secondary).lineLimit(1)
            if let line = rectangularOccasion {
                Text(line).lineLimit(1).minimumScaleFactor(0.8)
            }
        }
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var rectangularOccasion: String? {
        if case .season(let occasion, let index) = model.line {
            let day = model.strings.dayInSeason(index, occasion)
            return occasion.fixedLength == nil ? day : "\(model.strings.name(occasion)) · \(day)"
        }
        return model.shortOccasion
    }
}

@available(iOS 17.0, *)
private struct HijriCircularView: View {
    let model: HijriModel

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                if model.config.circle == .countdown, model.config.showOccasion, let next = model.state.next,
                   model.state.current == nil {
                    Text(model.strings.number(next.days))
                        .font(.system(size: 22, weight: .semibold))
                        .widgetAccentable()
                    Text(model.strings.name(next.occasion))
                        .font(.system(size: 11))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                } else {
                    Text(model.dayNumber)
                        .font(.system(size: 26, weight: .semibold))
                        .widgetAccentable()
                    Text(model.month)
                        .font(.system(size: 12))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            .padding(.horizontal, 6)
        }
    }
}

@available(iOS 17.0, *)
private struct HijriInlineView: View {
    let model: HijriModel

    var body: some View {
        Label("\(model.weekday) \(model.hijriFull)", systemImage: "moon")
    }
}

/// «الاثنين ١٤ ديسمبر ٢٠٢٦» بلا اسم اليوم: «١٤ ديسمبر ٢٠٢٦».
func formatGregorianFull(_ date: Date, lang: String) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: lang)
    formatter.setLocalizedDateFormatFromTemplate("dMMMMy")
    return convertNumbers(formatter.string(from: date), languageCode: lang)
}
