import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_app_info/flutter_app_info.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:get_storage/get_storage.dart';
import 'package:nominatim_geocoding/nominatim_geocoding.dart';
import 'package:timezone/data/latest.dart' as tz;

import '/core/services/languages/dependency_inj.dart' as dep;
import 'core/services/notifications_helper.dart';
import 'core/services/services_locator.dart';
import 'my_app.dart';
import 'presentation/feedback/data/feedback_queue.dart';
import 'presentation/prayers/widgets/menu_bar/menu_bar_panel_app.dart';

/// نقطة دخول محرك لوحة شريط القوائم على macOS (يستدعيها Swift بالاسم من هذا
/// الملف: الجذر الذي يبحث فيه المحرك عن نقطة الدخول).
@pragma('vm:entry-point')
void menuBarMain() => runMenuBarPanel();

Future<void> main() async {
  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);
  Map<String, Map<String, String>> languages = await dep.init();
  await initializeApp();
  runApp(
    AppInfo(
      data: await AppInfoData.get(),
      child: MyApp(languages: languages),
    ),
  );
}

Future<void> initializeApp() async {
  Future.delayed(const Duration(seconds: 0));
  await GetStorage.init();

  // خدمة الاتصال + طابور الملاحظات: إرسال مؤجَّل يستأنف تلقائيًا عند
  // عودة الاتصال. التسجيل مشترك مع مهمة الخلفية المستقلة.
  final service = await ServicesLocator.registerConnectionService();
  await FeedbackQueue.init(service);
  // Always initialize services (register controllers, timezone, etc.)
  await ServicesLocator().init();
  tz.initializeTimeZones();
  if (Platform.isMacOS || Platform.isLinux || Platform.isWindows) {
    await NominatimGeocoding.init();
  }
  await NotifyHelper().ensureInitialized();

  // Ensure splash is removed on all platforms
  FlutterNativeSplash.remove();
}
