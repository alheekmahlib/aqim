//
//  PrayerLogWidget.swift
//  prayer_widgetExtension
//
//  ودجت «سجلّ الصلوات»: يُسجّل المستخدم الصلاة بلمسة بعد أدائها دون فتح التطبيق.
//  التصميم في لوحة التصميم: صفحة «سجلّ الصلوات».
//

import AppIntents
import SwiftUI
import WidgetKit

// MARK: - الإعداد

@available(iOS 17.0, *)
struct PrayerLogConfigurationIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "سجلّ الصلوات" }
    static var description: IntentDescription { "اختر ما تعرضه الأداة." }

    @Parameter(title: "أوقات الصلوات", default: true)
    var showTimes: Bool

    @Parameter(title: "الأسبوع والسلسلة", default: true)
    var showWeek: Bool

    init() {}
}

// MARK: - الخط الزمني

@available(iOS 17.0, *)
struct PrayerLogEntry: TimelineEntry {
    let date: Date
    let schedule: PrayerSchedule
    let store: PrayerLogStore
    let strings: PrayerLogStrings
    let appearance: WidgetAppearance
    let configuration: PrayerLogConfigurationIntent
}

@available(iOS 17.0, *)
struct PrayerLogProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> PrayerLogEntry {
        entry(for: Date(), configuration: PrayerLogConfigurationIntent())
    }

    func snapshot(for configuration: PrayerLogConfigurationIntent, in context: Context) async -> PrayerLogEntry {
        entry(for: Date(), configuration: configuration)
    }

    /// مدخل الآن، وعند كل أذان باقٍ اليوم لتنفتح صلاته، وعند منتصف الليل ليبدأ يوم جديد.
    /// واللمسة والتطبيق يعيدان بناءه متى تغيّر السجلّ.
    func timeline(for configuration: PrayerLogConfigurationIntent, in context: Context) async -> Timeline<PrayerLogEntry> {
        let now = Date()
        let first = entry(for: now, configuration: configuration)
        var entries = [first]
        for prayer in first.schedule.prayers where prayer.date > now {
            entries.append(entry(for: prayer.date, configuration: configuration))
        }
        let calendar = Calendar.current
        if let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) {
            entries.append(entry(for: midnight.addingTimeInterval(1), configuration: configuration))
        }
        return Timeline(entries: entries, policy: .atEnd)
    }

    private func entry(for date: Date, configuration: PrayerLogConfigurationIntent) -> PrayerLogEntry {
        let defaults = sharedWidgetDefaults()
        let lang = defaults?.string(forKey: "appLanguage") ?? "ar"
        return PrayerLogEntry(
            date: date,
            schedule: PrayerSchedule(entry: Provider().createEntry(date: date, configuration: ConfigurationAppIntent())),
            store: PrayerLogStore.load(from: defaults),
            strings: PrayerLogStrings.load(from: defaults, lang: lang),
            appearance: WidgetAppearance.load(from: defaults),
            configuration: configuration
        )
    }
}

@available(iOS 17.0, *)
struct PrayerLogWidget: Widget {
    // لا تُغيّر هذه القيمة بعد النشر: تغييرها يحذف الودجت من شاشات المستخدمين.
    let kind: String = "prayerLogWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: PrayerLogConfigurationIntent.self, provider: PrayerLogProvider()) { entry in
            PrayerLogEntryView(entry: entry)
        }
        .configurationDisplayName("سجلّ الصلوات")
        .description("سجّل صلاتك بعد أدائها بلمسة، وتابع يومك وأسبوعك.")
        .supportedFamilies(aqimWidgetFamilies)
    }
}

// MARK: - النموذج

/// حالة خانة الصلاة، كما في بطاقة «صلواتي اليوم».
enum PrayerSlotState {
    case done, current, missed, locked
}

@available(iOS 17.0, *)
private struct PrayerLogModel {
    let now: Date
    let day: String
    let prayers: [ScheduleItem]
    let store: PrayerLogStore
    let strings: PrayerLogStrings
    let config: PrayerLogConfigurationIntent
    /// آخر صلاة دخل وقتها اليوم؛ لا شيء قبل الفجر.
    let currentIndex: Int?

    init(entry: PrayerLogEntry) {
        now = entry.date
        day = PrayerLogStore.key(for: entry.date)
        prayers = entry.schedule.prayers
        store = entry.store
        strings = entry.strings
        config = entry.configuration
        currentIndex = prayers.lastIndex { $0.date <= entry.date }
    }

    var lang: String { strings.lang }
    var count: Int { store.count(now) }
    var isComplete: Bool { store.isComplete(now) }
    var streak: Int { store.streak(at: now) }
    var countText: String { strings.count(count) }

    func state(_ index: Int) -> PrayerSlotState {
        if store.isDone(now, prayer: index) { return .done }
        if prayers[index].date > now { return .locked }
        return index == currentIndex ? .current : .missed
    }

    func stateText(_ index: Int) -> String {
        switch state(index) {
        case .done: return strings.prayed
        case .current: return strings.now
        case .missed: return strings.notLogged
        case .locked: return strings.notYet
        }
    }

    func time(_ index: Int, withPeriod: Bool) -> String {
        formatPrayerTime(prayers[index].date, lang: lang, withPeriod: withPeriod)
    }

    func accessibilityLabel(_ index: Int) -> String {
        "\(prayers[index].name) \(time(index, withPeriod: true))، \(stateText(index))"
    }

    func intent(_ index: Int) -> TogglePrayerIntent { TogglePrayerIntent(day: day, prayer: index) }

    /// زرّ الصغيرة: الصلاة الحاضرة إن لم تُسجَّل.
    var smallTarget: Int? {
        guard let currentIndex, state(currentIndex) == .current else { return nil }
        return currentIndex
    }

    /// أقرب صلاة لم يدخل وقتها اليوم.
    var nextIndex: Int? { prayers.firstIndex { $0.date > now } }

    /// آخر سبعة أيام، واليوم آخرها.
    var week: [Date] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        return (0..<7).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
    }
}

// MARK: - الواجهة

@available(iOS 17.0, *)
struct PrayerLogEntryView: View {
    let entry: PrayerLogEntry

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.colorScheme) private var colorScheme

    private var palette: WidgetPalette {
        .make(appearance: entry.appearance, colorScheme: colorScheme, renderingMode: renderingMode)
    }

    private var layoutDirection: LayoutDirection {
        ["ar", "ur", "fa", "ku"].contains(entry.strings.lang) ? .rightToLeft : .leftToRight
    }

    var body: some View {
        WidgetFontFit(scale: entry.appearance.fontScale) { content }
            .foregroundStyle(palette.primary)
            .environment(\.layoutDirection, layoutDirection)
            .environment(\.locale, widgetLocale(entry.strings.lang))
            .containerBackground(for: .widget) { palette.backdrop(arcade: family == .systemSmall) }
            .widgetURL(URL(string: "aqim://prayer-log?homeWidget"))
    }

    @ViewBuilder
    private var content: some View {
        let model = PrayerLogModel(entry: entry)
        if model.prayers.count != PrayerLogStore.prayerCount {
            Text(entry.strings.title).widgetFont(.footnote).foregroundStyle(palette.secondary)
        } else {
            switch family {
            case .systemSmall: PrayerLogSmallView(model: model, palette: palette)
            case .systemMedium: PrayerLogMediumView(model: model, palette: palette)
            case .systemLarge, .systemExtraLarge: PrayerLogLargeView(model: model, palette: palette)
            #if os(iOS)
            case .accessoryRectangular: PrayerLogRectangularView(model: model)
            case .accessoryCircular: PrayerLogCircularView(model: model)
            case .accessoryInline: Label("\(model.strings.short) \(model.countText)", systemImage: "checkmark.circle")
            #endif
            @unknown default: PrayerLogSmallView(model: model, palette: palette)
            }
        }
    }
}

/// مربّع الصح. في غير الوضع الملوّن يرسم النظام كل شيء بلون واحد، فالمملوء بخلفية خفيفة.
private struct CheckBox: View {
    let state: PrayerSlotState
    let size: CGFloat
    let palette: WidgetPalette

    var body: some View {
        if palette.andalus != nil {
            box(HorseshoeArchShape()).frame(width: size, height: size * 1.1)
        } else {
            box(RoundedRectangle(cornerRadius: size * 0.34)).frame(width: size, height: size)
        }
    }

    private func box<Box: InsettableShape>(_ shape: Box) -> some View {
        ZStack {
            switch state {
            case .done:
                shape.fill(palette.solid).widgetAccentable()
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.55, weight: .bold))
                    .foregroundStyle(palette.onSolid)
            case .current:
                shape.strokeBorder(palette.accent, lineWidth: 2).widgetAccentable()
            case .missed, .locked:
                shape.strokeBorder(palette.secondary.opacity(0.7), lineWidth: 2)
            }
        }
    }
}

/// خانة لكل صلاة، والمسجَّلة مملوءة.
private struct LogSegments: View {
    let model: PrayerLogModel
    let palette: WidgetPalette

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<PrayerLogStore.prayerCount, id: \.self) { index in
                let done = model.state(index) == .done
                Capsule()
                    .fill(done ? AnyShapeStyle(palette.fill) : AnyShapeStyle(palette.track))
                    .widgetAccentable(done)
            }
        }
        .frame(height: 5)
        .accessibilityHidden(true)
    }
}

/// صلاة تُلمس إن دخل وقتها، وإلا تُعرض باهتة بلا زر.
private struct SlotButton<Label: View>: View {
    let model: PrayerLogModel
    let index: Int
    @ViewBuilder let label: () -> Label

    var body: some View {
        if model.state(index) == .locked {
            label()
                .opacity(0.42)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(model.accessibilityLabel(index))
        } else {
            Button(intent: model.intent(index)) { label() }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(model.accessibilityLabel(index))
                .accessibilityAddTraits(model.state(index) == .done ? .isSelected : [])
        }
    }
}

// MARK: الصغيرة

private struct PrayerLogSmallView: View {
    let model: PrayerLogModel
    let palette: WidgetPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(model.isComplete ? model.strings.complete : model.strings.title)
                .widgetFont(.footnote)
                .foregroundStyle(palette.secondary)
                .lineLimit(1)
                .widgetMinScale(0.8)
            Spacer(minLength: 4)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    let parts = model.strings.countParts
                    if !parts.before.isEmpty { Text(parts.before).widgetFont(15).foregroundStyle(palette.secondary) }
                    Text(model.strings.number(model.count)).widgetFont(40, .semibold)
                    Text(parts.after).widgetFont(15).foregroundStyle(palette.secondary)
                }
                .lineLimit(1)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(model.countText)
                LogSegments(model: model, palette: palette)
            }
            Spacer(minLength: 4)
            bottom.frame(height: 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    @ViewBuilder private var bottom: some View {
        if let index = model.smallTarget {
            Button(intent: model.intent(index)) {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark").widgetFont(13, .bold)
                    Text(model.strings.prayedButton(model.prayers[index].name))
                        .lineLimit(1)
                        .widgetMinScale(0.7)
                }
                .widgetFont(.subheadline, .semibold)
                .foregroundStyle(palette.accent)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(Capsule().strokeBorder(palette.accent, lineWidth: 1.5))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .widgetAccentable()
        } else if model.isComplete {
            if model.streak > 0 {
                Text(model.strings.streakShort(model.streak))
                    .widgetFont(.subheadline, .semibold)
                    .foregroundStyle(palette.accent)
                    .widgetAccentable()
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
        } else if let next = model.nextIndex {
            VStack(alignment: .leading, spacing: 0) {
                Text(model.strings.next).widgetFont(.caption).foregroundStyle(palette.secondary)
                Text("\(model.prayers[next].name) \(model.time(next, withPeriod: true))")
                    .widgetFont(.subheadline, .semibold)
                    .lineLimit(1)
                    .widgetMinScale(0.8)
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
    }
}

// MARK: المتوسطة

private struct PrayerLogMediumView: View {
    let model: PrayerLogModel
    let palette: WidgetPalette

    var body: some View {
        VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(model.isComplete ? model.strings.complete : model.strings.title)
                    .widgetFont(.subheadline, .semibold)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(model.isComplete && model.streak > 0 ? model.strings.streakShort(model.streak) : model.countText)
                    .widgetFont(.subheadline, .semibold)
                    .foregroundStyle(palette.accent)
                    .widgetAccentable()
                    .lineLimit(1)
            }
            HStack(spacing: 4) {
                ForEach(0..<PrayerLogStore.prayerCount, id: \.self) { index in
                    SlotButton(model: model, index: index) { column(index) }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func column(_ index: Int) -> some View {
        let state = model.state(index)
        return VStack(spacing: 4) {
            CheckBox(state: state, size: 26, palette: palette)
            Text(model.prayers[index].name)
                .widgetFont(13, .semibold)
                .lineLimit(1)
                .widgetMinScale(0.7)
            if model.config.showTimes {
                Text(model.time(index, withPeriod: false))
                    .widgetFont(11)
                    .foregroundStyle(state == .current ? palette.accent : palette.secondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background {
            if state == .current { RoundedRectangle(cornerRadius: 14).fill(palette.highlight) }
        }
        .contentShape(RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: الكبيرة

private struct PrayerLogLargeView: View {
    let model: PrayerLogModel
    let palette: WidgetPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                ring
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(model.isComplete ? model.strings.complete : model.strings.title)
                        if !model.isComplete {
                            Text(model.countText).foregroundStyle(palette.accent).widgetAccentable()
                        }
                    }
                    .widgetFont(17, .semibold)
                    .lineLimit(1)
                    .widgetMinScale(0.8)
                    if model.config.showWeek, model.streak > 0 {
                        Text(model.strings.streak(model.streak))
                            .widgetFont(.caption)
                            .foregroundStyle(model.isComplete ? palette.accent : palette.secondary)
                            .lineLimit(1)
                    }
                }
            }

            VStack(spacing: 4) {
                ForEach(0..<PrayerLogStore.prayerCount, id: \.self) { index in
                    SlotButton(model: model, index: index) { row(index) }
                }
            }

            Spacer(minLength: 0)

            if model.config.showWeek { week }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var ring: some View {
        ZStack {
            let done = Double(model.count) / Double(PrayerLogStore.prayerCount)
            if let paint = palette.andalus {
                StoneRing(fraction: done, paint: paint, stones: 20, thickness: 7)
            } else {
                Circle().stroke(palette.track, lineWidth: 5)
                Circle()
                    .trim(from: 0, to: done)
                    .stroke(palette.accent, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .widgetAccentable()
            }
        }
        .frame(width: 44, height: 44)
        .accessibilityHidden(true)
    }

    private func row(_ index: Int) -> some View {
        let state = model.state(index)
        return HStack(spacing: 10) {
            CheckBox(state: state, size: 22, palette: palette)
            Text(model.prayers[index].name)
                .widgetFont(14, .semibold)
                .lineLimit(1)
            Spacer(minLength: 6)
            Text(model.stateText(index))
                .widgetFont(.caption)
                .foregroundStyle(state == .current ? palette.accent : palette.secondary)
                .lineLimit(1)
            if model.config.showTimes {
                Text(model.time(index, withPeriod: true))
                    .widgetFont(.caption)
                    .foregroundStyle(palette.tertiary)
                    .lineLimit(1)
                    .frame(minWidth: 52, alignment: .trailing)
            }
        }
        .padding(.horizontal, 8)
        .widgetFrame(height: 32, share: 0.5)
        .background {
            if state == .current { RoundedRectangle(cornerRadius: 10).fill(palette.highlight) }
        }
        .contentShape(RoundedRectangle(cornerRadius: 10))
    }

    private var week: some View {
        let days = model.week
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: model.lang)
        formatter.dateFormat = "EEEEE"
        return VStack(alignment: .leading, spacing: 6) {
            Text(model.strings.thisWeek).widgetFont(.caption).foregroundStyle(palette.secondary)
            HStack(spacing: 4) {
                ForEach(Array(days.enumerated()), id: \.offset) { offset, day in
                    let count = model.store.count(day)
                    let full = count == PrayerLogStore.prayerCount
                    let isToday = offset == days.count - 1
                    VStack(spacing: 3) {
                        Text(formatter.string(from: day)).widgetFont(10).foregroundStyle(palette.tertiary)
                        Text(model.strings.number(count))
                            .widgetFont(11, .bold)
                            .foregroundStyle(full && palette.isFullColor ? palette.onSolid
                                             : isToday ? palette.accent : palette.secondary)
                            .frame(maxWidth: .infinity)
                            .widgetFrame(height: 24, share: 0.5)
                            .background {
                                let shape = RoundedRectangle(cornerRadius: 7)
                                if full {
                                    shape.fill(palette.solid).widgetAccentable()
                                } else if isToday {
                                    shape.strokeBorder(palette.accent, lineWidth: 1.5).widgetAccentable()
                                } else {
                                    shape.fill(palette.track.opacity(0.6))
                                }
                            }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }
}

// MARK: شاشة القفل (للعرض فقط: اللمس يفتح التطبيق)

private struct PrayerLogRectangularView: View {
    let model: PrayerLogModel

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label("\(model.strings.short) \(model.countText)", systemImage: "checkmark.circle")
                .font(.headline)
                .widgetAccentable()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            HStack(spacing: 3) {
                ForEach(0..<PrayerLogStore.prayerCount, id: \.self) { index in
                    Capsule().fill(model.state(index) == .done ? AnyShapeStyle(.primary) : AnyShapeStyle(.primary.opacity(0.3)))
                }
            }
            .frame(height: 5)
            .padding(.vertical, 2)
            .accessibilityHidden(true)
            Text(status).font(.subheadline).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var status: String {
        if model.isComplete { return model.strings.complete }
        if let index = model.smallTarget { return "\(model.prayers[index].name) \(model.strings.notLogged)" }
        if let next = model.nextIndex {
            return "\(model.strings.next): \(model.prayers[next].name) \(model.time(next, withPeriod: true))"
        }
        return model.strings.title
    }
}

private struct PrayerLogCircularView: View {
    let model: PrayerLogModel

    var body: some View {
        Gauge(value: Double(model.count), in: 0...Double(PrayerLogStore.prayerCount)) {
            Image(systemName: "checkmark")
        } currentValueLabel: {
            Text("\(model.strings.number(model.count))/\(model.strings.number(PrayerLogStore.prayerCount))")
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .widgetAccentable()
        .accessibilityLabel("\(model.strings.short) \(model.countText)")
    }
}
