import BackgroundTasks
import Foundation
import UIKit
import os

/// مهام الخلفية الأصلية التي تُبقي نافذة الإشعارات ممتلئة من الخطة المحفوظة
/// دون تشغيل محرك Flutter، فتنتهي سريعاً داخل المهلة التي يمنحها iOS.
/// - refresh (BGAppRefreshTask): تعبئة ثم إعادة إرسال الطلب.
/// - maintenance (BGProcessingTask): تعبئة دورية، تعمل غالباً أثناء الشحن.
/// المعرّفان مدرجان في BGTaskSchedulerPermittedIdentifiers في Info.plist.
enum NotificationWindowBackgroundTasks {
  static let refreshIdentifier = "com.alheekmah.aqimApp.notificationWindow.refresh"
  static let maintenanceIdentifier = "com.alheekmah.aqimApp.notificationWindow.maintenance"

  /// أقصى فاصل بين محاولات التحديث.
  static let refreshInterval: TimeInterval = 4 * 60 * 60
  /// أدنى فاصل؛ iOS لا يشغّل التحديث أسرع من هذا عملياً.
  static let minimumRefreshInterval: TimeInterval = 15 * 60
  static let maintenanceInterval: TimeInterval = 12 * 60 * 60

  private static let logger = Logger(
    subsystem: "com.alheekmah.aqimApp", category: "NotificationWindow")
  private static var observers: [NSObjectProtocol] = []

  /// يُستدعى من didFinishLaunching قبل super: iOS يرفض التسجيل بعد
  /// انتهاء الإقلاع.
  static func register() {
    let scheduler = BGTaskScheduler.shared
    scheduler.register(forTaskWithIdentifier: refreshIdentifier, using: nil) { task in
      handle(task)
    }
    scheduler.register(forTaskWithIdentifier: maintenanceIdentifier, using: nil) { task in
      handle(task)
    }

    // الإشعارات بدل applicationDidBecomeActive/DidEnterBackground في المفوض:
    // التطبيق يعمل بدورة حياة المشاهد (UIScene)، وفيها لا يستدعي النظام
    // دوال المفوض هذه، بينما تُرسل هذه الإشعارات في الحالتين.
    let center = NotificationCenter.default
    observers.append(
      center.addObserver(
        forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main
      ) { _ in submit() })
    observers.append(
      center.addObserver(
        forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
      ) { _ in NotificationWindowScheduler.shared.topUp() })
  }

  /// يرسل طلبَي المهمتين (يحل محل أي طلب سابق بالمعرّف نفسه). لا شيء يُرسل
  /// قبل أن يسلّم Dart أول خطة.
  static func submit() {
    guard NotificationWindowStore.shared.load() != nil else { return }
    submitRefresh()
    submitMaintenance()
  }

  static func submitRefresh() {
    let request = BGAppRefreshTaskRequest(identifier: refreshIdentifier)
    request.earliestBeginDate = Date(
      timeIntervalSinceNow: refreshDelay(
        scheduledUntilMs: NotificationWindowScheduler.shared.lastScheduledUntil,
        nowMs: Int(Date().timeIntervalSince1970 * 1000)))
    submit(request)
  }

  static func submitMaintenance() {
    let request = BGProcessingTaskRequest(identifier: maintenanceIdentifier)
    request.requiresNetworkConnectivity = false
    request.requiresExternalPower = false
    request.earliestBeginDate = Date(timeIntervalSinceNow: maintenanceInterval)
    submit(request)
  }

  /// كل 4 ساعات، أو أقرب إن كانت النافذة ستقصر قبل ذلك: نصف المتبقي منها،
  /// بحد أدنى 15 دقيقة.
  static func refreshDelay(scheduledUntilMs: Int?, nowMs: Int) -> TimeInterval {
    guard let until = scheduledUntilMs else { return minimumRefreshInterval }
    let remaining = TimeInterval(until - nowMs) / 1000
    return min(refreshInterval, max(minimumRefreshInterval, remaining / 2))
  }

  private static func submit(_ request: BGTaskRequest) {
    do {
      try BGTaskScheduler.shared.submit(request)
    } catch {
      // المحاكي يرفض دائماً (unavailable)، وكذلك إن عطّل المستخدم تحديث الخلفية.
      logger.info(
        "submit \(request.identifier, privacy: .public) failed: \(error.localizedDescription, privacy: .public)"
      )
    }
  }

  private static func handle(_ task: BGTask) {
    // أرسل الطلب التالي أولاً حتى تستمر السلسلة ولو انتهت المهلة.
    if task is BGAppRefreshTask { submitRefresh() } else { submitMaintenance() }

    let finisher = TaskFinisher(task)
    task.expirationHandler = {
      logger.error("\(task.identifier, privacy: .public) expired")
      finisher.finish(success: false)
    }
    NotificationWindowScheduler.shared.topUp { result in
      // أعد الإرسال بموعد محسوب من النافذة الجديدة.
      if task is BGAppRefreshTask { submitRefresh() }
      logger.info(
        "\(task.identifier, privacy: .public) done added=\(result.added, privacy: .public) removed=\(result.removed, privacy: .public)"
      )
      finisher.finish(success: true)
    }
  }

  /// يضمن استدعاء setTaskCompleted مرة واحدة فقط (المهلة والاكتمال يتسابقان).
  private final class TaskFinisher {
    private let task: BGTask
    private let lock = NSLock()
    private var done = false

    init(_ task: BGTask) { self.task = task }

    func finish(success: Bool) {
      lock.lock()
      defer { lock.unlock() }
      guard !done else { return }
      done = true
      task.setTaskCompleted(success: success)
    }
  }
}
