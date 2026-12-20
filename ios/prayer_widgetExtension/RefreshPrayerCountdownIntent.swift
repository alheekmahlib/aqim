import ActivityKit
import AppIntents
import Foundation

/// Runs in the app process; boundary snapshots are saved when Flutter syncs.
@available(iOS 17.0, *)
struct RefreshPrayerCountdownIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Refresh prayer countdown"
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        let now = Date().timeIntervalSince1970 * 1000
        let entries = UserDefaults.standard.array(forKey: "prayerCountdownBoundaries") as? [[String: Any]] ?? []
        guard let entry = entries.last(where: {
            (($0["at"] as? NSNumber)?.doubleValue ?? .infinity) <= now
        }), let nextAt = (entry["nextAt"] as? NSNumber)?.doubleValue,
              nextAt > now,
              let previousAt = (entry["prevAt"] as? NSNumber)?.doubleValue else {
            return .result()
        }
        for activity in Activity<PrayerCountdownAttributes>.activities {
            var state = PrayerCountdownAttributes.ContentState(
                nextName: entry["nextName"] as? String ?? "",
                nextAt: Date(timeIntervalSince1970: nextAt / 1000),
                nextTimeText: entry["nextTime"] as? String ?? "",
                prevName: entry["prevName"] as? String ?? "",
                prevAt: Date(timeIntervalSince1970: previousAt / 1000),
                nextLabel: entry["nextLabel"] as? String,
                refreshLabel: activity.content.state.refreshLabel
            )
            state.attachIqama(from: entry)
            state.attachFollowing(from: entries)
            await activity.update(ActivityContent(state: state, staleDate: state.nextAt))
        }
        return .result()
    }
}

// Compiled into both the app and the extension, each against its own copy of
// PrayerCountdownAttributes.
extension PrayerCountdownAttributes.ContentState {
    /// Fills the segment that starts at nextAt from Flutter's boundary snapshot.
    mutating func attachFollowing(from entries: [[String: Any]]) {
        let end = nextAt.timeIntervalSince1970 * 1000
        guard let entry = entries.first(where: {
            abs((($0["at"] as? NSNumber)?.doubleValue ?? -.infinity) - end) < 1000
        }), let at = (entry["nextAt"] as? NSNumber)?.doubleValue else { return }
        thenName = entry["nextName"] as? String
        thenAt = Date(timeIntervalSince1970: at / 1000)
        thenTimeText = entry["nextTime"] as? String
        thenLabel = entry["nextLabel"] as? String
        thenIqamaAt = millisDate(entry["iqamaAt"])
        thenIqamaTimeText = entry["iqamaTime"] as? String
    }

    /// The iqama of the prayer at prevAt, from one boundary snapshot.
    mutating func attachIqama(from entry: [String: Any]) {
        prevTimeText = entry["prevTime"] as? String
        iqamaAt = millisDate(entry["iqamaAt"])
        iqamaTimeText = entry["iqamaTime"] as? String
        iqamaLabel = entry["iqamaLabel"] as? String
    }

    private func millisDate(_ value: Any?) -> Date? {
        guard let millis = (value as? NSNumber)?.doubleValue, millis > 0 else { return nil }
        return Date(timeIntervalSince1970: millis / 1000)
    }
}
