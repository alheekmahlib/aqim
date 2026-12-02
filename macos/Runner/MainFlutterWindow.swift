import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }

  /// زر الإغلاق (و⌘W): في الوضع المقيم يخفي النافذة إلى شريط القوائم بدل إنهاء
  /// التطبيق؛ خارج الوضع سلوك النظام كما كان.
  override func performClose(_ sender: Any?) {
    if MenuBarController.shared.resident {
      MenuBarController.shared.hideToMenuBar()
    } else {
      super.performClose(sender)
    }
  }
}
