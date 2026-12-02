import 'dart:async';

import 'package:connectivity_kit/connectivity_kit.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:get/get.dart';
import 'package:get_it/get_it.dart';
import 'package:get_storage/get_storage.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '/core/widgets/local_notification/controller/local_notifications_controller.dart';
import '/presentation/controllers/settings_controller.dart';
import '../../presentation/controllers/theme_controller.dart';
import '../../presentation/feedback/controller/feedback_controller.dart';
import '../../presentation/ourApp/controller/our_apps_controller.dart';
import '../../presentation/prayers/features/presentation/prayer_features_binding.dart';
import '../../presentation/prayers/prayers.dart';
import '../../presentation/ramadan/events.dart';
import '../../presentation/splash/splash.dart';
import '../../presentation/whats_new/whats_new.dart';
import '../utils/helpers/rate_app_helper.dart';

final sl = GetIt.instance;

class ServicesLocator {
  Future<void> init() async {
    await Future.wait([GetStorage.init('AdhanSounds')]);

    PrayerFeaturesBinding().dependencies();

    // Controllers
    sl.registerLazySingleton<ThemeController>(
      () => Get.put<ThemeController>(ThemeController(), permanent: true),
    );

    sl.registerLazySingleton<SettingsController>(
      () => Get.put<SettingsController>(SettingsController(), permanent: true),
    );

    sl.registerLazySingleton<SplashScreenController>(
      () => Get.put<SplashScreenController>(
        SplashScreenController(),
        permanent: true,
      ),
    );

    sl.registerLazySingleton<WhatsNewController>(
      () => Get.put<WhatsNewController>(WhatsNewController(), permanent: true),
    );

    sl.registerLazySingleton<LocalNotificationsController>(
      () => Get.put<LocalNotificationsController>(
        LocalNotificationsController(),
        permanent: true,
      ),
    );

    sl.registerLazySingleton<AdhanController>(
      () => Get.put<AdhanController>(AdhanController(), permanent: true),
    );

    sl.registerLazySingleton<PrayersNotificationsCtrl>(
      () => Get.put<PrayersNotificationsCtrl>(
        PrayersNotificationsCtrl(),
        permanent: true,
      ),
    );

    sl.registerLazySingleton<OurAppsController>(
      () => Get.put<OurAppsController>(OurAppsController(), permanent: true),
    );

    sl.registerLazySingleton<FeedbackController>(
      () => Get.put<FeedbackController>(FeedbackController(), permanent: true),
    );

    sl.registerLazySingleton<RamadanController>(
      () => Get.put<RamadanController>(RamadanController(), permanent: true),
    );

    // منطق شريط القوائم على macOS؛ لا يفعل شيئًا على غيره.
    sl.registerLazySingleton<MenuBarController>(
      () => Get.put<MenuBarController>(MenuBarController(), permanent: true),
    );

    // بوابة التقييم التلقائية: تعدّ الإطلاق وتخزّن الحالة داخل المنصة.
    RateAppHelper.initReviewGate();
    try {
      final TimezoneInfo timezone = await FlutterTimezone.getLocalTimezone();
      final String timeZoneName = timezone.identifier;
      tz.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation(timeZoneName));
    } catch (_) {
      // Fallback gracefully if plugin not available or throws
      tz.initializeTimeZones();
      // tz.local uses platform default when available
      // No explicit setLocalLocation to avoid crashing on unsupported platforms
    }
  }

  /// يسجّل خدمة الاتصال ومتحكّمها في GetX — مرة واحدة لكل عملية — ويعيد
  /// الخدمة. مسار مشترك بين [main] والمهمة المستقلة (headless): تلك العملية
  /// لا تمرّ بـmain()، و`ConnectionController` يرمي بلا `ConnectionService`.
  static Future<ConnectionService> registerConnectionService({
    ConnectionService? service,
  }) async {
    final registered = Get.isRegistered<ConnectionService>()
        ? Get.find<ConnectionService>()
        : Get.put<ConnectionService>(
            service ??
                ConnectionService(
                  options: const ConnectionOptions(enableReachability: true),
                ),
            permanent: true,
          );
    await registered.init();
    if (!Get.isRegistered<ConnectionController>()) {
      Get.put<ConnectionController>(
        ConnectionController(service: registered),
        permanent: true,
      );
    }
    return registered;
  }
}
