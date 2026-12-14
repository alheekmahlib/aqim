import UserNotifications
import XCTest

@testable import Runner

final class NotificationWindowSchedulerTests: XCTestCase {
  typealias Plan = NotificationWindowPlan
  typealias Pending = NotificationWindowPendingRequest

  let now = 1_800_000_000_000
  let minute = 60_000

  // MARK: - Helpers

  func entry(_ id: Int, at fireAt: Int, hash: String = "h") -> Plan.Entry {
    Plan.Entry(
      id: id, fireAt: fireAt, kind: "adhan", title: "t\(id)", subtitle: nil,
      body: "b\(id)", sound: "aqsa_athan.aiff", payload: "{\"id\":\(id)}", hash: hash)
  }

  func plan(
    _ entries: [Plan.Entry],
    reminder: Bool = true,
    capacity: Int = 60
  ) -> Plan {
    Plan(
      version: 1,
      signature: "sig",
      planUntil: now + 35 * 24 * 60 * minute,
      capacity: capacity,
      managedIdRanges: [[1000, 1199], [20000, 21999]],
      openAppReminder: reminder
        ? Plan.OpenAppReminder(
          id: 21000, title: "open", subtitle: nil, body: "please", sound: nil, payload: "open")
        : nil,
      entries: entries)
  }

  /// 100 عنصر، كل 10 دقائق ابتداءً من بعد ساعة.
  func manyEntries(_ count: Int = 100) -> [Plan.Entry] {
    (0..<count).map { i in entry(20000 + i, at: now + 60 * minute + i * 10 * minute) }
  }

  func pendingMatching(_ changes: NotificationWindowChanges) -> [Pending] {
    changes.desired.map { Pending(identifier: "\($0.id)", planHash: $0.planHash) }
  }

  // MARK: - Capacity

  func testCapacityLimitsWindowToCapacityIncludingReminder() {
    let p = plan(manyEntries())
    let changes = NotificationWindowScheduler.computeChanges(
      plan: p, pending: [], now: now, capacity: 60)
    XCTAssertEqual(changes.desired.count, 60)
    XCTAssertEqual(changes.add.count, 60)
    XCTAssertEqual(changes.desired.filter { $0.kind == "openApp" }.count, 1)
    // أقرب 59 عنصراً بالترتيب.
    XCTAssertEqual(changes.desired.prefix(59).map(\.id), Array(20000..<20059))
    XCTAssertEqual(changes.scheduledUntil, p.entries[58].fireAt)
  }

  func testCapacityWithoutReminderUsesAllSlotsForEntries() {
    let changes = NotificationWindowScheduler.computeChanges(
      plan: plan(manyEntries(), reminder: false), pending: [], now: now, capacity: 60)
    XCTAssertEqual(changes.desired.count, 60)
    XCTAssertFalse(changes.desired.contains { $0.kind == "openApp" })
  }

  func testUnsortedInputIsOrderedByFireAt() {
    let entries = [entry(20002, at: now + 30 * minute), entry(20001, at: now + 10 * minute),
                   entry(20003, at: now + 20 * minute)]
    let changes = NotificationWindowScheduler.computeChanges(
      plan: plan(entries, reminder: false), pending: [], now: now, capacity: 2)
    XCTAssertEqual(changes.desired.map(\.id), [20001, 20003])
  }

  // MARK: - Remove before add

  func testRemovalsThenAdditionsNeverExceedSystemLimit() {
    // نافذة قديمة ممتلئة بنسخة مختلفة من الخطة + 4 منشورات غير مُدارة.
    let oldPending =
      (0..<60).map { Pending(identifier: "\(20000 + $0)", planHash: "old") }
      + (0..<4).map { Pending(identifier: "post_\($0)", planHash: nil) }
    XCTAssertEqual(oldPending.count, NotificationWindowScheduler.systemLimit)

    let changes = NotificationWindowScheduler.computeChanges(
      plan: plan(manyEntries()), pending: oldPending, now: now, capacity: 60)

    var count = oldPending.count
    count -= changes.removeIdentifiers.count  // الحذف أولاً
    XCTAssertLessThanOrEqual(count, NotificationWindowScheduler.systemLimit)
    for _ in changes.add {  // ثم الإضافة واحدة واحدة
      count += 1
      XCTAssertLessThanOrEqual(count, NotificationWindowScheduler.systemLimit)
    }
    XCTAssertEqual(count, 64)
  }

  func testSecondRunIsNoOp() {
    let p = plan(manyEntries())
    let first = NotificationWindowScheduler.computeChanges(
      plan: p, pending: [], now: now, capacity: 60)
    let second = NotificationWindowScheduler.computeChanges(
      plan: p, pending: pendingMatching(first), now: now, capacity: 60)
    XCTAssertTrue(second.removeIdentifiers.isEmpty)
    XCTAssertTrue(second.add.isEmpty)
  }

  func testWindowSlidesAfterTimePasses() {
    let p = plan(manyEntries())
    let first = NotificationWindowScheduler.computeChanges(
      plan: p, pending: [], now: now, capacity: 60)
    // بعد ساعتين: فاتت 7 عناصر (أُطلقت فلم تعد مؤجلة)، والنافذة تتقدم.
    let later = now + 120 * minute
    let stillPending = pendingMatching(first).filter { pending in
      first.desired.first { "\($0.id)" == pending.identifier }!.fireAt > later
    }
    let second = NotificationWindowScheduler.computeChanges(
      plan: p, pending: stillPending, now: later, capacity: 60)
    // التذكير القديم يُستبدل بآخر في موعد جديد، و7 عناصر جديدة تُضاف.
    XCTAssertEqual(second.removeIdentifiers, ["21000"])
    XCTAssertEqual(second.add.filter { $0.kind != "openApp" }.count, 7)
    XCTAssertEqual(second.desired.count, 60)
  }

  // MARK: - Unmanaged ids

  func testUnmanagedIdsAreNeverTouched() {
    let pending = [
      Pending(identifier: "5", planHash: nil),
      Pending(identifier: "999", planHash: "x"),
      Pending(identifier: "1200", planHash: nil),
      Pending(identifier: "22000", planHash: nil),
      Pending(identifier: "post_42", planHash: nil),
      Pending(identifier: "020001", planHash: nil),  // ليس الصيغة القانونية "\(id)"
      Pending(identifier: "1000", planHash: nil),  // مُدار وغير مطلوب
      Pending(identifier: "21500", planHash: nil),  // مُدار وغير مطلوب
    ]
    let changes = NotificationWindowScheduler.computeChanges(
      plan: plan(manyEntries(3)), pending: pending, now: now, capacity: 60)
    XCTAssertEqual(Set(changes.removeIdentifiers), ["1000", "21500"])
  }

  func testEntriesOutsideManagedRangesAreNotScheduled() {
    let changes = NotificationWindowScheduler.computeChanges(
      plan: plan([entry(500, at: now + minute), entry(20000, at: now + 2 * minute)],
                 reminder: false),
      pending: [], now: now, capacity: 60)
    XCTAssertEqual(changes.desired.map(\.id), [20000])
  }

  // MARK: - Hash change

  func testHashChangeReplacesRequest() {
    let original = plan([entry(20000, at: now + minute, hash: "a"),
                         entry(20001, at: now + 2 * minute, hash: "a")], reminder: false)
    let first = NotificationWindowScheduler.computeChanges(
      plan: original, pending: [], now: now, capacity: 60)

    let edited = plan([entry(20000, at: now + minute, hash: "a"),
                       entry(20001, at: now + 2 * minute, hash: "b")], reminder: false)
    let second = NotificationWindowScheduler.computeChanges(
      plan: edited, pending: pendingMatching(first), now: now, capacity: 60)
    XCTAssertEqual(second.removeIdentifiers, ["20001"])
    XCTAssertEqual(second.add.map(\.id), [20001])
  }

  func testFireAtChangeReplacesRequestEvenWithSameHash() {
    let first = NotificationWindowScheduler.computeChanges(
      plan: plan([entry(20000, at: now + minute)], reminder: false),
      pending: [], now: now, capacity: 60)
    let second = NotificationWindowScheduler.computeChanges(
      plan: plan([entry(20000, at: now + 3 * minute)], reminder: false),
      pending: pendingMatching(first), now: now, capacity: 60)
    XCTAssertEqual(second.removeIdentifiers, ["20000"])
    XCTAssertEqual(second.add.map(\.fireAt), [now + 3 * minute])
  }

  func testPendingWithoutPlanHashIsReplaced() {
    // طلب أنشأته flutter_local_notifications بالمعرّف نفسه قبل الانتقال.
    let changes = NotificationWindowScheduler.computeChanges(
      plan: plan([entry(20000, at: now + minute)], reminder: false),
      pending: [Pending(identifier: "20000", planHash: nil)], now: now, capacity: 60)
    XCTAssertEqual(changes.removeIdentifiers, ["20000"])
    XCTAssertEqual(changes.add.map(\.id), [20000])
  }

  // MARK: - Past entries

  func testPastAndImminentEntriesAreSkipped() {
    let entries = [
      entry(20000, at: now - minute),
      entry(20001, at: now),
      entry(20002, at: now + 4_000),
      entry(20003, at: now + 5_000),
      entry(20004, at: now + 6_000),
    ]
    let changes = NotificationWindowScheduler.computeChanges(
      plan: plan(entries, reminder: false),
      pending: [Pending(identifier: "20000", planHash: "h@\(now - minute)")],
      now: now, capacity: 60)
    XCTAssertEqual(changes.desired.map(\.id), [20004])
    XCTAssertEqual(changes.removeIdentifiers, ["20000"])
  }

  func testDuplicateEntryIdsKeepEarliest() {
    let changes = NotificationWindowScheduler.computeChanges(
      plan: plan([entry(20000, at: now + 2 * minute), entry(20000, at: now + minute)],
                 reminder: false),
      pending: [], now: now, capacity: 60)
    XCTAssertEqual(changes.desired.map(\.fireAt), [now + minute])
  }

  // MARK: - Open-app reminder

  func testOpenAppReminderFollowsLastSelectedEntry() {
    let p = plan(manyEntries())
    let changes = NotificationWindowScheduler.computeChanges(
      plan: p, pending: [], now: now, capacity: 10)
    let reminder = changes.desired.last!
    XCTAssertEqual(reminder.id, 21000)
    XCTAssertEqual(reminder.kind, "openApp")
    XCTAssertEqual(reminder.fireAt, p.entries[8].fireAt + 5 * minute)
    XCTAssertEqual(changes.scheduledUntil, p.entries[8].fireAt)
  }

  func testOpenAppReminderAfterLastEntryWhenPlanFitsWindow() {
    let p = plan(manyEntries(5))
    let changes = NotificationWindowScheduler.computeChanges(
      plan: p, pending: [], now: now, capacity: 60)
    XCTAssertEqual(changes.desired.count, 6)
    XCTAssertEqual(changes.desired.last!.fireAt, p.entries[4].fireAt + 5 * minute)
  }

  func testOpenAppReminderWhenPlanIsExhausted() {
    // آخر عنصر فات قبل دقيقتين: التذكير بعد 3 دقائق.
    let recent = plan([entry(20000, at: now - 2 * minute)])
    let changes = NotificationWindowScheduler.computeChanges(
      plan: recent, pending: [], now: now, capacity: 60)
    XCTAssertEqual(changes.desired.map(\.id), [21000])
    XCTAssertEqual(changes.desired.first!.fireAt, now + 3 * minute)
    XCTAssertNil(changes.scheduledUntil)

    // فات قبل ساعة: لا تذكير، ويُحذف أي تذكير قديم.
    let old = plan([entry(20000, at: now - 60 * minute)])
    let none = NotificationWindowScheduler.computeChanges(
      plan: old, pending: [Pending(identifier: "21000", planHash: "x")], now: now, capacity: 60)
    XCTAssertTrue(none.desired.isEmpty)
    XCTAssertEqual(none.removeIdentifiers, ["21000"])
  }

  func testEmptyPlanRemovesAllManaged() {
    let pending = [Pending(identifier: "20000", planHash: "x"),
                   Pending(identifier: "1050", planHash: nil),
                   Pending(identifier: "7", planHash: nil)]
    let changes = NotificationWindowScheduler.computeChanges(
      plan: plan([]), pending: pending, now: now, capacity: 60)
    XCTAssertTrue(changes.desired.isEmpty)
    XCTAssertEqual(Set(changes.removeIdentifiers), ["20000", "1050"])
  }

  func testZeroCapacitySchedulesNothing() {
    let changes = NotificationWindowScheduler.computeChanges(
      plan: plan(manyEntries()), pending: [], now: now, capacity: 0)
    XCTAssertTrue(changes.desired.isEmpty)
  }

  // MARK: - Request shape (flutter_local_notifications compatibility)

  func testRequestCarriesFlutterLocalNotificationsKeys() {
    let changes = NotificationWindowScheduler.computeChanges(
      plan: plan([entry(20000, at: now + minute)]), pending: [], now: now, capacity: 60)
    let request = NotificationWindowScheduler.makeRequest(changes.desired[0])
    let info = request.content.userInfo
    XCTAssertEqual(request.identifier, "20000")
    XCTAssertEqual(info["NotificationId"] as? NSNumber, 20000)
    XCTAssertEqual(info["presentAlert"] as? NSNumber, true)
    XCTAssertEqual(info["presentSound"] as? NSNumber, true)
    XCTAssertEqual(info["presentBadge"] as? NSNumber, true)
    XCTAssertNotNil(info["presentBanner"] as? NSNumber)
    XCTAssertNotNil(info["presentList"] as? NSNumber)
    XCTAssertEqual(info["payload"] as? String, "{\"id\":20000}")
    XCTAssertEqual(info["planHash"] as? String, changes.desired[0].planHash)
    XCTAssertNotNil(request.content.sound)
    let trigger = request.trigger as! UNCalendarNotificationTrigger
    XCTAssertEqual(
      trigger.dateComponents.date,
      Date(timeIntervalSince1970: TimeInterval(now + minute) / 1000))

    let silent = NotificationWindowScheduler.makeRequest(changes.desired[1])
    XCTAssertNil(silent.content.sound)
    XCTAssertEqual(silent.content.userInfo["presentSound"] as? NSNumber, false)
  }

  // MARK: - Plan decoding and refresh delay

  func testDecodesContractJson() throws {
    let json = """
      {"version":1,"signature":"abc","planUntil":1800000000000,"capacity":60,
       "managedIdRanges":[[1000,1199],[20000,21999]],
       "openAppReminder":{"id":21000,"title":"T","subtitle":null,"body":"B","sound":null,"payload":"p"},
       "entries":[{"id":20000,"fireAt":1800000060000,"kind":"adhan","title":"T","body":"B",
                   "sound":"aqsa_athan.aiff","payload":"p","hash":"h"}]}
      """
    let decoded = try NotificationWindowPlan.decode(Data(json.utf8))
    XCTAssertEqual(decoded.entries.first?.id, 20000)
    XCTAssertNil(decoded.entries.first?.subtitle)
    XCTAssertTrue(decoded.isManaged(1199))
    XCTAssertFalse(decoded.isManaged(1200))

    let v2 = json.replacingOccurrences(of: "\"version\":1", with: "\"version\":2")
    XCTAssertThrowsError(try NotificationWindowPlan.decode(Data(v2.utf8)))
  }

  func testStoreRoundTrip() throws {
    let dir = FileManager.default.temporaryDirectory
      .appendingPathComponent(UUID().uuidString, isDirectory: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let data = try JSONEncoder().encode(plan(manyEntries(2)))
    try NotificationWindowStore(directory: dir).save(json: data)
    let reloaded = NotificationWindowStore(directory: dir)
    XCTAssertEqual(reloaded.signature, "sig")
    XCTAssertEqual(reloaded.load()?.entries.count, 2)
    XCTAssertThrowsError(try reloaded.save(json: Data("{}".utf8)))
    XCTAssertEqual(reloaded.load()?.entries.count, 2)
  }

  func testRefreshDelay() {
    let hour: Double = 3600
    XCTAssertEqual(
      NotificationWindowBackgroundTasks.refreshDelay(scheduledUntilMs: nil, nowMs: now), 15 * 60)
    XCTAssertEqual(
      NotificationWindowBackgroundTasks.refreshDelay(
        scheduledUntilMs: now + 4 * 24 * 3_600_000, nowMs: now), 4 * hour)
    XCTAssertEqual(
      NotificationWindowBackgroundTasks.refreshDelay(
        scheduledUntilMs: now + 2 * 3_600_000, nowMs: now), 1 * hour)
    XCTAssertEqual(
      NotificationWindowBackgroundTasks.refreshDelay(scheduledUntilMs: now - 1, nowMs: now),
      15 * 60)
  }
}
