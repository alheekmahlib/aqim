//
//  PrayerWidgetEntryView.swift
//  prayer_widgetExtension
//
//  التصميم المعتمد في docs/plans/2026-12-14-widgets-redesign-brief.md:
//  عنصر بطل واحد (اسم الصلاة القادمة)، ومقاسات مرنة، وخط النظام،
//  ودعم الوضع الملوّن والمُلوَّن بلون المستخدم والشفاف وشاشة القفل.
//

import WidgetKit
import SwiftUI

struct prayer_widgetExtensionEntryView: View {
    var entry: Provider.Entry

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.colorScheme) private var colorScheme

    private var schedule: PrayerSchedule { PrayerSchedule(entry: entry) }
    private var config: ConfigurationAppIntent { entry.configuration }
    private var lang: String { entry.appLanguage }

    private var palette: WidgetPalette {
        .make(appearance: entry.appearance, colorScheme: colorScheme, renderingMode: renderingMode)
    }

    private var layoutDirection: LayoutDirection {
        ["ar", "ur", "fa", "ku"].contains(lang) ? .rightToLeft : .leftToRight
    }

    var body: some View {
        content
            .foregroundStyle(palette.primary)
            .environment(\.layoutDirection, layoutDirection)
            .environment(\.locale, widgetLocale(lang))
            .containerBackground(for: .widget) { palette.background }
    }

    @ViewBuilder
    private var content: some View {
        let s = schedule
        let p = palette
        switch family {
        case .systemSmall:
            switch config.style {
            case .fajr: SmallFajrView(schedule: s, palette: p, showCountdown: config.showCountdown)
            case .minimal: SmallMinimalView(schedule: s, palette: p)
            case .countdown: SmallCountdownView(schedule: s, palette: p)
            case .standard: SmallStandardView(schedule: s, palette: p, showCountdown: config.showCountdown)
            case .custom: CustomSmallView(schedule: s, palette: p, layout: entry.content.small, content: entry.content)
            }
        case .systemMedium:
            switch config.style {
            case .minimal: MediumMinimalView(schedule: s, palette: p)
            case .countdown: MediumCountdownView(schedule: s, palette: p)
            case .standard, .fajr: MediumStandardView(schedule: s, palette: p, showCountdown: config.showCountdown)
            case .custom: CustomMediumView(schedule: s, palette: p, layout: entry.content.medium, content: entry.content)
            }
        case .systemLarge, .systemExtraLarge:
            if config.style == .custom {
                CustomLargeView(schedule: s, palette: p, layout: entry.content.large, content: entry.content)
            } else {
                LargeView(schedule: s, palette: p, showCountdown: config.showCountdown,
                          showHijri: config.showHijri, showExtraTimes: config.showExtraTimes)
            }
        case .accessoryRectangular:
            if config.style == .minimal {
                RectangularRestOfDayView(schedule: s)
            } else {
                RectangularNextView(schedule: s, showCountdown: config.showCountdown)
            }
        case .accessoryCircular:
            CircularView(schedule: s)
        case .accessoryInline:
            InlineView(schedule: s)
        @unknown default:
            MediumStandardView(schedule: s, palette: p, showCountdown: config.showCountdown)
        }
    }
}

// MARK: - مكوّنات مشتركة

func timeText(_ date: Date, _ lang: String, period: Bool = true) -> String {
    formatPrayerTime(date, lang: lang, withPeriod: period)
}

/// «بعد ١:٢٤:٣٧»؛ عدّاد حيّ يحدّثه النظام دون مدخلات في الخط الزمني.
func countdownText(to date: Date, lang: String, prefix: Bool = true) -> Text {
    let timer = Text(date, style: .timer)
    return prefix ? Text(WidgetText.inPrefix.localized(lang) + " ") + timer : timer
}

/// الشريط من الصلاة السابقة إلى القادمة.
///
/// لا يُستعمل ProgressView(timerInterval:) هنا: GeometryReader الداخلي فيه يتلقّى عرضاً غير
/// منتهٍ في بعض تخطيطات الاتجاه من اليمين لليسار (المتوسطة)، فيسقط WidgetRenderer على النظام كله.
/// يتقدّم الشريط مع مدخلات الخط الزمني (كل ٥ دقائق، وكل دقيقة في الساعة الأخيرة).
struct IntervalBar: View {
    let schedule: PrayerSchedule
    let palette: WidgetPalette

    var body: some View {
        FractionBar(fraction: schedule.progress, track: palette.track, fill: palette.accent, accentable: true)
            .accessibilityElement()
            .accessibilityValue(Text("\(Int((schedule.progress * 100).rounded()))%"))
    }
}

/// مسار وجزء مملوء منه يبدأ من جهة البداية (اليمين في العربية).
/// الموضع تتولاه ZStack(alignment: .leading) فتعكسه SwiftUI مع الاتجاه، والعرض يحسبه FractionWidthLayout.
struct FractionBar<Track: ShapeStyle, Fill: ShapeStyle>: View {
    var fraction: Double
    var track: Track
    var fill: Fill
    var accentable = false
    var height: CGFloat = 4

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(track)
            FractionWidthLayout(fraction: fraction) {
                Capsule().fill(fill).widgetAccentable(accentable)
            }
        }
        .frame(height: height)
    }
}

/// يأخذ نسبة من العرض المقترح؛ يتجاهل القيم غير المنتهية بدل أن يُسقط WidgetRenderer.
/// يحتاج حاوية تقترح عرضاً محدداً (VStack بمحاذاة leading)؛ مع المحاذاة الوسطى يصله عرض غير محدد.
struct FractionWidthLayout: Layout {
    var fraction: Double

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? max($0, 0) : nil } ?? 0
        let height = proposal.height.flatMap { $0.isFinite ? max($0, 0) : nil } ?? 0
        let clamped = fraction.isFinite ? min(max(fraction, 0), 1) : 0
        return CGSize(width: width * clamped, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard bounds.width.isFinite, bounds.height.isFinite else { return }
        for subview in subviews {
            subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        }
    }
}

struct PrayerSymbol: View {
    let kind: PrayerKind
    let palette: WidgetPalette
    var font: Font = .footnote.weight(.semibold)

    var body: some View {
        Image(systemName: kind.symbol)
            .font(font)
            .foregroundStyle(palette.accent)
            .widgetAccentable()
            .accessibilityHidden(true)
    }
}

// MARK: - الصغيرة

private struct SmallStandardView: View {
    let schedule: PrayerSchedule
    let palette: WidgetPalette
    let showCountdown: Bool

    var body: some View {
        let next = schedule.next
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                PrayerSymbol(kind: next.kind, palette: palette)
                Text(WidgetText.next.localized(schedule.lang))
                    .font(.footnote)
                    .foregroundStyle(palette.secondary)
            }
            Spacer(minLength: 4)
            Text(next.name)
                .font(.system(size: 30, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .widgetAccentable()
            Text(timeText(next.date, schedule.lang))
                .font(.subheadline)
                .foregroundStyle(palette.secondary)
            Spacer(minLength: 4)
            if showCountdown {
                countdownText(to: next.date, lang: schedule.lang)
                    .font(.system(size: 17, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(palette.accent)
                    .widgetAccentable()
                    .padding(.bottom, 6)
            }
            IntervalBar(schedule: schedule, palette: palette)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

private struct SmallFajrView: View {
    let schedule: PrayerSchedule
    let palette: WidgetPalette
    let showCountdown: Bool

    var body: some View {
        let fajr = schedule.fajr
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                PrayerSymbol(kind: .fajr, palette: palette)
                Text("\(fajr.name) \(timeText(fajr.date, schedule.lang))")
                    .font(.footnote)
                    .foregroundStyle(palette.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 4)
            ZStack {
                Circle().stroke(palette.track, lineWidth: 6)
                Circle()
                    .trim(from: 0, to: schedule.nightProgress)
                    .stroke(palette.accent, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .widgetAccentable()
                Group {
                    if showCountdown {
                        countdownText(to: schedule.nextFajrDate, lang: schedule.lang, prefix: false)
                    } else {
                        Text(timeText(fajr.date, schedule.lang, period: false))
                    }
                }
                .font(.system(size: 15, weight: .semibold))
                .monospacedDigit()
                .multilineTextAlignment(.center)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: 58)
            }
            .frame(width: 72, height: 72)
            Spacer(minLength: 4)
            if let lastThird = schedule.lastThird {
                Text("\(lastThird.name) \(timeText(lastThird.date, schedule.lang))")
                    .font(.caption)
                    .foregroundStyle(schedule.isInLastThird ? palette.accent : palette.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct SmallMinimalView: View {
    let schedule: PrayerSchedule
    let palette: WidgetPalette

    var body: some View {
        let next = schedule.next
        VStack(alignment: .leading, spacing: 2) {
            PrayerSymbol(kind: next.kind, palette: palette, font: .title3.weight(.semibold))
            Spacer(minLength: 0)
            Text(next.name)
                .font(.system(size: 34, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .widgetAccentable()
            Text(timeText(next.date, schedule.lang))
                .font(.system(size: 24))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

private struct SmallCountdownView: View {
    let schedule: PrayerSchedule
    let palette: WidgetPalette

    var body: some View {
        let next = schedule.next
        VStack(alignment: .leading, spacing: 0) {
            Text("\(next.name) \(timeText(next.date, schedule.lang))")
                .font(.footnote)
                .foregroundStyle(palette.secondary)
            Spacer(minLength: 4)
            countdownText(to: next.date, lang: schedule.lang, prefix: false)
                .font(.system(size: 38, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(palette.accent)
                .widgetAccentable()
            Spacer(minLength: 4)
            IntervalBar(schedule: schedule, palette: palette)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

// MARK: - المتوسطة

private struct MediumStandardView: View {
    let schedule: PrayerSchedule
    let palette: WidgetPalette
    let showCountdown: Bool

    var body: some View {
        let next = schedule.next
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(next.name)
                    .font(.system(size: 26, weight: .semibold))
                    .lineLimit(1)
                    .widgetAccentable()
                Text(timeText(next.date, schedule.lang))
                    .font(.subheadline)
                    .foregroundStyle(palette.secondary)
                Spacer(minLength: 8)
                if showCountdown {
                    countdownText(to: next.date, lang: schedule.lang)
                        .font(.system(size: 20, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.accent)
                        .widgetAccentable()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .multilineTextAlignment(.trailing)
                        // Text(.timer) يتمدد بلا حدّ؛ fixedSize يعطيه عرضاً لا نهائياً فيسقط WidgetRenderer.
                        .frame(width: 118, alignment: .trailing)
                }
            }
            IntervalBar(schedule: schedule, palette: palette)
            HStack(spacing: 4) {
                ForEach(schedule.prayers, id: \.kind) { item in
                    PrayerCell(item: item, schedule: schedule, palette: palette)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct PrayerCell: View {
    let item: ScheduleItem
    let schedule: PrayerSchedule
    let palette: WidgetPalette

    var body: some View {
        let isNext = schedule.isNext(item)
        let isPassed = schedule.isPassed(item)
        VStack(spacing: 2) {
            Text(item.name)
                .font(.system(size: 12))
                .foregroundStyle(isPassed ? palette.tertiary : (isNext ? palette.primary : palette.secondary))
            Text(timeText(item.date, schedule.lang, period: false))
                .font(.system(size: 15))
                .monospacedDigit()
                .foregroundStyle(isPassed ? palette.tertiary : palette.primary)
        }
        .fontWeight(isNext ? .semibold : .regular)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background {
            if isNext {
                RoundedRectangle(cornerRadius: 10, style: .continuous).fill(palette.highlight)
            }
        }
    }
}

private struct MediumCountdownView: View {
    let schedule: PrayerSchedule
    let palette: WidgetPalette

    var body: some View {
        let next = schedule.next
        VStack(alignment: .leading, spacing: 0) {
            Text("\(next.name) · \(timeText(next.date, schedule.lang))")
                .font(.subheadline)
                .foregroundStyle(palette.secondary)
            Spacer(minLength: 4)
            countdownText(to: next.date, lang: schedule.lang, prefix: false)
                .font(.system(size: 56, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(palette.accent)
                .widgetAccentable()
            Spacer(minLength: 4)
            IntervalBar(schedule: schedule, palette: palette)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

private struct MediumMinimalView: View {
    let schedule: PrayerSchedule
    let palette: WidgetPalette

    var body: some View {
        let next = schedule.next
        let following = upcoming(after: next)
        HStack(alignment: .bottom, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                PrayerSymbol(kind: next.kind, palette: palette, font: .title3.weight(.semibold))
                Spacer(minLength: 0)
                Text(next.name)
                    .font(.system(size: 34, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .widgetAccentable()
                Text(timeText(next.date, schedule.lang))
                    .font(.system(size: 24))
                    .monospacedDigit()
            }
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 6) {
                ForEach(following, id: \.kind) { item in
                    HStack(spacing: 12) {
                        Text(item.name)
                        Spacer(minLength: 0)
                        Text(timeText(item.date, schedule.lang)).monospacedDigit()
                    }
                    .font(.subheadline)
                    .foregroundStyle(palette.secondary)
                }
            }
            .frame(maxWidth: 140)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    /// الصلاتان بعد القادمة، بالدوران إلى الفجر.
    private func upcoming(after next: ScheduleItem) -> [ScheduleItem] {
        let prayers = schedule.prayers
        guard let index = prayers.firstIndex(where: { $0.kind == next.kind }) else { return [] }
        return (1...2).map { prayers[(index + $0) % prayers.count] }
    }
}

// MARK: - الكبيرة

private struct LargeView: View {
    let schedule: PrayerSchedule
    let palette: WidgetPalette
    let showCountdown: Bool
    let showHijri: Bool
    let showExtraTimes: Bool

    var body: some View {
        let next = schedule.next
        let lang = schedule.lang
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(showHijri
                     ? "\(formatWeekday(schedule.now, lang: lang)) \(formatHijriDate(schedule.now, lang: lang))"
                     : formatWeekday(schedule.now, lang: lang))
                    .foregroundStyle(palette.secondary)
                Spacer(minLength: 8)
                Text(formatGregorianDayMonth(schedule.now, lang: lang))
                    .foregroundStyle(palette.tertiary)
            }
            .font(.footnote)
            .lineLimit(1)

            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(next.name)
                        .font(.system(size: 32, weight: .semibold))
                        .lineLimit(1)
                        .widgetAccentable()
                    Text(timeText(next.date, lang))
                        .font(.subheadline)
                        .foregroundStyle(palette.secondary)
                }
                Spacer(minLength: 8)
                if showCountdown {
                    countdownText(to: next.date, lang: lang)
                        .font(.system(size: 20, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.accent)
                        .widgetAccentable()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .multilineTextAlignment(.trailing)
                        // Text(.timer) يتمدد بلا حدّ؛ fixedSize يعطيه عرضاً لا نهائياً فيسقط WidgetRenderer.
                        .frame(width: 118, alignment: .trailing)
                }
            }

            VStack(spacing: 4) {
                IntervalBar(schedule: schedule, palette: palette)
                HStack {
                    Text(schedule.previousName)
                    Spacer()
                    Text(next.name)
                }
                .font(.caption)
                .foregroundStyle(palette.secondary)
            }

            VStack(spacing: 0) {
                ForEach(schedule.items.filter { showExtraTimes || $0.kind.isPrayer }, id: \.kind) { item in
                    PrayerRow(item: item, schedule: schedule, palette: palette)
                }
            }

            if showExtraTimes, let midnight = schedule.midnight, let lastThird = schedule.lastThird {
                Rectangle().fill(palette.track).frame(height: 1)
                HStack {
                    Text("\(midnight.name) \(timeText(midnight.date, lang))")
                    Spacer(minLength: 8)
                    Text("\(lastThird.name) \(timeText(lastThird.date, lang))")
                        .foregroundStyle(schedule.isInLastThird ? palette.accent : palette.secondary)
                }
                .font(.caption)
                .foregroundStyle(palette.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 10)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

struct PrayerRow: View {
    let item: ScheduleItem
    let schedule: PrayerSchedule
    let palette: WidgetPalette

    var body: some View {
        let isNext = schedule.isNext(item)
        let isPassed = schedule.isPassed(item)
        HStack {
            Text(item.name)
            Spacer(minLength: 8)
            Text(timeText(item.date, schedule.lang)).monospacedDigit()
        }
        .font(.system(size: item.kind.isPrayer ? 15 : 13, weight: isNext ? .semibold : .regular))
        .foregroundStyle(isPassed ? palette.tertiary : palette.primary)
        .padding(.horizontal, 10)
        .frame(height: 24)
        .background {
            if isNext {
                RoundedRectangle(cornerRadius: 8, style: .continuous).fill(palette.highlight)
            }
        }
    }
}

// MARK: - شاشة القفل (يرسمها النظام بلون واحد)

private struct RectangularNextView: View {
    let schedule: PrayerSchedule
    let showCountdown: Bool
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    var body: some View {
        let next = schedule.next
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: next.kind.symbol).accessibilityHidden(true)
                Text(next.name).fontWeight(.semibold)
                Text(timeText(next.date, schedule.lang))
            }
            .font(.headline)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            // الشاشة المعتمة تستبدل بالعدّاد نصاً طويلاً («بعد ١٢ ساعة و١١ دقيقة») يُقَصّ،
            // والوقت ظاهر في السطر الأول، فيُخفى العدّاد حتى تستيقظ الشاشة.
            if showCountdown && !isLuminanceReduced {
                countdownText(to: next.date, lang: schedule.lang)
                    .font(.body)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            FractionBar(fraction: schedule.progress, track: .secondary.opacity(0.35), fill: .primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct RectangularRestOfDayView: View {
    let schedule: PrayerSchedule

    var body: some View {
        let prayers = schedule.prayers
        let start = prayers.firstIndex(where: { schedule.isNext($0) }) ?? 0
        let rows = (0..<3).map { prayers[(start + $0) % prayers.count] }
        VStack(alignment: .leading, spacing: 1) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, item in
                HStack {
                    Text(item.name)
                    Spacer(minLength: 4)
                    Text(timeText(item.date, schedule.lang)).monospacedDigit()
                }
                .font(.system(size: 14, weight: index == 0 ? .semibold : .regular))
                .foregroundStyle(index == 0 ? .primary : .secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct CircularView: View {
    let schedule: PrayerSchedule

    var body: some View {
        let next = schedule.next
        Gauge(value: schedule.progress) {
            Image(systemName: next.kind.symbol)
        } currentValueLabel: {
            VStack(spacing: 0) {
                Text(next.name)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(timeText(next.date, schedule.lang, period: false))
                    .font(.system(size: 13))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .gaugeStyle(.accessoryCircularCapacity)
    }
}

private struct InlineView: View {
    let schedule: PrayerSchedule

    var body: some View {
        let next = schedule.next
        Label {
            Text("\(next.name) \(timeText(next.date, schedule.lang))")
        } icon: {
            Image(systemName: next.kind.symbol)
        }
    }
}
