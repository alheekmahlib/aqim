import 'dart:convert' show jsonEncode;

import 'package:adhan/adhan.dart';

import '../../features/domain/prayer_feature_preferences.dart';
import '../../features/domain/prayer_id.dart';
import 'selected_adhan_sound.dart';
import 'stable_hash.dart';

/// المنصة التي تُبنى لها الخطة: تحدد الأفق وصيغة اسم الصوت.
enum NotificationPlatform { ios, android, macos }

/// إعدادات تنبيهات الصيام في رمضان.
class FastingNotificationSettings {
  const FastingNotificationSettings({
    this.suhoorEnabled = false,
    this.iftarEnabled = false,
    this.lastTenNightsEnabled = false,
    this.suhoorMinutes = 60,
    this.iftarMinutes = 30,
  });

  final bool suhoorEnabled;
  final bool iftarEnabled;
  final bool lastTenNightsEnabled;

  /// دقائق السحور قبل الفجر.
  final int suhoorMinutes;

  /// دقائق التذكير قبل المغرب للإفطار.
  final int iftarMinutes;

  /// عدد الأنواع المفعّلة (0 إلى 3).
  int get enabledTypes =>
      (suhoorEnabled ? 1 : 0) +
      (iftarEnabled ? 1 : 0) +
      (lastTenNightsEnabled ? 1 : 0);

  List<Object> get signatureParts => [
    suhoorEnabled,
    iftarEnabled,
    lastTenNightsEnabled,
    suhoorMinutes,
    iftarMinutes,
  ];
}

/// لقطة من كل ما يؤثر في خطة الإشعارات. تُنسخ معاملات الحساب عند الإنشاء،
/// فتغيير الحالة الحية بعدها لا يغيّر اللقطة ولا توقيعها.
class NotificationPlanInputs {
  NotificationPlanInputs({
    required this.platform,
    required this.coordinates,
    required CalculationParameters params,
    Map<PrayerId, int> iqamaOffsetMinutes = defaultIqamaOffsetMinutes,
    Map<PrayerId, String> adhanTypes = const {},
    this.iqamaEnabled = false,
    PrayerFeaturePreferences? reminders,
    this.fasting = const FastingNotificationSettings(),
    this.hijriAdjustDays = 0,
    this.locale = '',
    this.sound = const SelectedAdhanSound(),
  }) : params = _copyParams(params),
       iqamaOffsetMinutes = Map.unmodifiable(iqamaOffsetMinutes),
       adhanTypes = Map.unmodifiable(adhanTypes),
       reminders = reminders ?? PrayerFeaturePreferences();

  /// إزاحات الإقامة الافتراضية، مطابقة لـ `IqamaOffsets`.
  static const Map<PrayerId, int> defaultIqamaOffsetMinutes = {
    PrayerId.fajr: 25,
    PrayerId.dhuhr: 15,
    PrayerId.asr: 15,
    PrayerId.maghrib: 10,
    PrayerId.isha: 15,
  };

  /// نوع الإشعار الذي يعني «لا إشعار» لصلاة ما.
  static const String noNotification = 'nothing';

  /// نوع الإشعار بصوت الأذان الكامل.
  static const String adhanSoundType = 'sound';

  /// دقة الإحداثيات في التوقيع: نحو 11 مترًا، فلا يتغير التوقيع مع اهتزاز
  /// قراءة الموقع ولا تتغير المواقيت فعليًا بهذا الفرق.
  static const int coordinateSignatureDecimals = 4;

  final NotificationPlatform platform;
  final Coordinates coordinates;

  /// نسخة خاصة من معاملات الحساب، ومعها تعديلات المستخدم للمواقيت.
  final CalculationParameters params;

  /// دقائق الإقامة بعد الأذان لكل صلاة.
  final Map<PrayerId, int> iqamaOffsetMinutes;

  /// نوع إشعار الأذان لكل صلاة: nothing أو silent أو bell أو sound. الغائب
  /// يعني nothing.
  final Map<PrayerId, String> adhanTypes;
  final bool iqamaEnabled;

  /// تفضيلات تذكير ما قبل الصلاة.
  final PrayerFeaturePreferences reminders;
  final FastingNotificationSettings fasting;

  /// تعديل المستخدم للتاريخ الهجري بالأيام (adjustHijriDays).
  final int hijriAdjustDays;

  /// لغة النصوص؛ تدخل في التوقيع لأن تغييرها يغيّر نصوص الإشعارات.
  final String locale;
  final SelectedAdhanSound sound;

  /// نوع إشعار الأذان لصلاة، أو nothing.
  String adhanTypeFor(PrayerId prayer) => adhanTypes[prayer] ?? noNotification;

  bool adhanEnabledFor(PrayerId prayer) =>
      adhanTypeFor(prayer) != noNotification;

  /// عدد الصلوات التي لها إشعار أذان.
  int get enabledAdhanCount => PrayerId.values.where(adhanEnabledFor).length;

  /// عدد الصلوات التي لها أذان بالصوت الكامل.
  int get adhanWithSoundCount => PrayerId.values
      .where((prayer) => adhanTypeFor(prayer) == adhanSoundType)
      .length;

  Duration iqamaOffsetFor(PrayerId prayer) => Duration(
    minutes:
        iqamaOffsetMinutes[prayer] ?? defaultIqamaOffsetMinutes[prayer] ?? 0,
  );

  /// توقيع ثابت للمدخلات: يتغير إذا تغير أي شيء يغيّر الخطة.
  late final String signature = stableHash(jsonEncode(_signatureParts()));

  List<Object?> _signatureParts() {
    final adjustments = params.adjustments;
    final methodAdjustments = params.methodAdjustments;
    return [
      platform.name,
      coordinates.latitude.toStringAsFixed(coordinateSignatureDecimals),
      coordinates.longitude.toStringAsFixed(coordinateSignatureDecimals),
      params.method.name,
      params.fajrAngle,
      params.maghribAngle,
      params.ishaAngle,
      params.ishaInterval,
      params.madhab.name,
      params.highLatitudeRule.name,
      _adjustmentParts(adjustments),
      _adjustmentParts(methodAdjustments),
      [for (final prayer in PrayerId.values) iqamaOffsetFor(prayer).inMinutes],
      [for (final prayer in PrayerId.values) adhanTypeFor(prayer)],
      iqamaEnabled,
      _reminderParts(reminders),
      fasting.signatureParts,
      hijriAdjustDays,
      locale,
      sound.signatureParts,
    ];
  }

  static List<int> _adjustmentParts(PrayerAdjustments a) => [
    a.fajr,
    a.sunrise,
    a.dhuhr,
    a.asr,
    a.maghrib,
    a.isha,
  ];

  static List<Object?> _reminderParts(PrayerFeaturePreferences preferences) => [
    preferences.enabled,
    preferences.minutes,
    for (final prayer in PrayerId.values) ...[
      preferences.includesPrayer(prayer),
      preferences.overrides[prayer]?.minutes,
    ],
  ];

  static CalculationParameters _copyParams(CalculationParameters source) {
    PrayerAdjustments copy(PrayerAdjustments a) => PrayerAdjustments(
      fajr: a.fajr,
      sunrise: a.sunrise,
      dhuhr: a.dhuhr,
      asr: a.asr,
      maghrib: a.maghrib,
      isha: a.isha,
    );
    return CalculationParameters(
      method: source.method,
      fajrAngle: source.fajrAngle,
      maghribAngle: source.maghribAngle,
      ishaAngle: source.ishaAngle,
      ishaInterval: source.ishaInterval,
      madhab: source.madhab,
      highLatitudeRule: source.highLatitudeRule,
      adjustments: copy(source.adjustments),
      methodAdjustments: copy(source.methodAdjustments),
    );
  }
}
