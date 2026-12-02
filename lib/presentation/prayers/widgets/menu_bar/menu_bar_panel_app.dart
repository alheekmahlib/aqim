import 'package:aqim/presentation/prayers/domain/menu_bar_panel_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'menu_bar_panel.dart';
import 'menu_bar_panel_theme.dart';

/// قناة محرك اللوحة مع Swift: يستقبل `theme` و`snapshot`، ويُرسل أفعال المستخدم.
class MenuBarPanelBridge {
  MenuBarPanelBridge._();

  static const MethodChannel channel = MethodChannel(
    'com.alheekmah.aqimApp.menu_bar.panel',
  );

  /// ثيم اللوحة وبياناتها الحالية؛ null قبل أول رسالة.
  static final theme = ValueNotifier<MenuBarPanelTheme?>(null);
  static final data = ValueNotifier<MenuBarPanelData?>(null);

  static bool _readyAnnounced = false;

  /// يربط مستمع Swift مرة واحدة عند نهوض المحرك.
  static void attach() {
    channel.setMethodCallHandler((call) async {
      final args = call.arguments;
      if (args is! Map<Object?, Object?>) return;
      switch (call.method) {
        case 'theme':
          theme.value = MenuBarPanelTheme.fromMap(args);
        case 'snapshot':
          data.value = MenuBarPanelData.fromMap(args);
          await _announceReadyOnce();
      }
    });
  }

  /// أول لقطة رُسمت: يُبلَّغ Swift فيكشف النافذة فلا تظهر فارغة.
  static Future<void> _announceReadyOnce() async {
    if (_readyAnnounced) return;
    _readyAnnounced = true;
    await WidgetsBinding.instance.endOfFrame;
    await channel.invokeMethod<void>('panelReady');
  }

  static Future<void> openApp() => channel.invokeMethod<void>('openApp');

  static Future<void> openSettings() =>
      channel.invokeMethod<void>('openSettings');

  static Future<void> stopAdhan() => channel.invokeMethod<void>('stopAdhan');

  static Future<void> hide() => channel.invokeMethod<void>('hide');
}

/// نقطة تشغيل محرك لوحة شريط القوائم على macOS (يستدعيها Swift باسم
/// `menuBarMain` من `main.dart`). محرك خفيف: لا GetX ولا تخزين ولا إضافات —
/// نصوص وثيم جاهزان من محرك التطبيق.
void runMenuBarPanel() {
  WidgetsFlutterBinding.ensureInitialized();
  MenuBarPanelBridge.attach();
  runApp(const MenuBarPanelApp());
}

/// قبل وصول الثيم: ألوان داكنة كاملة (زجاج أقم) كي لا تُرسم لقطةٌ سوداء فوق
/// سوداء لو سبقت البياناتُ الثيم، ولا يومض الاتجاه أول إطار.
const _fallbackTheme = MenuBarPanelTheme(
  brightness: Brightness.light,
  isRtl: true,
  isGlass: false,
  fontFamily: kPanelFontFamily,
  colors: {
    'primary': 0xFF001A23,
    'primaryContainer': 0xFF001A23,
    'onPrimaryContainer': 0xFFEFF4FE,
    'secondary': 0xFFEFF4FE,
    'surface': 0xFF7A9E7E,
    'inversePrimary': 0xFFEFF4FE,
  },
);

/// جذر محرك اللوحة: اتجاه وثيم، ثم المستضيف. لا MaterialApp: لا تنقل هنا.
class MenuBarPanelApp extends StatelessWidget {
  const MenuBarPanelApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<MenuBarPanelTheme?>(
      valueListenable: MenuBarPanelBridge.theme,
      builder: (_, theme, _) {
        final config = theme ?? _fallbackTheme;
        return MediaQuery.fromView(
          view: View.of(context),
          child: Directionality(
            textDirection: config.isRtl ? TextDirection.rtl : TextDirection.ltr,
            child: Theme(
              data: config.toThemeData(),
              child: const MenuBarPanelHost(),
            ),
          ),
        );
      },
    );
  }
}

/// محتوى النافذة: مؤشر انتظار حتى أول لقطة ببيانات، ثم اللوحة.
class MenuBarPanelHost extends StatelessWidget {
  const MenuBarPanelHost({super.key});

  @override
  Widget build(BuildContext context) {
    // Overlay يوفره MaterialApp في التطبيق؛ تلميحات الأزرار والبطاقات تحتاجه هنا.
    return Overlay.wrap(
      child: ValueListenableBuilder<MenuBarPanelData?>(
        valueListenable: MenuBarPanelBridge.data,
        builder: (_, data, _) =>
            data == null || (data.loading && data.prayers.isEmpty)
            ? const MenuBarPanelLoading()
            : MenuBarPanel(
                data: data,
                onOpenApp: MenuBarPanelBridge.openApp,
                onOpenSettings: MenuBarPanelBridge.openSettings,
                onStopAdhan: MenuBarPanelBridge.stopAdhan,
                onEscape: MenuBarPanelBridge.hide,
              ),
      ),
    );
  }
}
