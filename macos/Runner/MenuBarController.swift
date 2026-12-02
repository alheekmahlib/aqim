import Cocoa
import FlutterMacOS
import ServiceManagement

/// وضع «التشغيل في شريط القوائم» على macOS 13+.
///
/// أيقونة `NSStatusItem`، والتشغيل مع تسجيل الدخول عبر `SMAppService`، ولوحة
/// صغيرة تحت الأيقونة في **نافذة Flutter مستقلة بمحرك ثانٍ** (`menuBarMain`)
/// تطفو فوق نافذة التطبيق المفتوحة ولا تُخفيها. يخاطبه محرك التطبيق عبر
/// `com.alheekmah.aqimApp.menu_bar` (المنطق على جهة Dart في `MenuBarController`)
/// ومحرك اللوحة عبر `com.alheekmah.aqimApp.menu_bar.panel`؛ ويحمل Swift الثيم
/// واللقطات من الأول إلى الثاني.
final class MenuBarController {
  static let shared = MenuBarController()

  /// مفتاح UserDefaults في حاوية App Group: يقرأه Swift عند الإقلاع قبل أن ينهض
  /// Dart، ويكتبه Dart عبر `setEnabled`.
  static let enabledKey = "macos_menu_bar_enabled"
  private static let appGroupId = "group.alheekmah.aqimApp.prayerWidget"

  /// حجم لوحة شريط القوائم بالنقاط المنطقية (يقابلها Dart في تخطيط اللوحة).
  static let panelSize = NSSize(width: 340, height: 440)

  private static let panelChannelName = "com.alheekmah.aqimApp.menu_bar.panel"
  private static let panelEngineName = "aqim.menu_bar.panel"
  private static let panelEntrypoint = "menuBarMain"

  private enum Surface { case main, panel, hidden }
  private var surface: Surface = .main

  private var channel: FlutterMethodChannel?
  private weak var mainWindow: NSWindow?
  private var statusItem: NSStatusItem?
  private var contextMenu: NSMenu?
  private var outsideClickMonitor: Any?
  private var wakeObserver: NSObjectProtocol?

  /// اللوحة ومحركها: تُنشأ عند أول فتح وتبقى بعده (بدء المحرك يستغرق نحو نصف
  /// ثانية، فإعادة إنشائه كل مرة تُظهر تأخرًا).
  private var panelEngine: FlutterEngine?
  private var panelWindow: PanelWindow?
  private var panelChannel: FlutterMethodChannel?
  private var panelReady = false
  private var lastPanelHiddenAt = Date.distantPast

  private struct MenuLabels {
    var open = "Open"
    var settings = "Settings"
    var quit = "Quit"
  }
  private var menuLabels = MenuLabels()

  private var defaults: UserDefaults? {
    UserDefaults(suiteName: Self.appGroupId)
  }

  /// macOS 13 فأعلى: حيث يتوفر `SMAppService` للتشغيل مع تسجيل الدخول.
  var supported: Bool {
    if #available(macOS 13.0, *) { return true }
    return false
  }

  /// اختيار المستخدم (الافتراضي مفعّل) — كاتبه Dart عبر `setEnabled`.
  var enabled: Bool {
    defaults?.object(forKey: Self.enabledKey) as? Bool ?? true
  }

  /// التطبيق مقيم في الشريط: لا يُنهى بإغلاق النافذة.
  var resident: Bool { supported && enabled }

  /// هل النافذة الكاملة ظاهرة الآن؟
  var isMainWindowVisible: Bool { mainWindow?.isVisible ?? false }

  /// أُطلق التطبيق مع تسجيل الدخول (فلا يفتح نافذة): ثابت Apple الرسمي ضمن حدث
  /// «فتح التطبيق». يُقرأ مرة عند الإقلاع: الحدث الجاري لا يتاح بعدها.
  private lazy var launchedAsLoginItem: Bool = {
    let event = NSAppleEventManager.shared().currentAppleEvent
    return event?.eventID == kAEOpenApplication
      && event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue
        == keyAELaunchedAsLogInItem
  }()

  // MARK: - Lifecycle

  /// يربطه `AppDelegate` بعد إنشاء نافذة Flutter.
  func attach(channel: FlutterMethodChannel, mainWindow: NSWindow) {
    self.channel = channel
    self.mainWindow = mainWindow
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  /// القرار الأولي للسطح بعد اكتمال الإقلاع.
  func applicationDidFinishLaunching() {
    installWakeObserver()
    rerouteAppQuitMenuItems()
    if resident && launchedAsLoginItem {
      // مع تسجيل الدخول: أيقونة فقط، بلا نافذة ولا Dock.
      NSApp.setActivationPolicy(.accessory)
      surface = .hidden
      installStatusItem()
      notify("surfaceChanged", "hidden")
    } else {
      // فتح يدوي أو بضغطة إشعار: النافذة الكاملة كالمعتاد (xib لم يعد يعرضها).
      mainWindow?.makeKeyAndOrderFront(nil)
      surface = .main
      if resident { installStatusItem() }
    }
  }

  // MARK: - Main app channel

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "isSupported":
      result(supported)
    case "setEnabled":
      do {
        try setEnabled(args["enabled"] as? Bool ?? true)
        result(nil)
      } catch {
        result(FlutterError(code: "set_enabled_failed", message: "\(error)", details: nil))
      }
    case "loginItemStatus":
      result(loginItemStatus())
    case "setTooltip":
      statusItem?.button?.toolTip = tooltip(args["text"] as? String ?? "")
      result(nil)
    case "setContextMenu":
      menuLabels = MenuLabels(
        open: args["open"] as? String ?? menuLabels.open,
        settings: args["settings"] as? String ?? menuLabels.settings,
        quit: args["quit"] as? String ?? menuLabels.quit
      )
      rebuildContextMenu()
      result(nil)
    case "showMainWindow":
      showMainWindow()
      result(nil)
    case "updatePanel":
      panelChannel?.invokeMethod("snapshot", arguments: args)
      result(nil)
    case "updatePanelTheme":
      panelChannel?.invokeMethod("theme", arguments: args)
      result(nil)
    case "openLoginItemSettings":
      if #available(macOS 13.0, *) {
        SMAppService.openSystemSettingsLoginItems()
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func notify(_ event: String, _ payload: String?) {
    channel?.invokeMethod(event, arguments: payload)
  }

  // MARK: - Enabled / login item

  func setEnabled(_ on: Bool) throws {
    defaults?.set(on, forKey: Self.enabledKey)
    if #available(macOS 13.0, *) { try syncLoginItem(on) }
    if on {
      installStatusItem()
    } else {
      hidePanel()
      removeStatusItem()
      tearDownPanelEngine()
      // عاد تطبيقًا عاديًا: لا يبقى بلا نافذة ولا أيقونة.
      if !isMainWindowVisible { showMainWindow() }
    }
  }

  /// تسجيل/إلغاء التشغيل مع تسجيل الدخول.
  @available(macOS 13.0, *)
  private func syncLoginItem(_ on: Bool) throws {
    do {
      if on {
        try SMAppService.mainApp.register()
      } else {
        try SMAppService.mainApp.unregister()
      }
    } catch {
      // «مسجَّل أصلًا» أو «غير مسجَّل أصلًا» ليسا خللين: نتحقق من الحالة الفعلية.
      let status = SMAppService.mainApp.status
      let alreadyThere = on ? status == .enabled : status == .notRegistered
      if !alreadyThere { throw error }
    }
  }

  /// حالة التشغيل مع تسجيل الدخول كما يراها النظام.
  ///
  /// `notRegistered` مع الوضع مفعّلًا يعني أن المستخدم أطفأ أقم في «السماح في
  /// الخلفية» بإعدادات النظام — فيُعَدّ `disabled` ليعرض التطبيق سبيل إصلاحه.
  private func loginItemStatus() -> String {
    guard supported else { return "unsupported" }
    if #available(macOS 13.0, *) {
      switch SMAppService.mainApp.status {
      case .enabled: return "enabled"
      case .requiresApproval: return "requiresApproval"
      case .notFound: return "notFound"
      case .notRegistered: return enabled ? "disabled" : "enabled"
      @unknown default: return "notFound"
      }
    }
    return "unsupported"
  }

  // MARK: - Status item

  func installStatusItem() {
    guard statusItem == nil, supported else { return }
    // طول متغير: الشعار أعرض من مربع الأيقونة فيتمدد الزر على قدر صورته.
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    // أيقونة template (أصول من كتالوج الأصول) تتكيف مع شريط فاتح وداكن.
    if let image = NSImage(named: "MenuBarIcon") {
      image.isTemplate = true
      item.button?.image = image
    } else {
      item.button?.title = "أقم"
    }
    item.button?.toolTip = defaultTooltip
    item.button?.target = self
    item.button?.action = #selector(statusItemClicked(_:))
    item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
    statusItem = item
    rebuildContextMenu()
  }

  private func removeStatusItem() {
    guard let item = statusItem else { return }
    NSStatusBar.system.removeStatusItem(item)
    statusItem = nil
    contextMenu = nil
  }

  private var defaultTooltip: String {
    Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Aqim"
  }

  /// نص فارغ يعيد التلميح إلى اسم التطبيق.
  private func tooltip(_ text: String) -> String {
    text.isEmpty ? defaultTooltip : text
  }

  @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
    if NSApp.currentEvent?.type == .rightMouseUp {
      popContextMenu()
    } else {
      togglePanel()
    }
  }

  private func togglePanel() {
    // أُغلقت اللوحة للتو بفقدانها المفتاح بنقرة الأيقونة نفسها: لا تُفتح من جديد.
    if Date().timeIntervalSince(lastPanelHiddenAt) < 0.25 { return }
    if surface == .panel {
      hidePanel()
    } else {
      showPanel()
    }
  }

  private func rebuildContextMenu() {
    let menu = NSMenu()
    menu.addItem(menuItem(menuLabels.open, #selector(menuOpen)))
    menu.addItem(menuItem(menuLabels.settings, #selector(menuSettings)))
    menu.addItem(.separator())
    menu.addItem(menuItem(menuLabels.quit, #selector(menuQuit)))
    contextMenu = menu
  }

  private func menuItem(_ title: String, _ action: Selector) -> NSMenuItem {
    let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
    item.target = self
    return item
  }

  /// القائمة الأصلية للنقر الأيمن: تُعرض تحت الزر (استدعاء يحجب حتى تُغلق).
  private func popContextMenu() {
    hidePanel()
    guard let menu = contextMenu, let button = statusItem?.button else { return }
    menu.popUp(
      positioning: nil,
      at: NSPoint(x: 0, y: button.bounds.maxY + 6),
      in: button
    )
  }

  @objc private func menuOpen() { showMainWindow() }

  /// فتح شيت إعدادات الصلاة يحتاج Dart (المحتوى والتنقل داخل التطبيق).
  @objc private func menuSettings() {
    showMainWindow()
    notify("menuAction", "settings")
  }

  @objc private func menuQuit() {
    // طلب إنهاء صريح من قائمة الأيقونة: يُنهي فعلًا مهما كان ⌘Q يفعل.
    NSApp.terminate(nil)
  }

  // MARK: - ⌘Q

  /// ⌘Q و«إنهاء» في قائمة التطبيق لا يُنهيان التطبيق وهو مقيم في الشريط، بل
  /// يخفيان نافذته إليه (كزر الإغلاق) فيبقى حارسًا للإشعارات كما تفعل بقية
  /// تطبيقات الشريط. الإنهاء الفعلي من قائمة الأيقونة (`menuQuit`)، ويُنهي ⌘Q
  /// كالمعتاد حين يكون الوضع معطَّلًا. يُوجَّه كل بند `terminate:` في قائمة التطبيق
  /// إلى هنا؛ طلبات النظام (تسجيل الخروج، Dock، AppleScript) تصل `terminate:`
  /// مباشرة فلا تُحجب.
  func rerouteAppQuitMenuItems() {
    guard let mainMenu = NSApp.mainMenu else { return }
    let terminate = #selector(NSApplication.terminate(_:))
    for menu in mainMenu.items {
      for item in menu.submenu?.items ?? [] where item.action == terminate {
        item.target = self
        item.action = #selector(appQuitRequested)
      }
    }
  }

  @objc private func appQuitRequested() {
    hidePanel()
    guard resident else {
      NSApp.terminate(nil)
      return
    }
    hideToMenuBar()
  }

  // MARK: - Main window

  func showMainWindow() {
    guard let window = mainWindow else { return }
    removeOutsideClickMonitor()
    NSApp.setActivationPolicy(.regular)
    if surface != .panel { surface = .main }
    NSApp.activate(ignoringOtherApps: true)
    window.makeKeyAndOrderFront(nil)
    notify("surfaceChanged", "main")
  }

  /// زر إغلاق النافذة في الوضع المقيم: إخفاء لا إنهاء.
  func hideToMenuBar() {
    guard let window = mainWindow else { return }
    window.orderOut(nil)
    surface = .hidden
    notify("surfaceChanged", "hidden")
    if resident { NSApp.setActivationPolicy(.accessory) }
  }

  // MARK: - Panel (second Flutter window)

  func showPanel() {
    guard statusItem != nil else { return }
    ensurePanelEngine()
    guard let panel = panelWindow else { return }
    positionPanel(panel)
    installOutsideClickMonitor()
    surface = .panel
    // المحرك لم يرسم لقطته الأولى بعد: تبقى شفافة حتى يبلغ `panelReady` فلا
    // تظهر فارغة.
    panel.alphaValue = panelReady ? 1 : 0
    NSApp.activate(ignoringOtherApps: true)
    panel.makeKeyAndOrderFront(nil)
    // يطلب من محرك التطبيق ثيم اللوحة ولقطة جديدة.
    notify("panelShown", nil)
  }

  func hidePanel() {
    removeOutsideClickMonitor()
    guard surface == .panel, let panel = panelWindow else { return }
    panel.orderOut(nil)
    surface = isMainWindowVisible ? .main : .hidden
    lastPanelHiddenAt = Date()
    notify("panelHidden", nil)
    // مقيم بلا نافذة ونشط: يُخفَى ليعود التركيز إلى تطبيق المستخدم.
    if !isMainWindowVisible && NSApp.isActive && NSApp.activationPolicy() == .accessory {
      NSApp.hide(nil)
    }
  }

  /// فقدت اللوحة مفتاحها (نقرة في تطبيق آخر أو على نافذة التطبيق): تُغلق
  /// كمنبثقة شريط النظام.
  func panelDidResignKey() {
    guard surface == .panel else { return }
    DispatchQueue.main.async { [weak self] in self?.hidePanel() }
  }

  /// Esc في اللوحة يغلقها (إن وصلت عبر سلسلة المستجيب؛ وإلا يرسلها محرك اللوحة
  /// كرسالة `hide`).
  func panelDidPressEscape() {
    if surface == .panel { hidePanel() }
  }

  /// محرك اللوحة ونافذته: يُنشأان مرة عند أول فتح.
  private func ensurePanelEngine() {
    guard panelEngine == nil else { return }
    let engine = FlutterEngine(
      name: Self.panelEngineName,
      project: nil,
      allowHeadlessExecution: true
    )
    let controller = FlutterViewController(engine: engine, nibName: nil, bundle: nil)
    controller.backgroundColor = .clear
    let panel = PanelWindow(
      contentRect: NSRect(origin: .zero, size: Self.panelSize),
      styleMask: [.borderless],
      backing: .buffered,
      defer: false
    )
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
    panel.level = .popUpMenu
    panel.collectionBehavior = [.transient, .moveToActiveSpace, .fullScreenAuxiliary]
    panel.hidesOnDeactivate = false
    panel.isMovable = false
    panel.isMovableByWindowBackground = false
    panel.isRestorable = false
    panel.isReleasedWhenClosed = false
    panel.animationBehavior = .none
    panel.contentViewController = controller
    panelEngine = engine
    panelWindow = panel
    panelChannel = FlutterMethodChannel(
      name: Self.panelChannelName,
      binaryMessenger: engine.binaryMessenger
    )
    panelChannel?.setMethodCallHandler { [weak self] call, result in
      self?.handlePanel(call, result: result)
    }
    engine.run(withEntrypoint: Self.panelEntrypoint)
  }

  private func tearDownPanelEngine() {
    guard let engine = panelEngine else { return }
    panelWindow?.orderOut(nil)
    panelWindow?.contentViewController = nil
    panelWindow?.close()
    panelWindow = nil
    panelChannel?.setMethodCallHandler(nil)
    panelChannel = nil
    panelReady = false
    engine.shutDownEngine()
    panelEngine = nil
  }

  private func handlePanel(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "panelReady":
      panelReady = true
      if surface == .panel { panelWindow?.alphaValue = 1 }
    case "openApp":
      hidePanel()
      showMainWindow()
    case "openSettings":
      showMainWindow()
      notify("menuAction", "settings")
    case "stopAdhan":
      notify("menuAction", "stopAdhan")
    case "hide":
      hidePanel()
    default:
      result(FlutterMethodNotImplemented)
      return
    }
    result(nil)
  }

  /// تحت زر الشريط، مقيَّدًا بالإطار المرئي للشاشة فلا يخرج عن حدودها.
  private func positionPanel(_ panel: NSWindow) {
    guard
      let button = statusItem?.button,
      let buttonWindow = button.window
    else {
      panel.center()
      return
    }
    let buttonOnScreen = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
    let screen =
      panel.screen
      ?? NSScreen.screens.first {
        $0.frame.contains(NSPoint(x: buttonOnScreen.midX, y: buttonOnScreen.midY))
      }
      ?? NSScreen.main
    let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1470, height: 956)
    var origin = NSPoint(
      x: buttonOnScreen.midX - Self.panelSize.width / 2,
      y: visible.maxY - Self.panelSize.height
    )
    origin.x = min(max(origin.x, visible.minX), visible.maxX - Self.panelSize.width)
    origin.y = max(origin.y, visible.minY)
    panel.setFrame(NSRect(origin: origin, size: Self.panelSize), display: false)
  }

  /// نقرة خارج اللوحة تغلقها، والحدث يمر إلى حيث نُقر (مراقب عالمي لا يلتقطه):
  /// نقرة على نافذة التطبيق تغلق اللوحة وتصل زرها في الوقت نفسه.
  private func installOutsideClickMonitor() {
    removeOutsideClickMonitor()
    outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(
      matching: [.leftMouseDown, .rightMouseDown]
    ) { [weak self] _ in
      guard let self, let panel = self.panelWindow, self.surface == .panel else { return }
      if !NSMouseInRect(NSEvent.mouseLocation, panel.frame, false) {
        self.hidePanel()
      }
    }
  }

  private func removeOutsideClickMonitor() {
    if let monitor = outsideClickMonitor {
      NSEvent.removeMonitor(monitor)
    }
    outsideClickMonitor = nil
  }

  // MARK: - Sleep / wake

  /// مؤقّتات Dart تتوقف والماك نائم: نبثّ حدث الاستيقاظ ليمسح Dart نافذة الإشعارات
  /// ويتحقق من المنطقة الزمنية فورًا.
  private func installWakeObserver() {
    guard wakeObserver == nil else { return }
    wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.didWakeNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      self?.notify("didWake", nil)
    }
  }

  deinit {
    if let observer = wakeObserver {
      NSWorkspace.shared.notificationCenter.removeObserver(observer)
    }
    removeOutsideClickMonitor()
  }
}

/// نافذة لوحة شريط القوائم: بلا إطار وشفافة، تصير key لاستقبال لوحة المفاتيح
/// (Esc)، ولا تُحرَّر بإخفائها فتبقى والمحرك حيًا.
final class PanelWindow: NSPanel {
  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { false }

  override func resignKey() {
    super.resignKey()
    MenuBarController.shared.panelDidResignKey()
  }

  override func cancelOperation(_ sender: Any?) {
    MenuBarController.shared.panelDidPressEscape()
  }
}
