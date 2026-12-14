import Foundation
import UserNotifications
import os

/// طلب مؤجل كما يراه الحاسب الخالص: المعرّف ونسخة الخطة التي أنشأته.
struct NotificationWindowPendingRequest: Equatable {
  let identifier: String
  let planHash: String?
}

/// إشعار مطلوب في النافذة، من الخطة أو تذكير "افتح التطبيق".
struct NotificationWindowDesired: Equatable {
  static let openAppKind = "openApp"

  let id: Int
  let fireAt: Int
  let kind: String
  let title: String
  let subtitle: String?
  let body: String
  let sound: String?
  let payload: String
  /// يُقارن بـ userInfo["planHash"] للطلب المؤجل: أي اختلاف يعني استبداله.
  let planHash: String
}

struct NotificationWindowChanges: Equatable {
  /// معرّفات تُحذف أولاً (كلها داخل النطاقات المُدارة).
  let removeIdentifiers: [String]
  /// طلبات تُضاف بعد الحذف، مرتبة زمنياً.
  let add: [NotificationWindowDesired]
  /// كل ما يجب أن يكون مؤجلاً بعد التطبيق، مرتباً زمنياً.
  let desired: [NotificationWindowDesired]
  /// موعد آخر عنصر من الخطة في النافذة (دون تذكير افتح التطبيق).
  let scheduledUntil: Int?
}

struct NotificationWindowTopUpResult {
  let hasPlan: Bool
  let removed: Int
  let added: Int
  let scheduledUntil: Int?
  let planUntil: Int?
  let pendingCount: Int

  var dictionary: [String: Any] {
    [
      "hasPlan": hasPlan,
      "removed": removed,
      "added": added,
      "scheduledUntil": scheduledUntil as Any? ?? NSNull(),
      "planUntil": planUntil as Any? ?? NSNull(),
      "pendingCount": pendingCount,
    ]
  }
}

/// يُبقي نافذة الـ 64 إشعاراً في iOS ممتلئة من الخطة المحفوظة، دون Flutter.
final class NotificationWindowScheduler {
  static let shared = NotificationWindowScheduler()

  /// حد iOS للإشعارات المؤجلة لكل تطبيق.
  static let systemLimit = 64
  /// لا يُجدول ما يقع خلال هذه المهلة؛ قد يفوت قبل أن يصل الطلب للنظام.
  static let minimumLeadMs = 5_000
  /// تذكير "افتح التطبيق" بعد آخر عنصر في النافذة بهذه المدة.
  static let openAppDelayMs = 5 * 60 * 1000

  static let planHashKey = "planHash"
  static let planKindKey = "planKind"
  static let lastScheduledUntilKey = "notification_window.scheduledUntil"

  private let store: NotificationWindowStore
  private let center: UNUserNotificationCenter
  private let queue = DispatchQueue(label: "com.alheekmah.aqimApp.notificationWindow")
  private let logger = Logger(subsystem: "com.alheekmah.aqimApp", category: "NotificationWindow")

  init(
    store: NotificationWindowStore = .shared,
    center: UNUserNotificationCenter = .current()
  ) {
    self.store = store
    self.center = center
  }

  // MARK: - الحساب الخالص

  /// يحسب الفرق بين النافذة المطلوبة وما هو مؤجل الآن.
  /// - المطلوب: عناصر الخطة المُدارة التي موعدها بعد `now + 5s`، أقربها
  ///   أولاً، بعدد `capacity - 1`، ثم تذكير "افتح التطبيق" بعد آخرها بخمس دقائق.
  /// - الحذف: كل مؤجل مُدار ليس مطلوباً أو تغيّر `planHash` الخاص به.
  /// - الإضافة: كل مطلوب غير مؤجل بالنسخة نفسها.
  /// - ما خارج `managedIdRanges` لا يظهر في أي من القائمتين.
  static func computeChanges(
    plan: NotificationWindowPlan,
    pending: [NotificationWindowPendingRequest],
    now: Int,
    capacity: Int
  ) -> NotificationWindowChanges {
    let threshold = now + minimumLeadMs

    var seen = Set<Int>()
    let future = plan.entries
      .filter { $0.fireAt > threshold && plan.isManaged($0.id) }
      .sorted { ($0.fireAt, $0.id) < ($1.fireAt, $1.id) }
      .filter { seen.insert($0.id).inserted }

    let reminder = plan.openAppReminder.flatMap { plan.isManaged($0.id) ? $0 : nil }
    let slots = max(0, capacity - (reminder == nil ? 0 : 1))
    let selected = future.prefix(slots)

    var desired: [NotificationWindowDesired] = selected.map { entry in
      NotificationWindowDesired(
        id: entry.id,
        fireAt: entry.fireAt,
        kind: entry.kind,
        title: entry.title,
        subtitle: entry.subtitle,
        body: entry.body,
        sound: entry.sound,
        payload: entry.payload,
        planHash: "\(entry.hash)@\(entry.fireAt)"
      )
    }

    if let reminder, capacity > 0, !desired.contains(where: { $0.id == reminder.id }) {
      // يُثبَّت على آخر عنصر في النافذة؛ وإن فرغت النافذة فعلى آخر عنصر في
      // الخطة، فيصل التذكير مرة واحدة بعد انتهائها ثم لا يتكرر.
      let anchor = selected.last?.fireAt ?? plan.entries.map(\.fireAt).max()
      if let anchor {
        let fireAt = anchor + openAppDelayMs
        if fireAt > threshold {
          let fingerprint = fnv1a([
            reminder.title, reminder.subtitle ?? "", reminder.body,
            reminder.sound ?? "", reminder.payload,
          ])
          desired.append(
            NotificationWindowDesired(
              id: reminder.id,
              fireAt: fireAt,
              kind: NotificationWindowDesired.openAppKind,
              title: reminder.title,
              subtitle: reminder.subtitle,
              body: reminder.body,
              sound: reminder.sound,
              payload: reminder.payload,
              planHash: "\(NotificationWindowDesired.openAppKind):\(fingerprint)@\(fireAt)"
            )
          )
        }
      }
    }

    let desiredById = Dictionary(uniqueKeysWithValues: desired.map { ($0.id, $0) })

    var remove: [String] = []
    var keptIds = Set<Int>()
    for request in pending {
      guard let id = Int(request.identifier), "\(id)" == request.identifier,
        plan.isManaged(id)
      else { continue }
      if let wanted = desiredById[id], wanted.planHash == request.planHash,
        !keptIds.contains(id)
      {
        keptIds.insert(id)
      } else {
        remove.append(request.identifier)
      }
    }

    let add = desired.filter { !keptIds.contains($0.id) }

    return NotificationWindowChanges(
      removeIdentifiers: remove,
      add: add,
      desired: desired,
      scheduledUntil: selected.last?.fireAt
    )
  }

  /// بصمة ثابتة بين التشغيلات (Hasher في Swift عشوائي لكل تشغيل).
  static func fnv1a(_ parts: [String]) -> String {
    var hash: UInt64 = 0xcbf2_9ce4_8422_2325
    for part in parts {
      for byte in part.utf8 {
        hash ^= UInt64(byte)
        hash = hash &* 0x0000_0100_0000_01b3
      }
      hash ^= 0x1f
      hash = hash &* 0x0000_0100_0000_01b3
    }
    return String(hash, radix: 16)
  }

  // MARK: - بناء الطلب

  /// يبني طلباً يتعرف عليه flutter_local_notifications كأنه من إنشائه
  /// (`isAFlutterLocalNotification`)، فيصل النقر إلى
  /// `NotifyHelper._handleNotificationTap` كما هو.
  static func makeRequest(
    _ item: NotificationWindowDesired,
    presentBanner: Bool = true,
    presentList: Bool = true
  ) -> UNNotificationRequest {
    let content = UNMutableNotificationContent()
    content.title = item.title
    if let subtitle = item.subtitle, !subtitle.isEmpty {
      content.subtitle = subtitle
    }
    content.body = item.body
    let soundName = item.sound.flatMap { $0.isEmpty ? nil : $0 }
    if let soundName {
      content.sound = UNNotificationSound(named: UNNotificationSoundName(soundName))
    }
    content.userInfo = [
      "NotificationId": NSNumber(value: item.id),
      "title": item.title,
      "presentAlert": NSNumber(value: true),
      "presentSound": NSNumber(value: soundName != nil),
      "presentBadge": NSNumber(value: true),
      "presentBanner": NSNumber(value: presentBanner),
      "presentList": NSNumber(value: presentList),
      "payload": item.payload,
      planHashKey: item.planHash,
      planKindKey: item.kind,
    ]

    // لحظة مطلقة: مكونات تقويم بتوقيت UTC مع المنطقة الزمنية، كما تفعل
    // flutter_local_notifications، فلا يتغير الموعد إن تغيرت منطقة الجهاز.
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    let date = Date(timeIntervalSince1970: TimeInterval(item.fireAt) / 1000)
    let components = calendar.dateComponents(
      [.calendar, .timeZone, .year, .month, .day, .hour, .minute, .second],
      from: date
    )
    let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
    return UNNotificationRequest(identifier: "\(item.id)", content: content, trigger: trigger)
  }

  /// قيم العرض الافتراضية التي حفظتها flutter_local_notifications عند
  /// initialize؛ تستعملها المكتبة حين لا يحدد Dart presentBanner/presentList.
  static func persistedPresentationDefaults() -> (banner: Bool, list: Bool) {
    let options = UserDefaults.standard.dictionary(
      forKey: "flutter_local_notifications_presentation_options")
    let banner = (options?["presentBanner"] as? NSNumber)?.boolValue ?? true
    let list = (options?["presentList"] as? NSNumber)?.boolValue ?? true
    return (banner, list)
  }

  // MARK: - التطبيق

  /// موعد آخر عنصر في النافذة بعد آخر تعبئة ناجحة (مللي ثانية).
  var lastScheduledUntil: Int? {
    let value = UserDefaults.standard.object(forKey: Self.lastScheduledUntilKey) as? NSNumber
    return value?.intValue
  }

  /// يملأ النافذة من الخطة المحفوظة: الحذف أولاً، ثم الإضافة، فلا يتجاوز
  /// العدد حد النظام ولو لحظياً. بلا خطة محفوظة لا يفعل شيئاً.
  /// `completion` يُستدعى على طابور خلفي.
  func topUp(completion: ((NotificationWindowTopUpResult) -> Void)? = nil) {
    queue.async { [self] in
      let result = performTopUp()
      completion?(result)
    }
  }

  private func performTopUp() -> NotificationWindowTopUpResult {
    guard let plan = store.load() else {
      let pending = fetchPending()
      return NotificationWindowTopUpResult(
        hasPlan: false, removed: 0, added: 0, scheduledUntil: nil, planUntil: nil,
        pendingCount: pending.count)
    }

    let pending = fetchPending()
    let unmanaged = pending.filter { request in
      guard let id = Int(request.identifier) else { return true }
      return !plan.isManaged(id)
    }.count
    let capacity = min(plan.capacity, Self.systemLimit - unmanaged)
    let now = Int((Date().timeIntervalSince1970 * 1000).rounded())

    let changes = Self.computeChanges(
      plan: plan,
      pending: pending.map(Self.pendingInfo),
      now: now,
      capacity: capacity
    )

    if !changes.removeIdentifiers.isEmpty {
      center.removePendingNotificationRequests(withIdentifiers: changes.removeIdentifiers)
    }
    // قراءة المؤجل بعد الحذف حاجز ترتيب: لا نضيف قبل أن ينفذ الحذف.
    let afterRemoval = fetchPending()
    let room = max(0, Self.systemLimit - afterRemoval.count)
    let toAdd = Array(changes.add.prefix(room))
    if toAdd.count < changes.add.count {
      logger.error(
        "window full: dropped \(changes.add.count - toAdd.count, privacy: .public) furthest requests"
      )
    }

    let defaults = Self.persistedPresentationDefaults()
    let group = DispatchGroup()
    var failures = 0
    let failuresLock = NSLock()
    for item in toAdd {
      group.enter()
      let request = Self.makeRequest(
        item, presentBanner: defaults.banner, presentList: defaults.list)
      center.add(request) { [logger] error in
        if let error {
          logger.error(
            "add \(item.id, privacy: .public) failed: \(error.localizedDescription, privacy: .public)"
          )
          failuresLock.lock()
          failures += 1
          failuresLock.unlock()
        }
        group.leave()
      }
    }
    group.wait()

    if let until = changes.scheduledUntil {
      UserDefaults.standard.set(NSNumber(value: until), forKey: Self.lastScheduledUntilKey)
    } else {
      UserDefaults.standard.removeObject(forKey: Self.lastScheduledUntilKey)
    }

    let finalPending = fetchPending()
    logger.info(
      "topUp removed=\(changes.removeIdentifiers.count, privacy: .public) added=\(toAdd.count - failures, privacy: .public) pending=\(finalPending.count, privacy: .public)"
    )
    return NotificationWindowTopUpResult(
      hasPlan: true,
      removed: changes.removeIdentifiers.count,
      added: toAdd.count - failures,
      scheduledUntil: changes.scheduledUntil,
      planUntil: plan.planUntil,
      pendingCount: finalPending.count
    )
  }

  /// الحالة الحالية دون تعديل: آخر موعد مؤجل من الخطة، ونهاية الخطة،
  /// وعدد كل الطلبات المؤجلة.
  func status(completion: @escaping ([String: Any]) -> Void) {
    queue.async { [self] in
      let pending = fetchPending()
      let scheduledUntil = pending.compactMap { request -> Int? in
        guard request.content.userInfo[Self.planHashKey] != nil,
          (request.content.userInfo[Self.planKindKey] as? String)
            != NotificationWindowDesired.openAppKind,
          let date = (request.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate()
        else { return nil }
        return Int((date.timeIntervalSince1970 * 1000).rounded())
      }.max()
      let plan = store.load()
      let managedCount =
        plan.map { plan in
          pending.filter { Int($0.identifier).map(plan.isManaged) ?? false }.count
        } ?? 0
      completion([
        "scheduledUntil": scheduledUntil as Any? ?? NSNull(),
        "planUntil": plan?.planUntil as Any? ?? NSNull(),
        "pendingCount": pending.count,
        "managedPendingCount": managedCount,
        "signature": plan?.signature as Any? ?? NSNull(),
      ])
    }
  }

  private static func pendingInfo(_ request: UNNotificationRequest)
    -> NotificationWindowPendingRequest
  {
    NotificationWindowPendingRequest(
      identifier: request.identifier,
      planHash: request.content.userInfo[planHashKey] as? String
    )
  }

  /// يُستدعى على `queue` فقط؛ ردود مركز الإشعارات تصل على طابور آخر.
  private func fetchPending() -> [UNNotificationRequest] {
    let semaphore = DispatchSemaphore(value: 0)
    var requests: [UNNotificationRequest] = []
    center.getPendingNotificationRequests { pending in
      requests = pending
      semaphore.signal()
    }
    semaphore.wait()
    return requests
  }
}
