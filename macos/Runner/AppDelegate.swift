import Cocoa
import FlutterMacOS
import WidgetKit

@main
class AppDelegate: FlutterAppDelegate {
  private let channelName = "com.alheekmah.aqimApp.prayer-widget"
  /// قناة «التشغيل في شريط القوائم» (macOS 13+) — المنطق في MenuBarController.swift.
  private let menuBarChannelName = "com.alheekmah.aqimApp.menu_bar"
  private let appGroupId = "group.alheekmah.aqimApp.prayerWidget"

  private let sharedPayloadFileName = "widget_payload.json"

  /// قناة الودجت، لإبلاغ Dart بنقرة على ودجت (`aqim://…`).
  private var widgetChannel: FlutterMethodChannel?
  /// رابط نقرة لم تستلمه Dart بعد (التشغيل البارد من الودجت).
  private var pendingWidgetURL: String?

  private func appGroupContainerURL() -> URL? {
    return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupId)
  }

  private func readSharedPayloadFile() -> [String: Any] {
    guard let container = appGroupContainerURL() else {
      return [:]
    }

    let fileURL = container.appendingPathComponent(sharedPayloadFileName)
    do {
      let data = try Data(contentsOf: fileURL)
      if let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
        return obj
      }
      return [:]
    } catch {
      return [:]
    }
  }

  private func writeSharedPayloadFile(_ payload: [String: Any]) {
    guard let container = appGroupContainerURL() else {
      NSLog("[MacOSWidget] containerURL(forSecurityApplicationGroupIdentifier:) returned nil for %@", appGroupId)
      return
    }

    let fileURL = container.appendingPathComponent(sharedPayloadFileName)
    do {
      var enriched = payload
      enriched["__writer_bundle_id"] = Bundle.main.bundleIdentifier ?? ""
      enriched["__writer_pid"] = ProcessInfo.processInfo.processIdentifier
      enriched["__writer_app_version"] = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
      enriched["__writer_build"] = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""

      let data = try JSONSerialization.data(withJSONObject: enriched, options: [])
      try data.write(to: fileURL, options: [.atomic])
      NSLog("[MacOSWidget] Wrote shared payload file: %@", fileURL.path)
    } catch {
      NSLog("[MacOSWidget] Failed writing shared payload file: %@", String(describing: error))
    }
  }

  override func applicationDidFinishLaunching(_ notification: Notification) {
    if let controller = mainFlutterWindow?.contentViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: channelName,
        binaryMessenger: controller.engine.binaryMessenger
      )
      widgetChannel = channel

      channel.setMethodCallHandler { [weak self] call, result in
        guard let self else {
          result(FlutterError(code: "unavailable", message: "AppDelegate deallocated", details: nil))
          return
        }

        switch call.method {
        case "initialize":
          if let ud = UserDefaults(suiteName: self.appGroupId) {
            ud.set(Date().description, forKey: "__macos_widget_initialized")
            ud.synchronize()
          }

          // File-based marker (more reliable than CFPreferences on some macOS setups)
          // IMPORTANT: merge markers into existing payload to avoid wiping prayer data
          // between app launches.
          var payload = self.readSharedPayloadFile()
          payload["__macos_widget_initialized"] = Date().description
          payload["lastUpdated"] = Date().description
          self.writeSharedPayloadFile(payload)
          result(nil)

        case "updatePrayerData":
          guard let args = call.arguments as? [String: Any] else {
            result(FlutterError(code: "bad_args", message: "Expected map arguments", details: nil))
            return
          }

          self.storePrayerData(args)
          WidgetCenter.shared.reloadAllTimelines()
          result(nil)

        case "updateMonthlyPrayerData":
          guard let args = call.arguments as? [String: String] else {
            result(FlutterError(code: "bad_args", message: "Expected [String: String] arguments", details: nil))
            return
          }

          self.storeMonthlyPrayerData(args)
          WidgetCenter.shared.reloadAllTimelines()
          result(nil)

        case "saveWidgetData":
          // مفاتيح الودجات العامة (المظهر، المحتوى المخصّص، الهجري، سجلّ الصلوات…)
          // بالأسماء نفسها في iOS؛ والقيمة null تحذف المفتاح.
          guard let args = call.arguments as? [String: Any] else {
            result(FlutterError(code: "bad_args", message: "Expected map arguments", details: nil))
            return
          }
          self.storeWidgetValues(args)
          result(nil)

        case "getWidgetData":
          guard let args = call.arguments as? [String: Any],
                let key = args["key"] as? String else {
            result(FlutterError(code: "bad_args", message: "Expected key", details: nil))
            return
          }
          result(self.readWidgetValue(key))

        case "takeInitialWidgetUrl":
          result(self.pendingWidgetURL)
          self.pendingWidgetURL = nil

        case "reloadAllTimelines":
          WidgetCenter.shared.reloadAllTimelines()
          result(nil)

        case "reloadTimeline":
          guard let args = call.arguments as? [String: Any],
                let kind = args["widgetKind"] as? String else {
            result(FlutterError(code: "bad_args", message: "Expected widgetKind", details: nil))
            return
          }
          WidgetCenter.shared.reloadTimelines(ofKind: kind)
          result(nil)

        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }

    // قناة شريط القوائم بنمط قناة الودجت أعلاه.
    if let controller = mainFlutterWindow?.contentViewController as? FlutterViewController,
      let window = mainFlutterWindow
    {
      MenuBarController.shared.attach(
        channel: FlutterMethodChannel(
          name: menuBarChannelName,
          binaryMessenger: controller.engine.binaryMessenger
        ),
        mainWindow: window
      )
    }
    // النافذة لم تعد تُعرض من xib: القرار هنا (يدويًا = النافذة الكاملة، ومع
    // تسجيل الدخول في الوضع المقيم = أيقونة الشريط فقط).
    MenuBarController.shared.applicationDidFinishLaunching()

    // Flutter يشغّل المحرك الرئيسي في viewWillAppear فقط (FlutterViewController
    // في 3.47). مع تسجيل الدخول لا تُعرض النافذة، فلا ينهض المحرك ولا يعمل
    // main() — لا لوحة فوق الأيقونة ولا جدولة إشعارات — حتى تُفتح النافذة
    // يدويًا. نشغّله صراحةً حين تبقى مخفية: run(withEntrypoint:) يعيد false بلا
    // أثر إن كان يعمل، ويتخطى viewWillAppear تشغيله لاحقًا لهذا السبب. الإطارات
    // تُرسم والنافذة مخفية (تحقّق بتجربة معزولة على SDK نفسه).
    if !MenuBarController.shared.isMainWindowVisible,
       let controller = mainFlutterWindow?.contentViewController as? FlutterViewController {
      _ = controller.engine.run(withEntrypoint: nil)
    }
    // لا يُستدعى super.applicationDidFinishLaunching(_:): FlutterAppDelegate لا
    // يعرّفه (FlutterAppDelegate.mm) فيرمي NSInvalidArgumentException عند كل إقلاع.
  }

  /// نقرة على ودجت تفتح التطبيق برابط `aqim://…` (widgetURL).
  override func application(_ application: NSApplication, open urls: [URL]) {
    super.application(application, open: urls)
    guard let url = urls.first(where: { $0.scheme == "aqim" }) else { return }
    MenuBarController.shared.showMainWindow()
    let link = url.absoluteString
    pendingWidgetURL = link
    // إن لم تسجّل Dart معالجها بعد، يبقى الرابط حتى تطلبه بـ takeInitialWidgetUrl.
    widgetChannel?.invokeMethod("widgetClicked", arguments: link) { [weak self] reply in
      if reply is FlutterError { return }
      if let reply = reply as? NSObject, reply === FlutterMethodNotImplemented { return }
      if self?.pendingWidgetURL == link { self?.pendingWidgetURL = nil }
    }
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    // مقيم في شريط القوائم: إغلاق النافذة إخفاء، والتطبيق يبقى يحمي الإشعارات.
    return !MenuBarController.shared.resident
  }

  /// نقرة أيقونة التطبيق في Dock أو Finder وهو يعمل بلا نافذة ظاهرة.
  override func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    if MenuBarController.shared.resident && !flag {
      MenuBarController.shared.showMainWindow()
      return false
    }
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  private func storePrayerData(_ args: [String: Any]) {
    guard let ud = UserDefaults(suiteName: appGroupId) else {
      NSLog("[MacOSWidget] Failed to open UserDefaults suite: %@", appGroupId)
      return
    }

    func normalizeDateString(_ s: String) -> String {
      // Supports either "yyyy-MM-dd HH:mm:ss.SSS" (Dart toString)
      // or ISO-8601 strings (Dart toIso8601String). We normalize to
      // "yyyy-MM-dd HH:mm:ss.SSS" in local time.
      let iso = ISO8601DateFormatter()
      iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
      let altIso = ISO8601DateFormatter()
      altIso.formatOptions = [.withInternetDateTime]

      let df = DateFormatter()
      df.calendar = Calendar(identifier: .gregorian)
      df.locale = Locale(identifier: "en_US_POSIX")
      df.timeZone = TimeZone.current
      df.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"

      if let d = iso.date(from: s) ?? altIso.date(from: s) {
        return df.string(from: d)
      }
      return s
    }

    // نخزن فقط القيم النصية المتوقعة (نفس مفاتيح iOS قدر الإمكان)
    let expectedKeys: [String] = [
      "fajrTime", "sunriseTime", "dhuhrTime", "asrTime", "maghribTime", "ishaTime",
      "middleOfTheNightTime", "lastThirdOfTheNightTime",
      "fajrName", "sunriseName", "dhuhrName", "asrName", "maghribName", "ishaName",
      "middleOfTheNightName", "lastThirdOfTheNightName",
      "hijriDay", "hijriDayName", "hijriMonth", "hijriYear",
      "currentPrayerName", "nextPrayerName", "currentPrayerTime", "nextPrayerTime",
      "appLanguage", "useEnglishNumbers",
      // تشخيص
      "lastUpdated"
    ]

    // دمج مع محتوى ملف الـ payload الحالي بدل استبداله،
    // حتى لا تُمسح المفاتيح الشهرية (monthly_prayer_times*) عند كل تحديث يومي.
    // Merge into the existing payload file instead of replacing it, so the
    // monthly keys (monthly_prayer_times*) survive daily updates.
    var payload: [String: Any] = self.readSharedPayloadFile()

    for key in expectedKeys {
      if let value = args[key] as? String {
        if key.hasSuffix("Time") {
          let normalized = normalizeDateString(value)
          ud.set(normalized, forKey: key)
          payload[key] = normalized
        } else {
          ud.set(value, forKey: key)
          payload[key] = value
        }
        continue
      }


    }

    // Diagnostic marker
    ud.set(Date().description, forKey: "__macos_widget_last_write")
    payload["__macos_widget_last_write"] = Date().description

    // Also persist a JSON payload file in the App Group container.
    // This avoids CFPreferences/cfprefsd issues where suite reads return nil.
    self.writeSharedPayloadFile(payload)

    ud.synchronize()
  }

  /// يكتب مفاتيح الودجات في UserDefaults المجموعة وملف الـ payload معاً،
  /// وتقرؤها الودجت من الملف أولاً (WidgetSharedDefaults.swift).
  private func storeWidgetValues(_ values: [String: Any]) {
    let ud = UserDefaults(suiteName: appGroupId)
    var payload = readSharedPayloadFile()
    for (key, value) in values {
      if value is NSNull {
        ud?.removeObject(forKey: key)
        payload[key] = nil
      } else {
        ud?.set(value, forKey: key)
        payload[key] = value
      }
    }
    writeSharedPayloadFile(payload)
  }

  /// بالترتيب الذي تقرأ به الودجت: الملف ثم UserDefaults. سجلّ الصلوات تكتبه الودجت
  /// نفسها فيهما، فيقرؤه التطبيق من هنا.
  private func readWidgetValue(_ key: String) -> Any? {
    if let value = readSharedPayloadFile()[key], !(value is NSNull) {
      if let text = value as? String, text.isEmpty {
      } else {
        return value
      }
    }
    return UserDefaults(suiteName: appGroupId)?.object(forKey: key)
  }

  /// تخزين بيانات الأشهر (monthly_prayer_times*) في UserDefaults وملف الـ payload
  /// المشترك — بنفس صيغة iOS/Android ليمكن للويدجت استخراج أوقات اليوم ذاتيًا.
  /// Store full-month payloads (monthly_prayer_times*) in the shared UserDefaults
  /// and payload file so the widget can self-serve the correct day.
  private func storeMonthlyPrayerData(_ payloads: [String: String]) {
    guard let ud = UserDefaults(suiteName: appGroupId) else {
      NSLog("[MacOSWidget] Failed to open UserDefaults suite: %@", appGroupId)
      return
    }

    var payload = readSharedPayloadFile()
    for (key, json) in payloads {
      ud.set(json, forKey: key)
      payload[key] = json
      NSLog("[MacOSWidget] Stored monthly payload key: %@", key)
    }

    writeSharedPayloadFile(payload)
    ud.synchronize()
  }
}
