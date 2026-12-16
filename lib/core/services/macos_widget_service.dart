import 'dart:async';
import 'dart:developer';
import 'dart:io';

import 'package:flutter/services.dart';

import '../utils/constants/extensions/convert_number_extension.dart';

/// خدمة دمج ويدجت macOS مع نظام أوقات الصلاة
/// macOS Widget integration service with prayer times system
class MacOSWidgetService {
  static MacOSWidgetService? _instance;
  static MacOSWidgetService get instance =>
      _instance ??= MacOSWidgetService._();

  MacOSWidgetService._();

  // قناة التواصل مع Swift - Communication channel with Swift
  static const MethodChannel _channel = MethodChannel(
    'com.alheekmah.aqimApp.prayer-widget',
  );

  /// تحديث بيانات الصلاة في ويدجت macOS
  /// Update prayer data in macOS widget
  Future<void> updatePrayerData({
    required DateTime fajrTime,
    required DateTime sunriseTime,
    required DateTime dhuhrTime,
    required DateTime asrTime,
    required DateTime maghribTime,
    required DateTime ishaTime,
    required DateTime middleOfTheNightTime,
    required DateTime lastThirdOfTheNightTime,
    required String fajrName,
    required String sunriseName,
    required String dhuhrName,
    required String asrName,
    required String maghribName,
    required String ishaName,
    required String middleOfTheNightName,
    required String lastThirdOfTheNightName,
    required String hijriDay,
    required String hijriDayName,
    required String hijriMonth,
    required String hijriYear,
    required String currentPrayerName,
    required String nextPrayerName,
    required DateTime? currentPrayerTime,
    required DateTime? nextPrayerTime,
    required String appLanguage,
  }) async {
    try {
      if (!Platform.isMacOS) return;

      // تحضير البيانات للإرسال - Prepare data for sending
      final Map<String, dynamic> prayerData = {
        // أوقات الصلاة - Prayer times
        // ملاحظة: نستخدم DateTime.toString() لتطابق صيغة iOS/HomeWidget
        // (yyyy-MM-dd HH:mm:ss.SSS) لتسهيل parsing داخل Swift Widget.
        'fajrTime': fajrTime.toString(),
        'sunriseTime': sunriseTime.toString(),
        'dhuhrTime': dhuhrTime.toString(),
        'asrTime': asrTime.toString(),
        'maghribTime': maghribTime.toString(),
        'ishaTime': ishaTime.toString(),
        'middleOfTheNightTime': middleOfTheNightTime.toString(),
        'lastThirdOfTheNightTime': lastThirdOfTheNightTime.toString(),

        // أسماء الصلاة - Prayer names
        'fajrName': fajrName,
        'sunriseName': sunriseName,
        'dhuhrName': dhuhrName,
        'asrName': asrName,
        'maghribName': maghribName,
        'ishaName': ishaName,
        'middleOfTheNightName': middleOfTheNightName,
        'lastThirdOfTheNightName': lastThirdOfTheNightName,

        // التاريخ الهجري - Hijri date
        'hijriDay': hijriDay,
        'hijriDayName': hijriDayName,
        'hijriMonth': hijriMonth,
        'hijriYear': hijriYear,

        // الصلاة الحالية والقادمة - Current and next prayer
        'currentPrayerName': currentPrayerName,
        'nextPrayerName': nextPrayerName,
        'currentPrayerTime': currentPrayerTime?.toString() ?? '',
        'nextPrayerTime': nextPrayerTime?.toString() ?? '',

        // لغة التطبيق لتوجيه الـ widget
        'appLanguage': appLanguage,
        'useEnglishNumbers': '$useEnglishNumbersForArabic',

        // طابع زمني للتحديث - Update timestamp
        'lastUpdated': DateTime.now().toString(),
      };

      // إرسال البيانات إلى Swift - Send data to Swift
      await _channel.invokeMethod('updatePrayerData', prayerData);

      log(
        'تم إرسال بيانات الصلاة إلى ويدجت macOS - Prayer data sent to macOS widget successfully',
        name: 'MacOSWidgetService',
      );
    } catch (e) {
      log(
        'خطأ في تحديث بيانات الصلاة لـ macOS: $e - Error updating prayer data for macOS: $e',
        name: 'MacOSWidgetService',
      );
    }
  }

  /// كتابة بيانات الأشهر كاملة (الحالي + التالي) في مخزن الويدجت المشترك
  /// ليتمكّن الويدجت الأصلي من استخراج أوقات اليوم الصحيحة بدون تشغيل Flutter.
  /// Write full-month prayer payloads to the shared widget storage so the
  /// native widget can self-serve the correct day without the app running.
  ///
  /// [payloads]: key هو `monthly_prayer_times_<year>_<month>` أو المفتاح العام
  /// `monthly_prayer_times`، والقيمة JSON string بنفس صيغة iOS/Android.
  Future<void> updateMonthlyPrayerData(Map<String, String> payloads) async {
    try {
      if (!Platform.isMacOS) return;

      await _channel.invokeMethod('updateMonthlyPrayerData', payloads);

      log(
        'تم إرسال بيانات الأشهر إلى ويدجت macOS (${payloads.keys.join(', ')})',
        name: 'MacOSWidgetService',
      );
    } catch (e) {
      log(
        'خطأ في إرسال البيانات الشهرية لـ macOS: $e',
        name: 'MacOSWidgetService',
      );
    }
  }

  /// يكتب مفاتيح الودجات العامة (المظهر، المحتوى المخصّص، الهجري، سجلّ الصلوات)
  /// بالأسماء نفسها في iOS؛ والقيمة `null` تحذف المفتاح. الأخطاء تصل إلى المستدعي.
  Future<void> saveWidgetData(Map<String, Object?> values) async {
    if (!Platform.isMacOS) return;
    await _channel.invokeMethod('saveWidgetData', values);
  }

  /// يقرأ مفتاحاً من مخزن الودجات المشترك، بما فيه ما كتبته الودجت نفسها.
  Future<T?> getWidgetData<T>(String key) async {
    if (!Platform.isMacOS) return null;
    final value = await _channel.invokeMethod<Object?>('getWidgetData', {
      'key': key,
    });
    return value is T ? value : null;
  }

  /// يستدعي [onClick] برابط كل نقرة على ودجت (`aqim://…`)، ومنها نقرة شغّلت التطبيق.
  Future<void> listenForWidgetClicks(void Function(Uri uri) onClick) async {
    if (!Platform.isMacOS) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'widgetClicked') {
        throw MissingPluginException(call.method);
      }
      final uri = Uri.tryParse('${call.arguments}');
      if (uri != null) onClick(uri);
    });
    try {
      final initial = await _channel.invokeMethod<String>(
        'takeInitialWidgetUrl',
      );
      final uri = initial == null ? null : Uri.tryParse(initial);
      if (uri != null) onClick(uri);
    } catch (e) {
      log('takeInitialWidgetUrl failed: $e', name: 'MacOSWidgetService');
    }
  }

  /// إعادة تحميل جميع timelines للويدجت
  /// Reload all widget timelines
  Future<void> reloadAllTimelines() async {
    try {
      if (!Platform.isMacOS) return;

      await _channel.invokeMethod('reloadAllTimelines');

      log(
        'تم إعادة تحميل timelines للويدجت - Widget timelines reloaded successfully',
        name: 'MacOSWidgetService',
      );
    } catch (e) {
      log(
        'خطأ في إعادة تحميل timelines: $e - Error reloading timelines: $e',
        name: 'MacOSWidgetService',
      );
    }
  }

  /// تحديث ويدجت معين
  /// Update specific widget
  Future<void> reloadTimeline(String widgetKind) async {
    try {
      if (!Platform.isMacOS) return;

      await _channel.invokeMethod('reloadTimeline', {'widgetKind': widgetKind});

      log(
        'تم إعادة تحميل timeline للويدجت $widgetKind - Timeline reloaded for widget $widgetKind',
        name: 'MacOSWidgetService',
      );
    } catch (e) {
      log(
        'خطأ في إعادة تحميل timeline للويدجت $widgetKind: $e - Error reloading timeline for widget $widgetKind: $e',
        name: 'MacOSWidgetService',
      );
    }
  }

  /// تهيئة الخدمة
  /// Initialize service
  Future<void> initialize() async {
    try {
      if (!Platform.isMacOS) return;

      await _channel.invokeMethod('initialize');

      log(
        'تم تهيئة خدمة ويدجت macOS - macOS widget service initialized successfully',
        name: 'MacOSWidgetService',
      );
    } catch (e) {
      log(
        'خطأ في تهيئة خدمة ويدجت macOS: $e - Error initializing macOS widget service: $e',
        name: 'MacOSWidgetService',
      );
    }
  }
}
