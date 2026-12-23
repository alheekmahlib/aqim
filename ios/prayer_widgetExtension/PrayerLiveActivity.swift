import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

struct PrayerCountdownAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var nextName: String
        var nextAt: Date
        var nextTimeText: String
        var prevName: String
        var prevAt: Date
        var nextLabel: String?
        var refreshLabel: String?
        // The segment after nextAt, so the activity moves on by itself at the
        // prayer time instead of freezing on 0:00 until the app runs again.
        var thenName: String?
        var thenAt: Date?
        var thenTimeText: String?
        var thenLabel: String?
        // Iqama of the prayer that started at prevAt: between that adhan and
        // its iqama the capsule shows the time since the adhan instead.
        var prevTimeText: String?
        var iqamaAt: Date?
        var iqamaTimeText: String?
        var iqamaLabel: String?
        var thenIqamaAt: Date?
        var thenIqamaTimeText: String?
    }

    var nextLabel: String
    var elapsedLabel: String
}

private func countdownRange(to target: Date) -> ClosedRange<Date> {
    let now = Date()
    return now...max(now, target)
}

private func elapsedRange(since start: Date, until end: Date) -> ClosedRange<Date> {
    let now = Date()
    let from = min(now, start)
    return from...max(from, end)
}

// The app language may differ from the device language. Use the translated
// label's first strong script to keep Arabic, Kurdish and Urdu layouts RTL.
private func direction(for text: String) -> LayoutDirection {
    for scalar in text.unicodeScalars {
        switch scalar.value {
        case 0x0590...0x08FF, 0xFB1D...0xFDFF, 0xFE70...0xFEFF:
            return .rightToLeft
        default:
            if CharacterSet.letters.contains(scalar) { return .leftToRight }
        }
    }
    return .leftToRight
}

/// What the activity shows now. Text timers cannot switch targets on their
/// own, so once the next prayer's time has passed (the stale date), any redraw
/// (the screen waking, the lock screen reappearing) shows the following
/// segment instead of a countdown frozen at 0:00, counting up since the
/// prayer that just started.
private struct Shown {
    let label: String
    let name: String
    let at: Date
    let timeText: String
    let prevName: String
    let prevAt: Date
    let prevTimeText: String
    let iqamaAt: Date?
    let iqamaTimeText: String
    let iqamaLabel: String

    /// Between the adhan of prevName and its iqama: the capsule shows that
    /// prayer, the time since its adhan and the iqama time.
    var inIqamaWindow: Bool {
        guard let iqamaAt else { return false }
        let now = Date()
        return now >= prevAt && now < iqamaAt
    }
}

private func shown(_ context: ActivityViewContext<PrayerCountdownAttributes>) -> Shown {
    let state = context.state
    let label = state.nextLabel ?? context.attributes.nextLabel
    if context.isStale || Date() >= state.nextAt,
       let thenName = state.thenName, let thenAt = thenAtAfter(state) {
        return Shown(label: state.thenLabel ?? label, name: thenName, at: thenAt,
                     timeText: state.thenTimeText ?? "", prevName: state.nextName, prevAt: state.nextAt,
                     prevTimeText: state.nextTimeText, iqamaAt: state.thenIqamaAt,
                     iqamaTimeText: state.thenIqamaTimeText ?? "", iqamaLabel: state.iqamaLabel ?? "")
    }
    return Shown(label: label, name: state.nextName, at: state.nextAt,
                 timeText: state.nextTimeText, prevName: state.prevName, prevAt: state.prevAt,
                 prevTimeText: state.prevTimeText ?? "", iqamaAt: state.iqamaAt,
                 iqamaTimeText: state.iqamaTimeText ?? "", iqamaLabel: state.iqamaLabel ?? "")
}

private func thenAtAfter(_ state: PrayerCountdownAttributes.ContentState) -> Date? {
    guard let at = state.thenAt, at > state.nextAt else { return nil }
    return at
}

private extension Color {
    /// يُقرأ عند كل رسم، فيتبع العدّاد القائم تغيير التصميم من التطبيق.
    private static var isAndalus: Bool {
        WidgetAppearance.load(from: sharedWidgetDefaults()).design == .andalus
    }

    static var aqimDeepTeal: Color { isAndalus ? Color(hex: "17242C") : Color(red: 0.01, green: 0.10, blue: 0.13) }
    static var aqimMint: Color { isAndalus ? Color(hex: "FF9A7D") : Color(red: 0.69, green: 0.84, blue: 0.72) }
    static let aqimWhite = Color(red: 0.94, green: 0.97, blue: 0.96)
    static let aqimAmber = Color(red: 0.96, green: 0.80, blue: 0.52)
}

private struct PrayerMark: View {
    var body: some View {
        Image(systemName: "moon.stars.fill")
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Color.aqimMint)
            .accessibilityHidden(true)
    }
}

private struct CountdownTimer: View {
    let target: Date
    var size: CGFloat = 28

    var body: some View {
        Text(timerInterval: countdownRange(to: target), countsDown: true)
            .font(.system(size: size, weight: .semibold, design: .rounded))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .environment(\.layoutDirection, .leftToRight)
    }
}

/// Counts up from [since] (frozen at [until]).
private struct ElapsedTimer: View {
    let since: Date
    let until: Date
    var size: CGFloat = 28

    var body: some View {
        Text(timerInterval: elapsedRange(since: since, until: until), countsDown: false)
            .font(.system(size: size, weight: .semibold, design: .rounded))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .environment(\.layoutDirection, .leftToRight)
    }
}

/// Text timers take all the width they are offered, which left the compact
/// island lopsided. Fit the frame to "0:00:00" or "00:00" instead.
private func timerWidth(seconds: TimeInterval, size: CGFloat) -> CGFloat {
    let digits: CGFloat = seconds >= 3600 ? 5 : 4
    let colons: CGFloat = seconds >= 3600 ? 2 : 1
    return ceil(size * (digits * 0.62 + colons * 0.32)) + 2
}

/// The compact island: the prayer name on one side and its live timer on the
/// other, tinted amber between the adhan and the iqama.
private struct CompactName: View {
    let shown: Shown

    var body: some View {
        Text(shown.inIqamaWindow ? shown.prevName : shown.name)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(shown.inIqamaWindow ? Color.aqimAmber : Color.aqimMint)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            // Keep clear of the island's rounded ends (both sides, so it
            // holds in RTL and LTR alike).
            .padding(.horizontal, 6)
    }
}

private struct CompactTimer: View {
    let shown: Shown
    private let size: CGFloat = 14

    var body: some View {
        Group {
            if shown.inIqamaWindow {
                ElapsedTimer(since: shown.prevAt, until: shown.at, size: size)
                    .foregroundStyle(Color.aqimAmber)
                    .frame(width: timerWidth(seconds: Date().timeIntervalSince(shown.prevAt), size: size))
            } else {
                CountdownTimer(target: shown.at, size: size)
                    .foregroundStyle(Color.aqimMint)
                    .frame(width: timerWidth(seconds: shown.at.timeIntervalSinceNow, size: size))
            }
        }
        .padding(.horizontal, 6)
    }
}

/// «الإقامة ٢:٥٠ م» with a countdown to it.
private struct IqamaRow: View {
    let shown: Shown

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "person.2.fill")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Color.aqimAmber)
                .accessibilityHidden(true)
            Text(shown.iqamaLabel)
                .foregroundStyle(Color.aqimWhite.opacity(0.76))
                .lineLimit(1)
            Text(shown.iqamaTimeText)
                .fontWeight(.semibold)
                .foregroundStyle(Color.aqimWhite)
                .lineLimit(1)
            Spacer(minLength: 4)
            if let iqamaAt = shown.iqamaAt {
                CountdownTimer(target: iqamaAt, size: 13)
                    .foregroundStyle(Color.aqimAmber)
                    .frame(width: 52, alignment: .trailing)
            }
        }
        .font(.caption)
    }
}

/// «مضى على العصر  1:57:20».
private struct ElapsedRow: View {
    let shown: Shown
    let elapsedLabel: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Color.aqimMint)
                .accessibilityHidden(true)
            Text(elapsedLabel)
                .foregroundStyle(Color.aqimWhite.opacity(0.76))
                .lineLimit(1)
            Text(shown.prevName)
                .fontWeight(.semibold)
                .foregroundStyle(Color.aqimWhite)
                .lineLimit(1)
            Spacer(minLength: 4)
            ElapsedTimer(since: shown.prevAt, until: shown.at, size: 13)
                .foregroundStyle(Color.aqimWhite.opacity(0.85))
        }
        .font(.caption)
    }
}

@available(iOS 17.0, *)
struct PrayerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PrayerCountdownAttributes.self) { context in
            let shown = shown(context)
            lockScreenView(context: context, shown: shown)
                .activityBackgroundTint(.aqimDeepTeal)
                .activitySystemActionForegroundColor(.aqimWhite)
                .environment(\.layoutDirection, direction(for: shown.label))
        } dynamicIsland: { context in
            let shown = shown(context)
            let elapsedLabel = context.attributes.elapsedLabel
            let iqama = shown.inIqamaWindow
            let layoutDirection = direction(for: shown.label)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(iqama ? elapsedLabel : shown.label)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(Color.aqimWhite.opacity(0.7))
                            .lineLimit(1)
                        Text(iqama ? shown.prevName : shown.name)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(Color.aqimWhite)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .padding(.leading, 6)
                    .environment(\.layoutDirection, layoutDirection)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(iqama ? shown.prevTimeText : shown.timeText)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(Color.aqimWhite.opacity(0.7))
                            .lineLimit(1)
                        Group {
                            if iqama {
                                ElapsedTimer(since: shown.prevAt, until: shown.at, size: 22)
                                    .foregroundStyle(Color.aqimAmber)
                            } else {
                                CountdownTimer(target: shown.at, size: 22)
                                    .foregroundStyle(Color.aqimMint)
                            }
                        }
                        .frame(width: 92, alignment: .trailing)
                    }
                    .padding(.trailing, 6)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 6) {
                        if iqama {
                            IqamaRow(shown: shown)
                            HStack(spacing: 6) {
                                Text(shown.label)
                                    .foregroundStyle(Color.aqimWhite.opacity(0.7))
                                Text(shown.name).fontWeight(.semibold)
                                    .foregroundStyle(Color.aqimWhite)
                                Text(shown.timeText)
                                    .foregroundStyle(Color.aqimWhite.opacity(0.7))
                                Spacer(minLength: 0)
                            }
                            .font(.caption)
                            .lineLimit(1)
                        } else {
                            ElapsedRow(shown: shown, elapsedLabel: elapsedLabel)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.top, 4)
                    .environment(\.layoutDirection, layoutDirection)
                }
            } compactLeading: {
                CompactName(shown: shown)
            } compactTrailing: {
                CompactTimer(shown: shown)
            } minimal: {
                Image(systemName: iqama ? "person.2.fill" : "moon.stars.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(iqama ? Color.aqimAmber : Color.aqimMint)
                    .accessibilityHidden(true)
            }
            .keylineTint(iqama ? .aqimAmber : .aqimMint)
        }
    }

    private func lockScreenView(context: ActivityViewContext<PrayerCountdownAttributes>, shown: Shown) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.aqimMint.opacity(0.14))
                    PrayerMark()
                }
                .frame(width: 38, height: 38)

                VStack(alignment: .leading, spacing: 3) {
                    Text(shown.label)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.aqimWhite.opacity(0.76))
                        .lineLimit(1)
                    Text(shown.name)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(Color.aqimWhite)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .trailing, spacing: 3) {
                    Text(shown.timeText)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.aqimWhite.opacity(0.84))
                        .lineLimit(1)
                    CountdownTimer(target: shown.at, size: 25)
                        .foregroundStyle(Color.aqimMint)
                        .frame(width: 110, alignment: .trailing)
                }
            }

            Rectangle()
                .fill(Color.aqimWhite.opacity(0.14))
                .frame(height: 1)
                .accessibilityHidden(true)

            if shown.inIqamaWindow {
                IqamaRow(shown: shown)
            }

            HStack(spacing: 6) {
                ElapsedRow(shown: shown, elapsedLabel: context.attributes.elapsedLabel)
                Button(intent: RefreshPrayerCountdownIntent()) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.aqimMint)
                        .frame(width: 44, height: 44)
                        .background(Color.aqimMint.opacity(0.12), in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(context.state.refreshLabel ?? "Refresh"))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}
