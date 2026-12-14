import Foundation
import os

/// خطة الإشعارات التي يبنيها Dart (`NotificationPlanBuilder`) ويسلّمها في
/// نداء واحد عبر قناة `notification_window`. الأزمنة بالمللي ثانية منذ
/// 1970 (UTC). الصيغة مثبتة بالإصدار 1.
struct NotificationWindowPlan: Codable, Equatable {
  struct OpenAppReminder: Codable, Equatable {
    let id: Int
    let title: String
    let subtitle: String?
    let body: String
    let sound: String?
    let payload: String
  }

  struct Entry: Codable, Equatable {
    let id: Int
    let fireAt: Int
    let kind: String
    let title: String
    let subtitle: String?
    let body: String
    let sound: String?
    let payload: String
    let hash: String
  }

  static let supportedVersion = 1

  let version: Int
  let signature: String
  let planUntil: Int
  let capacity: Int
  /// نطاقات مغلقة [من، إلى]. كل ما خارجها لا يُمس (منشورات الخادم،
  /// إشعارات الملاحظات، ونحوها).
  let managedIdRanges: [[Int]]
  let openAppReminder: OpenAppReminder?
  let entries: [Entry]

  func isManaged(_ id: Int) -> Bool {
    managedIdRanges.contains { range in
      range.count == 2 && id >= range[0] && id <= range[1]
    }
  }

  enum DecodeError: Error, CustomStringConvertible {
    case unsupportedVersion(Int)
    case badRange([Int])

    var description: String {
      switch self {
      case .unsupportedVersion(let v): return "unsupported plan version \(v)"
      case .badRange(let r): return "bad managedIdRanges item \(r)"
      }
    }
  }

  /// يفك الخطة ويتحقق من الإصدار والنطاقات.
  static func decode(_ data: Data) throws -> NotificationWindowPlan {
    let plan = try JSONDecoder().decode(NotificationWindowPlan.self, from: data)
    guard plan.version == supportedVersion else {
      throw DecodeError.unsupportedVersion(plan.version)
    }
    for range in plan.managedIdRanges where range.count != 2 || range[0] > range[1] {
      throw DecodeError.badRange(range)
    }
    return plan
  }
}

/// يحفظ آخر خطة في Application Support/notification_window/plan.json.
/// الملف محمي بـ completeUntilFirstUserAuthentication حتى تقرأه مهام
/// الخلفية والجهاز مقفل، ومستثنى من النسخ الاحتياطي لأنه مشتق.
final class NotificationWindowStore {
  static let shared = NotificationWindowStore()

  private let directory: URL
  private let lock = NSLock()
  private var cached: NotificationWindowPlan?
  private var didLoad = false
  private let logger = Logger(subsystem: "com.alheekmah.aqimApp", category: "NotificationWindow")

  init(directory: URL? = nil) {
    if let directory {
      self.directory = directory
    } else {
      let base =
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        ?? URL(fileURLWithPath: NSTemporaryDirectory())
      self.directory = base.appendingPathComponent("notification_window", isDirectory: true)
    }
  }

  private var fileURL: URL { directory.appendingPathComponent("plan.json") }

  /// يتحقق من صحة الخطة ثم يكتبها ذرياً. يرمي إن كانت غير صالحة، فتبقى
  /// الخطة السابقة كما هي.
  @discardableResult
  func save(json data: Data) throws -> NotificationWindowPlan {
    let plan = try NotificationWindowPlan.decode(data)
    lock.lock()
    defer { lock.unlock() }
    try ensureDirectory()
    try data.write(
      to: fileURL,
      options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
    )
    cached = plan
    didLoad = true
    return plan
  }

  func load() -> NotificationWindowPlan? {
    lock.lock()
    defer { lock.unlock() }
    if didLoad { return cached }
    guard let data = try? Data(contentsOf: fileURL) else {
      // لا نثبت didLoad: قد يكون الجهاز مقفلاً قبل أول فتح، فنعيد المحاولة لاحقاً.
      return nil
    }
    do {
      cached = try NotificationWindowPlan.decode(data)
    } catch {
      logger.error("stored plan is unreadable: \(String(describing: error), privacy: .public)")
      cached = nil
    }
    didLoad = true
    return cached
  }

  var planUntil: Int? { load()?.planUntil }
  var signature: String? { load()?.signature }

  func clear() {
    lock.lock()
    defer { lock.unlock() }
    try? FileManager.default.removeItem(at: fileURL)
    cached = nil
    didLoad = true
  }

  private func ensureDirectory() throws {
    let fm = FileManager.default
    if !fm.fileExists(atPath: directory.path) {
      try fm.createDirectory(at: directory, withIntermediateDirectories: true)
      var dir = directory
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      try? dir.setResourceValues(values)
    }
  }
}
