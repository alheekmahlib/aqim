//
//  CustomWidgetViews.swift
//  prayer_widgetExtension
//
//  نمط «مخصّص»: عنصر بارز ثم العناصر التي اختارها المستخدم بترتيبها (WidgetContent.swift).
//

import SwiftUI
import WidgetKit

// MARK: - الصغيرة

struct CustomSmallView: View {
    let schedule: PrayerSchedule
    let palette: WidgetPalette
    let layout: WidgetLayout
    let content: WidgetContent

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            CustomMainView(main: layout.main, size: .small, schedule: schedule, palette: palette)
            Spacer(minLength: 2)
            ForEach(layout.items, id: \.rawValue) { item in
                CustomItemView(item: item, size: .small, schedule: schedule, palette: palette, content: content)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - المتوسطة

/// العنصر البارز وبجانبه الأسطر، ثم الشريط وصف الصلوات بعرض الودجت.
struct CustomMediumView: View {
    let schedule: PrayerSchedule
    let palette: WidgetPalette
    let layout: WidgetLayout
    let content: WidgetContent

    private var rows: [WidgetItem] { layout.items.filter { !$0.isBlock } }
    private var blocks: [WidgetItem] { layout.items.filter(\.isBlock) }

    var body: some View {
        let compact = blocks.contains(.prayers)
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 12) {
                CustomMainView(main: layout.main, size: compact ? .mediumCompact : .medium,
                               schedule: schedule, palette: palette)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !rows.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(rows, id: \.rawValue) { item in
                            CustomItemView(item: item, size: .medium, schedule: schedule,
                                           palette: palette, content: content)
                        }
                    }
                    .frame(maxWidth: 170)
                }
            }
            if !compact && !blocks.isEmpty { Spacer(minLength: 0) }
            ForEach(blocks, id: \.rawValue) { item in
                CustomItemView(item: item, size: .medium, schedule: schedule, palette: palette, content: content)
            }
        }
        // بلا شريط ولا صف صلوات يبقى نصف الودجت فارغاً، فيتوسّط المحتوى عمودياً.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: blocks.isEmpty ? .leading : .topLeading)
    }
}

// MARK: - الكبيرة

struct CustomLargeView: View {
    let schedule: PrayerSchedule
    let palette: WidgetPalette
    let layout: WidgetLayout
    let content: WidgetContent

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            CustomMainView(main: layout.main, size: .large, schedule: schedule, palette: palette)
            ForEach(layout.items, id: \.rawValue) { item in
                CustomItemView(item: item, size: .large, schedule: schedule, palette: palette, content: content)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - العنصر البارز

enum CustomSize {
    case small, medium, mediumCompact, large
}

private struct CustomMainView: View {
    let main: WidgetMainElement
    let size: CustomSize
    let schedule: PrayerSchedule
    let palette: WidgetPalette

    private var lang: String { schedule.lang }

    var body: some View {
        let next = schedule.headline
        switch main {
        case .next:
            VStack(alignment: .leading, spacing: 0) {
                if size != .mediumCompact {
                    Group {
                        if let label = schedule.ramadanLabel {
                            RamadanDayLabel(label: label, palette: palette)
                        } else {
                            HStack(spacing: 6) {
                                PrayerSymbol(kind: next.kind, palette: palette)
                                Text(WidgetText.next.localized(lang))
                                    .font(.footnote)
                                    .foregroundStyle(palette.secondary)
                            }
                        }
                    }
                    .padding(.bottom, 2)
                }
                Text(next.name)
                    .font(.system(size: nameSize, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .widgetAccentable()
                Text(schedule.headlineTime)
                    .font(.subheadline)
                    .foregroundStyle(palette.secondary)
                    .lineLimit(1)
            }
        case .countdown:
            VStack(alignment: .leading, spacing: 0) {
                Text([("\(next.name) \(schedule.headlineTime)"), schedule.ramadanLabel]
                    .compactMap { $0 }.joined(separator: " · "))
                    .font(.footnote)
                    .foregroundStyle(palette.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                countdownText(to: next.date, lang: lang, prefix: false)
                    .font(.system(size: timerSize, weight: .semibold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(palette.accent)
                    .widgetAccentable()
            }
        case .hijri:
            VStack(alignment: .leading, spacing: 0) {
                Text(formatWeekday(schedule.now, lang: lang))
                    .font(.footnote)
                    .foregroundStyle(palette.secondary)
                Text(formatHijriDate(schedule.now, lang: lang))
                    .font(.system(size: nameSize - 4, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .widgetAccentable()
                Text(formatGregorianDayMonth(schedule.now, lang: lang))
                    .font(.subheadline)
                    .foregroundStyle(palette.secondary)
                    .lineLimit(1)
            }
        }
    }

    private var nameSize: CGFloat {
        switch size {
        case .small: return 30
        case .mediumCompact: return 24
        case .medium: return 30
        case .large: return 34
        }
    }

    private var timerSize: CGFloat {
        switch size {
        case .small: return 32
        case .mediumCompact: return 28
        case .medium: return 40
        case .large: return 48
        }
    }
}

// MARK: - العناصر

extension WidgetItem {
    /// يأخذ عرض الودجت كاملاً في المتوسطة بدل عمود الأسطر.
    var isBlock: Bool { self == .progress || self == .prayers }
}

private struct CustomItemView: View {
    let item: WidgetItem
    let size: CustomSize
    let schedule: PrayerSchedule
    let palette: WidgetPalette
    let content: WidgetContent

    private var lang: String { schedule.lang }

    var body: some View {
        switch item {
        case .progress:
            IntervalBar(schedule: schedule, palette: palette)
                .padding(.vertical, 2)
        case .prayers:
            if size == .large {
                VStack(spacing: 0) {
                    ForEach(schedule.prayers, id: \.kind) { prayer in
                        PrayerRow(item: prayer, schedule: schedule, palette: palette)
                    }
                }
            } else {
                HStack(spacing: 4) {
                    ForEach(schedule.prayers, id: \.kind) { prayer in
                        PrayerCell(item: prayer, schedule: schedule, palette: palette)
                    }
                }
            }
        case .countdown:
            row(symbol: "hourglass", label: WidgetText.remaining.localized(lang)) {
                countdownText(to: schedule.headline.date, lang: lang, prefix: false)
                    .monospacedDigit()
                    .foregroundStyle(palette.accent)
                    .widgetAccentable()
                    .multilineTextAlignment(.trailing)
                    // Text(.timer) يتمدد بلا حدّ؛ fixedSize يعطيه عرضاً لا نهائياً فيسقط WidgetRenderer.
                    .frame(maxWidth: 90, alignment: .trailing)
            }
        case .hijri:
            row(symbol: "moon", label: formatHijriDate(schedule.now, lang: lang)) { EmptyView() }
        case .date:
            row(symbol: "calendar",
                label: "\(formatWeekday(schedule.now, lang: lang)) \(formatGregorianDayMonth(schedule.now, lang: lang))") {
                EmptyView()
            }
        case .sunrise:
            timeRow(symbol: PrayerKind.sunrise.symbol, item: schedule.sunrise, highlighted: false)
        case .midnight:
            if let midnight = schedule.midnight {
                timeRow(symbol: "moon", item: midnight, highlighted: false)
            }
        case .lastThird:
            if let lastThird = schedule.lastThird {
                timeRow(symbol: "moon.stars", item: lastThird, highlighted: schedule.isInLastThird)
            }
        case .iqama:
            if let iqama = schedule.iqamaDate(offsets: content.iqamaOffsets) {
                row(symbol: "clock", label: iqamaLabel) {
                    Text(timeText(iqama, lang)).monospacedDigit()
                }
            }
        case .city:
            if !content.city.isEmpty {
                row(symbol: "location.fill", label: content.city) { EmptyView() }
            }
        }
    }

    private var iqamaLabel: String {
        let base = content.iqamaLabel.isEmpty ? (lang == "ar" ? "الإقامة" : "Iqama") : content.iqamaLabel
        return "\(base) \(schedule.next.name)"
    }

    private var fontSize: CGFloat {
        switch size {
        case .small: return 13
        case .medium, .mediumCompact: return 14
        case .large: return 15
        }
    }

    private func timeRow(symbol: String, item: ScheduleItem, highlighted: Bool) -> some View {
        row(symbol: symbol, label: item.name, highlighted: highlighted) {
            Text(timeText(item.date, lang)).monospacedDigit()
        }
    }

    private func row<Value: View>(symbol: String, label: String, highlighted: Bool = false,
                                  @ViewBuilder value: () -> Value) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: fontSize - 2, weight: .semibold))
                .foregroundStyle(palette.accent)
                .widgetAccentable()
                .frame(width: fontSize + 2)
                .accessibilityHidden(true)
            Text(label)
                .foregroundStyle(highlighted ? palette.accent : palette.secondary)
            Spacer(minLength: 4)
            value()
                .foregroundStyle(highlighted ? palette.accent : palette.primary)
        }
        .font(.system(size: fontSize))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
}
