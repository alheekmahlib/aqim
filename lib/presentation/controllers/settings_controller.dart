import 'dart:async' show unawaited;
import 'dart:developer' show log;
import 'dart:io' show Platform;
import 'dart:ui' show Locale;

import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '../../core/services/languages/localization_controller.dart';
import '../../core/services/prayer_countdown_notification_service.dart';
import '../../core/utils/constants/shared_preferences_constants.dart';
import '../../core/widgets/home_widget/home_widget.dart';
import 'general/general_controller.dart';

class SettingsController extends GetxController {
  static SettingsController get instance =>
      GetInstance().putOrFind(() => SettingsController());
  Locale? initialLang;
  RxString languageName = 'العربية'.obs;
  RxString languageFont = 'naskh'.obs;
  // RxString languageFont2 = 'cairo'.obs;
  RxBool settingsSelected = false.obs;
  final box = GetStorage();

  /// «استخدام الأرقام الإنجليزية» حين تكون لغة التطبيق العربية.
  late final RxBool isUseEnglishNumbers =
      (box.read<bool>(USE_ENGLISH_NUMBERS) ?? false).obs;

  Future<void> toggleEnglishNumbers() async {
    isUseEnglishNumbers.toggle();
    await box.write(USE_ENGLISH_NUMBERS, isUseEnglishNumbers.value);
    // النصوص المحوّلة الأرقام تُبنى من جديد، ومنها ReactiveNumberText.
    LocalizationController.instance.update(['changeLanguage']);
    await Get.forceAppUpdate();
    // الإشعار الدائم والنشاط الحي والودجات نصوصها مصوغة سلفًا؛ تُعاد كتابتها.
    unawaited(PrayerCountdownNotificationService.instance.onLocaleChanged());
    if ((Platform.isIOS || Platform.isAndroid || Platform.isMacOS) &&
        GeneralController.instance.state.activeLocation.value) {
      unawaited(PrayersWidgetConfig().updatePrayersDate());
    }
  }

  // معالجة أكواد اللغات للتأكد من توافقها - Handle language codes to ensure compatibility
  // Handle Filipino language code mapping (fil <-> ph)
  static String _normalizeLanguageCode(String languageCode) {
    switch (languageCode.toLowerCase()) {
      case 'ph': // Philippines country code sometimes used incorrectly as language code
        return 'fil'; // Correct Filipino language code
      case 'fil':
        return 'fil';
      default:
        return languageCode;
    }
  }

  void setLocale(Locale value) {
    initialLang = value;
    update();
  }

  void loadLang() {
    String? langCode = box.read('lang');
    String? langName = box.read('langName') ?? 'العربية';
    String? langFont = box.read('languageFont') ?? 'naskh';
    // String? langFont2 =
    //     await box.read("languageFont2");

    log('Lang code: $langCode'); // Add this line to debug the value of langCode

    if (langCode == null || langCode.isEmpty) {
      initialLang = const Locale('ar', 'AE');
    } else {
      // تطبيع كود اللغة للتأكد من توافقه - Normalize language code for compatibility
      String normalizedLangCode = _normalizeLanguageCode(langCode);
      initialLang = Locale(normalizedLangCode,
          ''); // Make sure langCode is not null or invalid here
    }

    languageName.value = langName;
    languageFont.value = langFont;
    // languageFont2.value = langFont2;

    log('get lang $initialLang');
  }
}
