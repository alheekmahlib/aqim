import 'dart:async';
import 'dart:developer';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';

/// جسر قناة شريط القوائم على macOS: `com.alheekmah.aqimApp.menu_bar`.
///
/// الاستدعاءات تذهب إلى Swift (انظر `macos/Runner/MenuBarController.swift`)،
/// وأحداث Swift تُسلَّم إلى [onEvent]. خارج macOS لا يفعل شيئًا، ولا يُرمى خطأ:
/// يُسجَّل فقط (نمط `MacOSWidgetService`). المنطق في `MenuBarController`.
class MacOSMenuBarService {
  static MacOSMenuBarService? _instance;
  static MacOSMenuBarService get instance =>
      _instance ??= MacOSMenuBarService._();
  MacOSMenuBarService._();

  /// للاختبار: يتجاهل النسخة القائمة ومستمعها ليُربط القناة من جديد داخل
  /// منطقة الاختبار الحالية (المستمع يُربط مرة واحدة في منطق الإنتاج).
  @visibleForTesting
  static void resetForTesting() => _instance = null;

  static const MethodChannel channel = MethodChannel(
    'com.alheekmah.aqimApp.menu_bar',
  );

  /// يستقبل أحداث Swift باسمه وحمولته النصية:
  /// `didWake`، و`surfaceChanged` ('main' | 'hidden') لنافذة التطبيق، و`panelShown`
  /// و`panelHidden` للوحة (محرك ثانٍ)، و`menuAction` ('open' | 'settings' |
  /// 'stopAdhan').
  void Function(String event, String? payload)? onEvent;

  bool _attached = false;

  /// يربط مستمع الأحداث مرة واحدة لكل عملية.
  void attach() {
    if (!Platform.isMacOS || _attached) return;
    _attached = true;
    channel.setMethodCallHandler((call) async {
      final args = call.arguments;
      onEvent?.call(
        call.method,
        args is String ? args : (args is Map ? args['value'] as String? : null),
      );
    });
  }

  /// هل المنصّة تدعم الوضع؟ (macOS 13 فأعلى: `SMAppService` لتسجيل الدخول.)
  Future<bool> isSupported() async {
    try {
      if (!Platform.isMacOS) return false;
      return await channel.invokeMethod<bool>('isSupported') ?? false;
    } catch (e) {
      log('isSupported failed: $e', name: 'MacOSMenuBarService');
      return false;
    }
  }

  /// يركّب/يزيل أيقونة الشريط ويسجّل/يلغي التشغيل مع تسجيل الدخول.
  Future<void> setEnabled(bool enabled) =>
      _invoke('setEnabled', {'enabled': enabled});

  /// حالة التشغيل مع تسجيل الدخول كما يراها النظام:
  /// enabled | requiresApproval | disabled | notFound | unsupported.
  Future<String> loginItemStatus() async {
    try {
      if (!Platform.isMacOS) return 'unsupported';
      return await channel.invokeMethod<String>('loginItemStatus') ??
          'unsupported';
    } catch (e) {
      log('loginItemStatus failed: $e', name: 'MacOSMenuBarService');
      return 'unsupported';
    }
  }

  /// تلميح الأيقونة؛ نص فارغ يعيد اسم التطبيق.
  Future<void> setTooltip(String text) => _invoke('setTooltip', {'text': text});

  /// عناصر القائمة الأصلية للنقر الأيمن (نصوص مترجمة من Dart).
  Future<void> setContextMenu({
    required String openLabel,
    required String settingsLabel,
    required String quitLabel,
  }) => _invoke('setContextMenu', {
    'open': openLabel,
    'settings': settingsLabel,
    'quit': quitLabel,
  });

  /// يظهر النافذة الكاملة (يرسل Swift بعدها حدث `surfaceChanged('main')`).
  Future<void> showMainWindow() => _invoke('showMainWindow');

  /// يمرر لقطة اللوحة (نصوص جاهزة) إلى محركها الثاني عبر Swift.
  Future<void> updatePanel(Map<String, Object?> snapshot) =>
      _invoke('updatePanel', snapshot);

  /// يمرر ثيم اللوحة (ألوان واتجاه وخط) إلى محركها الثاني عبر Swift.
  Future<void> updatePanelTheme(Map<String, Object?> theme) =>
      _invoke('updatePanelTheme', theme);

  Future<void> openLoginItemSettings() => _invoke('openLoginItemSettings');

  Future<void> _invoke(String method, [Object? arguments]) async {
    try {
      if (!Platform.isMacOS) return;
      await channel.invokeMethod<void>(method, arguments);
    } catch (e) {
      log('$method failed: $e', name: 'MacOSMenuBarService');
    }
  }
}
