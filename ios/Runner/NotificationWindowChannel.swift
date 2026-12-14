import Flutter
import Foundation

/// قناة نافذة الإشعارات على iOS:
/// - setPlan(json): يحفظ الخطة ثم يملأ النافذة ثم يعيد إرسال طلبات الخلفية.
///   الوسيط نص JSON، أو {"json": نص}، أو الخريطة نفسها.
/// - topUp(): يملأ النافذة من الخطة المحفوظة.
/// - status(): {scheduledUntil, planUntil, pendingCount} بالمللي ثانية.
/// كل الردود على الخيط الرئيسي.
enum NotificationWindowChannel {
  static let name = "com.alheekmah.aqimApp/notification_window"

  static func register(on messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: name, binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "setPlan":
        guard let data = planData(from: call.arguments) else {
          result(FlutterError(code: "BAD_ARGS", message: "missing plan json", details: nil))
          return
        }
        do {
          try NotificationWindowStore.shared.save(json: data)
        } catch {
          result(
            FlutterError(code: "BAD_PLAN", message: String(describing: error), details: nil))
          return
        }
        NotificationWindowScheduler.shared.topUp { outcome in
          NotificationWindowBackgroundTasks.submit()
          DispatchQueue.main.async { result(outcome.dictionary) }
        }
      case "topUp":
        NotificationWindowScheduler.shared.topUp { outcome in
          DispatchQueue.main.async { result(outcome.dictionary) }
        }
      case "status":
        NotificationWindowScheduler.shared.status { status in
          DispatchQueue.main.async { result(status) }
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  static func planData(from arguments: Any?) -> Data? {
    if let json = arguments as? String { return json.data(using: .utf8) }
    if let data = arguments as? FlutterStandardTypedData { return data.data }
    guard let map = arguments as? [String: Any] else { return nil }
    if let json = map["json"] as? String { return json.data(using: .utf8) }
    guard JSONSerialization.isValidJSONObject(map) else { return nil }
    return try? JSONSerialization.data(withJSONObject: map)
  }
}
