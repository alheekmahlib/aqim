part of '../../../prayers.dart';

const int _kPrayerNotificationsBaseId = 20000;
const int _kPrayerNotificationsDayStride = 10;
const int _kPrayerOpenAppReminderBaseId = 21000;

/// علم GetStorage يوثق وجود تذكيرات مجدولة فعليًا؛ يمنع تكرار الإلغاء
/// الدوري للميزة المعطلة دون حاجة.
const String _kPrayerRemindersScheduledFlag = 'prayer_reminders_scheduled';

/// علم GetStorage يوثق وجود فترات تصميت مجدولة فعليًا.
const String _kPrayerSilenceScheduledFlag = 'prayer_silence_scheduled';

/// خانات الإقامة داخل كتلة اليوم (الصلوات 0-4 والإقامة 5-9).
const int _kIqamaSlotOffset = 5;

/// سياسة جدولة الأذان والإقامة ضمن حد iOS البالغ 64 إشعارًا محجوزًا.
/// iOS يُبقي أقرب 64 إشعارًا زمنيًا ويحذف الباقي بصمت، لذا تُدار الخانات صراحة.
class IqamaSchedulePolicy {
  static const int iOSPendingNotificationsLimit = 64;

  /// خانات محجوزة لمنشورات الخادم وإشعارات أخرى خارج نطاق الصلوات.
  static const int reservedSlots = 4;

  /// نافذة الإقامة على iOS: اليوم + الغد فقط (تتجدد مع كل تشغيل/مهمة خلفية).
  static const int iOSIqamaWindowDays = 2;

  /// نافذة تذكير ما قبل الصلاة على iOS: اليوم + الغد (10 خانات).
  static const int iOSReminderWindowDays = 2;

  /// أقصى عدد أيام جدولة أذان على iOS (كما كان قبل الميزانية الديناميكية).
  static const int iOSAdhanMaxDays = 10;

  /// الحد الأدنى للأفق حتى مع اشتداد الضغط على الخانات.
  static const int minAdhanDays = 2;

  /// عدد أيام جدولة الأذان على iOS وفق الخانات المتاحة.
  static int adhanDaysForIOS({
    required int enabledAdhanCount,
    required bool iqamaEnabled,
    required bool ramadanActive,
    bool remindersEnabled = false,
  }) {
    if (enabledAdhanCount <= 0) return minAdhanDays;
    const adhanCount = 5;
    final iqamaSlots = iqamaEnabled ? iOSIqamaWindowDays * adhanCount : 0;
    // رمضان: 3 أنواع × 5 أيام على iOS في أسوأ الأحوال.
    final ramadanSlots = ramadanActive ? 15 : 0;
    const openAppReminders = 5;
    final reminderSlots = remindersEnabled
        ? iOSReminderWindowDays * adhanCount
        : 0;
    final available =
        iOSPendingNotificationsLimit -
        reservedSlots -
        iqamaSlots -
        ramadanSlots -
        openAppReminders -
        reminderSlots;
    return (available ~/ enabledAdhanCount).clamp(
      minAdhanDays,
      iOSAdhanMaxDays,
    );
  }

  /// عدد أيام جدولة الإقامة: نافذة قصيرة متجددة على iOS وكامل الأفق فيما عداها.
  static int iqamaDaysToSchedule() {
    return Platform.isIOS ? iOSIqamaWindowDays : _daysToSchedule();
  }

  /// نافذة تذكير ما قبل الصلاة: اليوم + الغد على iOS (ضمن الميزانية)،
  /// وكامل أفق المنصة فيما عداها — تتجدد مع كل تشغيل ومهمة دورية.
  static int reminderDaysToSchedule() {
    return Platform.isIOS ? iOSReminderWindowDays : _daysToSchedule();
  }

  /// أقصى مدى للإلغاء: الأفق الديناميكي قد يتقلص بعد جدولة أوسع سابقًا،
  /// فيُلغى دائمًا على أقصى مدى ممكن لكل منصة.
  static int maxReminderDaysToCancel() => _maxDaysToCancel();
}

int _prayerKeyFromIndex(int prayerIndex) {
  switch (prayerIndex) {
    case 0:
      return 0; // Fajr
    case 2:
      return 1; // Dhuhr
    case 3:
      return 2; // Asr
    case 4:
      return 3; // Maghrib
    case 5:
      return 4; // Isha
    default:
      throw ArgumentError.value(prayerIndex, 'prayerIndex', 'Unsupported');
  }
}

int _scheduledPrayerNotificationId({required int prayerKey, required int day}) {
  return _kPrayerNotificationsBaseId +
      (day * _kPrayerNotificationsDayStride) +
      prayerKey;
}

int _scheduledIqamaNotificationId({required int prayerKey, required int day}) {
  return _kPrayerNotificationsBaseId +
      (day * _kPrayerNotificationsDayStride) +
      _kIqamaSlotOffset +
      prayerKey;
}

int _openAppReminderIdForPrayer(int prayerKey) {
  return _kPrayerOpenAppReminderBaseId + prayerKey;
}

/// عدد الأذان المفعلة حاليًا (نوع إشعار غير nothing للصلوات الخمس).
int _enabledAdhanNotificationCount() {
  final adhanStorage = GetStorage('AdhanSounds');
  const prayerNames = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
  int count = 0;
  for (final name in prayerNames) {
    final type = adhanStorage.read<String?>('scheduledAdhan_$name');
    if (type != null && type != 'nothing') count++;
  }
  return count;
}

/// عدد الصلوات المضبوطة على الأذان الكامل.
int fullAdhanPrayerCount() {
  final adhanStorage = GetStorage('AdhanSounds');
  const prayerNames = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
  return prayerNames
      .where((n) => adhanStorage.read<String?>('scheduledAdhan_$n') == 'sound')
      .length;
}

/// أندرويد: يفرغ خانات المنبّهات قبل الجدولة — تجاوز الحدّ يُفشل الجدولة كلها —
/// ويحذف الفائت الذي لم يُعرض كي لا يظهر دفعة واحدة بعد إعادة التشغيل.
Future<void> _releaseAndroidAlarmSlots() async {
  if (!Platform.isAndroid) return;
  final pending = await NotifyHelper().pendingNotificationTimes();
  if (pending == null) return;
  final ids = AndroidSchedulePolicy.idsToRelease(
    pending: pending,
    now: DateTime.now(),
    horizonDays: _daysToSchedule(),
    baseId: _kPrayerNotificationsBaseId,
    dayStride: _kPrayerNotificationsDayStride,
  );
  for (final id in ids) {
    await NotifyHelper().cancelNotification(id);
    await _yieldToUi();
  }
}

/// هل إشعارات الصيام (السحور/الإفطار/العشر الأواخر) مفعلة في رمضان حاليًا؟
bool _isRamadanNotificationsActive() {
  try {
    final ramadan = RamadanController.instance;
    final inRamadan = ramadan.hijriNow.hMonth == 9;
    if (!inRamadan) return false;
    return ramadan.suhoorEnabled.value ||
        ramadan.iftarEnabled.value ||
        ramadan.lastTenNightsEnabled.value;
  } catch (_) {
    return false;
  }
}

/// عدد أنواع إشعارات الصيام المفعّلة في رمضان حاليًا (0–3): تدخل في حساب
/// الأفق الموحّد على macOS.
int _enabledFastingTypesPerDay() {
  try {
    final ramadan = RamadanController.instance;
    if (ramadan.hijriNow.hMonth != 9) return 0;
    var count = 0;
    if (ramadan.suhoorEnabled.value) count++;
    if (ramadan.iftarEnabled.value) count++;
    if (ramadan.lastTenNightsEnabled.value) count++;
    return count;
  } catch (_) {
    return 0;
  }
}

/// هل توجد إشعارات تُملأ نافذتها؟ iOS: الأذان فقط كما كان (نافذتا الإقامة
/// والتذكير تتجددان بالمسارات الدورية). macOS: أي إشعار صلاة أو صيام، فالأفق
/// موحّد ولا مسار دوري سوى الملء — ومَن فعّل التذكير فقط له نافذة تُفرغ أيضًا.
bool _hasRefillableNotifications() => Platform.isMacOS
    ? (enabledPrayerNotificationCount() > 0 || _enabledFastingTypesPerDay() > 0)
    : _enabledAdhanNotificationCount() > 0;

/// أفق إشعارات الصيام على macOS = الأفق الموحّد لكل إشعارات الصلاة (فلا تُحجز
/// له 15 يومًا ثابتة فوق الميزانية)؛ null على غيره فتبقى نافذة المنصة كما هي.
int? macOsFastingHorizonDays() => Platform.isMacOS ? _daysToSchedule() : null;

int _daysToSchedule() {
  if (Platform.isAndroid) {
    return AndroidSchedulePolicy.horizonDays(
      enabledAdhanCount: _enabledAdhanNotificationCount(),
      fullAdhanCount: fullAdhanPrayerCount(),
      iqamaEnabled:
          AdhanController.instance.state.iqamaNotificationsEnabled.value,
      remindersEnabled: _prayerRemindersEnabled(),
    );
  }
  if (Platform.isMacOS) {
    // أفق موحّد ضمن حدّ الـ100: حدّ macOS يحذف المحجوز عشوائيًا عند تجاوزه.
    return MacOSSchedulePolicy.horizonDays(
      enabledAdhanCount: _enabledAdhanNotificationCount(),
      iqamaEnabled:
          AdhanController.instance.state.iqamaNotificationsEnabled.value,
      remindersEnabled: _prayerRemindersEnabled(),
      fastingTypesPerDay: _enabledFastingTypesPerDay(),
    );
  }
  // iOS: أفق ديناميكي ضمن ميزانية الـ 64 إشعارًا.
  return IqamaSchedulePolicy.adhanDaysForIOS(
    enabledAdhanCount: _enabledAdhanNotificationCount(),
    iqamaEnabled:
        AdhanController.instance.state.iqamaNotificationsEnabled.value,
    ramadanActive: _isRamadanNotificationsActive(),
    remindersEnabled: _prayerRemindersEnabled(),
  );
}

/// هل تذكير ما قبل الصلاة مفعّل في إعدادات المميزات؟ (قراءة مباشرة من
/// التخزين لتعمل في عزل الخلفية أيضًا دون الاعتماد على حقن GetX.)
bool _prayerRemindersEnabled() {
  try {
    return StoredPrayerFeatureSettings(
      GetStorage(),
    ).read()[PrayerFeature.reminder].enabled;
  } catch (_) {
    return false;
  }
}

/// عدد أنواع إشعارات الصلاة المفعلة الآن (يُقرأ من التخزين مباشرة ليصلح
/// قبل تهيئة المتحكّلات). إشعارات رمضان غير محسوبة: من يفعّلها يفعّل الأذان
/// عمليًا.
int enabledPrayerNotificationCount() {
  var count = _enabledAdhanNotificationCount();
  if (GetStorage().read<bool>(IQAMA_NOTIFICATIONS_ENABLED) ?? false) count++;
  if (_prayerRemindersEnabled()) count++;
  return count;
}

/// هل تُطلب استيقاظات الخلفية لأجل إشعارات الصلاة؟ iOS وAndroid، ومع إشعارات
/// مفعّلة، وحين يفيد الملء صاحبَها (يُقرأ من التخزين مباشرة): تحديد الموقع
/// مفعّل، أو يوجد موقع مخزَّن تُملأ منه المواقيت لمن أطفأه. ومن اختار مدينة
/// يدويًا علمُ الموقع عنده مفعّل فيشمله الشرط الأول.
bool shouldRegisterPrayerBackgroundTasks() {
  return AdhanWindowPolicy.shouldRunBackgroundTasks(
    supported: Platform.isIOS || Platform.isAndroid,
    enabledNotificationCount: enabledPrayerNotificationCount(),
    locationActive: GetStorage().read<bool>(ACTIVE_LOCATION) ?? false,
    hasStoredLocation: PrayerCacheManager.getStoredLocation() != null,
  );
}

/// موعد أذان الصلاة بعد dayOffset أيام من اليوم؛ null إن لم تجهز المواقيت.
DateTime? _reminderPrayerTime(PrayerId prayer, int dayOffset) {
  final athanCtrl = AdhanController.instance;
  if (athanCtrl.state.prayerTimes == null) return null;
  final dateComponents = DateComponents.from(
    AdhanWindowPolicy.addCalendarDays(DateTime.now(), dayOffset),
  );
  final prayerTimes = PrayerTimes(
    athanCtrl.state.coordinates,
    dateComponents,
    athanCtrl.state.params,
  );
  final adhanPrayer = switch (prayer) {
    PrayerId.fajr => Prayer.fajr,
    PrayerId.dhuhr => Prayer.dhuhr,
    PrayerId.asr => Prayer.asr,
    PrayerId.maghrib => Prayer.maghrib,
    PrayerId.isha => Prayer.isha,
  };
  return prayerTimes.timeForPrayer(adhanPrayer);
}

LocalPrayerReminderScheduler _reminderScheduler() =>
    LocalPrayerReminderScheduler(
      prayerTimeFor: _reminderPrayerTime,
      daysToSchedule: IqamaSchedulePolicy.reminderDaysToSchedule,
      maxDaysToCancel: IqamaSchedulePolicy.maxReminderDaysToCancel,
      yieldBetweenOps: _yieldToUi,
      pendingIds: () => NotifyHelper().pendingNotificationIds(),
      schedule:
          ({
            required id,
            required time,
            required title,
            required summary,
            required body,
            required payload,
          }) => NotifyHelper().scheduledNotification(
            reminderId: id,
            title: title,
            summary: summary,
            body: body,
            isRepeats: false,
            time: time,
            payload: payload,
          ),
      cancel: NotifyHelper().cancelNotification,
    );

/// موعد إقامة الصلاة (أذان + إزاحة) بعد dayOffset أيام؛ مستقل عن تفعيل
/// إشعارات الإقامة، وnull إن لم تجهز المواقيت.
DateTime? _silenceIqamaTime(PrayerId prayer, int dayOffset) {
  final athanCtrl = AdhanController.instance;
  final adhan = _reminderPrayerTime(prayer, dayOffset);
  if (adhan == null) return null;
  final prayerIndex = switch (prayer) {
    PrayerId.fajr => 0,
    PrayerId.dhuhr => 2,
    PrayerId.asr => 3,
    PrayerId.maghrib => 4,
    PrayerId.isha => 5,
  };
  return adhan.add(athanCtrl.state.iqamaOffsets.durationByIndex(prayerIndex));
}

const MethodChannel _silenceChannel = MethodChannel(
  'com.alheekmah.aqimApp/prayer_silence',
);

LocalPrayerSilenceScheduler _silenceScheduler() => LocalPrayerSilenceScheduler(
  iqamaTimeFor: _silenceIqamaTime,
  daysToSchedule: _daysToSchedule,
  isSupported: () => Platform.isAndroid,
  syncPeriods: (periods) =>
      _silenceChannel.invokeMethod('syncSilencePeriods', {'periods': periods}),
  endAndCancel: () => _silenceChannel.invokeMethod('endAndCancelSilence'),
);

/// أقصى مدى للإلغاء: الأفق قد يتقلص بعد جدولة أوسع سابقًا، فيُلغى دائمًا على
/// أقصى أفق ممكن لكل منصة (macOS: أقصى أفق موحّد).
int _maxDaysToCancel() => Platform.isAndroid
    ? AndroidSchedulePolicy.maxHorizonDays
    : Platform.isMacOS
    ? MacOSSchedulePolicy.maxHorizonDays
    : 10;

/// سلسلة تنفيذ متسلسلة لكل عمليات مزامنة إشعارات الصلوات: الاستدعاءات
/// المتوازية (فتح التطبيق، مهمة الخلفية، تغيير الإعدادات) تنتظر دورها
/// بدل أن يتقاطع إلغاءُ مسارٍ مع جدولة مسارٍ موازٍ — وهو ما كان يمسح
/// إشعاراتٍ جُدولت للتو دون تعويض.
Future<void> _notificationsSyncChain = Future<void>.value();

Future<void> _runNotificationsSync(Future<void> Function() action) {
  final run = _notificationsSyncChain.then((_) async {
    await _releaseAndroidAlarmSlots();
    await action();
  });
  // فشل خطوة لا يُجهض الخطوات اللاحقة في السلسلة.
  _notificationsSyncChain = run.then((_) {}, onError: (_) {});
  return run;
}

/// إتاحة دورة الأحداث بين عمليات الجدولة/الإلغاء المتتالية: يستعيد
/// الـ UI thread فرصته لخدمة الإطحات فلا تُقطّع السلاسلُ الطويلة الرسم.
Future<void> _yieldToUi() => Future<void>.delayed(Duration.zero);

/// علم GetStorage يوثق وجود إشعارات إقامة مجدولة فعليًا؛ يمنع الإلغاء
/// الدوري للميزة المعطلة دون جدولة سابقة (~50 إلغاءً عبثيًا كل تشغيل).
const String _kIqamaScheduledFlag = 'iqama_notifications_scheduled';

extension ScheduleDailyExtension on PrayersNotificationsCtrl {
  Future<void> scheduleDailyNotificationsForPrayer(
    int prayerIndex,
    String prayerName,
    String notificationType,
  ) async {
    final athanCtrl = AdhanController.instance;
    if ('nothing' == notificationType) {
      GetStorage('AdhanSounds').remove('scheduledAdhan_$prayerName');
      log('منبة صلاة $prayerName removed', name: 'ScheduleDailyExtension');
      return cancelPrayerNotificationsForAllDay(prayerIndex);
    }
    GetStorage(
      'AdhanSounds',
    ).write('scheduledAdhan_$prayerName', notificationType);

    if (athanCtrl.state.prayerTimes == null ||
        athanCtrl.state.sunnahTimes == null) {
      return;
    }

    // تغيير نوع صلاة واحدة من الواجهة لا يمرّ بسلسلة المزامنة.
    await _releaseAndroidAlarmSlots();

    final prayerKey = _prayerKeyFromIndex(prayerIndex);
    final daysToSchedule = _daysToSchedule();

    DateTime? lastPrayerTime;
    final now = DateTime.now();

    for (int day = 0; day < daysToSchedule; day++) {
      DateComponents dateComponents = DateComponents.from(
        AdhanWindowPolicy.addCalendarDays(now, day),
      );

      PrayerTimes prayerTimes = PrayerTimes(
        athanCtrl.state.coordinates,
        dateComponents,
        athanCtrl.state.params,
      );

      late final DateTime prayerTime;
      Prayer selectedPrayer;
      String selectedBody;

      switch (prayerIndex) {
        case 0:
          selectedPrayer = Prayer.fajr;
          prayerTime = prayerTimes.fajr;
          selectedBody = 'fajrBody';
          break;
        case 2:
          selectedPrayer = Prayer.dhuhr;
          prayerTime = prayerTimes.dhuhr;
          selectedBody = 'dhuhrBody';
          break;
        case 3:
          selectedPrayer = Prayer.asr;
          prayerTime = prayerTimes.asr;
          selectedBody = 'asrBody';
          break;
        case 4:
          selectedPrayer = Prayer.maghrib;
          prayerTime = prayerTimes.maghrib;
          selectedBody = 'maghribBody';
          break;
        case 5:
          selectedPrayer = Prayer.isha;
          prayerTime = prayerTimes.isha;
          selectedBody = 'ishaBody';
          break;
        default:
          return;
      }

      // لا تُجدول إشعارًا بوقتٍ ماضٍ. إذا كانت صلاة اليوم قد فاتت، انتقل لليوم التالي.
      if (prayerTime.isBefore(now)) {
        log(
          'Skip past prayer time for ${athanCtrl.prayerNameFromEnum(selectedPrayer).tr}: $prayerTime',
          name: 'ScheduleDailyExtension',
        );
        continue;
      }

      final notificationId = _scheduledPrayerNotificationId(
        prayerKey: prayerKey,
        day: day,
      );

      /// this code is for full athan on ios
      // if (Platform.isIOS) {
      //   for (int i = 1; i <= 6; i++) {
      //     DateTime nextNotificationTime =
      //         prayerTime.add(Duration(seconds: 30 * i));
      //     await NotifyHelper().scheduledNotification(
      //       notificationId + i,
      //       athanCtrl.prayerNameFromEnum(selectedPrayer).tr,
      //       'وقت صلاة ${athanCtrl.prayerNameFromEnum(selectedPrayer).tr}',
      //       'حان الآن موعد صلاة ${athanCtrl.prayerNameFromEnum(selectedPrayer).tr}',
      //       false,
      //       time: nextNotificationTime,
      //       payload: {'sound_type': notificationType},
      //       soundIndex: i + 1,
      //     );
      //   }
      // } else {
      await NotifyHelper().scheduledNotification(
        reminderId: notificationId,
        title: athanCtrl.prayerNameFromEnum(selectedPrayer).tr,
        summary:
            '${'timeForPrayer'.tr} ${athanCtrl.prayerNameFromEnum(selectedPrayer).tr}',
        body: selectedBody.tr,
        isRepeats: false,
        time: prayerTime,
        payload: {'sound_type': notificationType},
        soundIndex: 1,
      );
      // }

      log(
        'تم جدولة صلاة ${athanCtrl.prayerNameFromEnum(selectedPrayer).tr}',
        name: 'ScheduleDailyExtension',
      );
      log('notificationId: $notificationId', name: 'ScheduleDailyExtension');
      // log('موعد صلاة ${DateFormatter.formatPrayerTime(prayerTime).tr}');

      lastPrayerTime = prayerTime;
      await _yieldToUi();
    }

    if (lastPrayerTime != null) {
      DateTime reminderTime = lastPrayerTime.add(const Duration(minutes: 5));
      await NotifyHelper().scheduledNotification(
        reminderId: _openAppReminderIdForPrayer(prayerKey),
        title: 'reminder'.tr,
        summary: 'openAppReminderTitle'.tr,
        body: 'openAppReminderBody'.tr,
        isRepeats: false,
        time: reminderTime,
        payload: {'sound_type': 'bell'},
      );

      log('تم جدولة تذكير بعد آخر صلاة بـ ٥ دقائق');
      // log('موعد التذكير ${DateFormatter.formatPrayerTime(reminderTime)}');
    }

    // تقليم ما خرج عن الأفق الحالي (قد يتقلص على iOS بعد توسيع سابق) —
    // بعد البناء لا قبله كي لا يبقى فراغ إن قُطعت العملية في المنتصف.
    final maxDays = _maxDaysToCancel();
    for (int day = daysToSchedule; day < maxDays; day++) {
      await NotifyHelper().cancelNotification(
        _scheduledPrayerNotificationId(prayerKey: prayerKey, day: day),
      );
      await _yieldToUi();
    }
  }

  // Future<void> fullAthanForIos(
  //     LocalReceivedNotification receivedNotification) async {
  //   if (Platform.isIOS) {
  //     for (int i = 1; i <= 6; i++) {
  //       DateTime nextNotificationTime =
  //           DateTime.now().add(Duration(seconds: 30 * i));
  //       await NotifyHelper().scheduledNotification(
  //           reminderId: receivedNotification.id + i + 1,
  //           title: receivedNotification.title,
  //           summary: receivedNotification.summary,
  //           body: receivedNotification.body,
  //           isRepeats: false,
  //           time: nextNotificationTime,
  //           payload: receivedNotification.payload,
  //           soundIndex: i + 1);
  //     }
  //   }
  // }

  /// جدولة إشعارات الإقامة عند وقت الإقامة تمامًا لكل صلاة.
  /// iOS: نافذة اليوم+الغد فقط ضمن ميزانية الـ 64 (تتجدد مع كل تشغيل)؛
  /// أندرويد/macOS: كامل الأفق.
  Future<void> scheduleIqamaNotifications() async {
    final athanCtrl = AdhanController.instance;
    if (!athanCtrl.state.iqamaNotificationsEnabled.value) return;
    if (athanCtrl.state.prayerTimes == null ||
        athanCtrl.state.sunnahTimes == null) {
      return;
    }

    await _runNotificationsSync(_scheduleIqamaNotificationsNow);
  }

  Future<void> _scheduleIqamaNotificationsNow() async {
    final athanCtrl = AdhanController.instance;
    final days = IqamaSchedulePolicy.iqamaDaysToSchedule();
    final now = DateTime.now();
    final iqamaOffsets = athanCtrl.state.iqamaOffsets;

    for (int day = 0; day < days; day++) {
      final dateComponents = DateComponents.from(
        AdhanWindowPolicy.addCalendarDays(now, day),
      );

      final prayerTimes = PrayerTimes(
        athanCtrl.state.coordinates,
        dateComponents,
        athanCtrl.state.params,
      );

      const prayerEntries = <({int prayerIndex, Prayer prayer})>[
        (prayerIndex: 0, prayer: Prayer.fajr),
        (prayerIndex: 2, prayer: Prayer.dhuhr),
        (prayerIndex: 3, prayer: Prayer.asr),
        (prayerIndex: 4, prayer: Prayer.maghrib),
        (prayerIndex: 5, prayer: Prayer.isha),
      ];

      for (final entry in prayerEntries) {
        final adhanTime = prayerTimes.timeForPrayer(entry.prayer);
        if (adhanTime == null) continue;
        final iqamaTime = adhanTime.add(
          iqamaOffsets.durationByIndex(entry.prayerIndex),
        );

        // لا تُجدول إقامة بوقتٍ ماضٍ.
        if (iqamaTime.isBefore(now)) continue;

        final prayerKey = _prayerKeyFromIndex(entry.prayerIndex);
        final notificationId = _scheduledIqamaNotificationId(
          prayerKey: prayerKey,
          day: day,
        );
        final prayerName = athanCtrl.prayerNameFromEnum(entry.prayer).tr;

        await NotifyHelper().scheduledNotification(
          reminderId: notificationId,
          title: 'iqama'.tr,
          summary: '${'timeForIqama'.tr} $prayerName',
          body: '',
          isRepeats: false,
          time: iqamaTime,
          payload: {'sound_type': 'bell'},
        );

        await _yieldToUi();

        log(
          'تم جدولة إقامة $prayerName ($day): $iqamaTime',
          name: 'ScheduleDailyExtension',
        );
      }
    }

    // تقليم ما خرج عن النافذة الحالية (قد تتقلص على iOS) — بعد البناء
    // لا قبله كي لا يبقى فراغ إن قُطعت العملية.
    final maxDays = _maxDaysToCancel();
    for (int day = days; day < maxDays; day++) {
      for (int prayerKey = 0; prayerKey < 5; prayerKey++) {
        await NotifyHelper().cancelNotification(
          _scheduledIqamaNotificationId(prayerKey: prayerKey, day: day),
        );
        await _yieldToUi();
      }
    }

    await GetStorage().write(_kIqamaScheduledFlag, true);
  }

  /// إلغاء جميع إشعارات الإقامة (خانات 5-9 في كل كتلة يوم).
  Future<void> cancelAllIqamaNotifications() async {
    final daysToCancel = _maxDaysToCancel();
    for (int day = 0; day < daysToCancel; day++) {
      for (int prayerKey = 0; prayerKey < 5; prayerKey++) {
        await NotifyHelper().cancelNotification(
          _scheduledIqamaNotificationId(prayerKey: prayerKey, day: day),
        );
        await _yieldToUi();
      }
    }
    log('تم إلغاء جميع إشعارات الإقامة.', name: 'ScheduleDailyExtension');
  }

  Future<void> reschedulePrayers() async {
    // شرط مسبق قبل أي عمل: بلا مواقيت جاهزة كان الإلغاء الشامل السابق
    // يمسح كل الإشعارات ثم تتخطى الجدولة بصمت — فلا تبقى إشعارات أصلًا.
    final athanCtrl = AdhanController.instance;
    if (athanCtrl.state.prayerTimes == null ||
        athanCtrl.state.sunnahTimes == null) {
      log(
        'reschedulePrayers skipped: prayer data not ready yet',
        name: 'ScheduleDailyExtension',
      );
      return;
    }

    try {
      await _runNotificationsSync(() => _reschedulePrayersNow());
    } catch (e, stackTrace) {
      log(
        'reschedulePrayers failed: $e',
        error: e,
        stackTrace: stackTrace,
        name: 'ScheduleDailyExtension',
      );
    }
  }

  /// يملأ نافذة إشعارات الأذان إن قصر المتبقي منها على نصف الأفق. آمن للاستدعاء
  /// المتكرر: يقرأ سجل الأفق من التخزين ولا يعمل شيئًا ما دامت النافذة كافية.
  /// iOS وmacOS؛ يعتمد المخزَّن (الموقع والإعدادات والكاش الشهري) لا الموقع الحي.
  ///
  /// يعيد true إن أُعيد الملء فعلًا — وقد جدول حينها الأذان والإقامة والتذكير
  /// والتصميت والصيام معًا، فلا حاجة لتجديدها بعده.
  Future<bool> refillAdhanWindowIfNeeded({DateTime? now}) async {
    if (!Platform.isIOS && !Platform.isMacOS) return false;
    // القرار والتنفيذ داخل سلسلة التسلسل معًا: محفّزان متزامنان (استيقاظ خلفي
    // وعودة للتطبيق مثلًا) لا يقرآن سجلًا قديمًا فيعيدان الملء مرتين.
    var refilled = false;
    await _runNotificationsSync(() async {
      // بلا إشعار قابل للملء لا نافذة تُملأ. سجلها محذوف فيُقرأ «يحتاج ملء»
      // دائمًا، فبدون هذا الحارس تُعاد الجدولة الكاملة عند كل استيقاظ وعودة؛
      // ونافذتا الإقامة والتذكير (اليوم+الغد) تتجددهان المسارات الدورية القائمة.
      if (!_hasRefillableNotifications()) return;
      final needsRefill = AdhanWindowPolicy.needsRefill(
        now: now ?? DateTime.now(),
        horizonDays: _daysToSchedule(),
        scheduledUntil: AdhanWindowPolicy.parseScheduledUntil(
          GetStorage().read<String?>(ADHAN_WINDOW_SCHEDULED_UNTIL),
        ),
      );
      if (!needsRefill) return;

      // من أطفأ تحديد الموقع: حالته فارغة في عملية جديدة، فتُملأ من المخزَّن
      // أولًا؛ بلا موقع مخزَّن لا شيء يُملأ.
      if (AdhanWindowPolicy.shouldHydrateFromStorage(
            supported: Platform.isIOS || Platform.isMacOS,
            locationActive: GetStorage().read<bool>(ACTIVE_LOCATION) ?? false,
            stateReady: AdhanController.instance.isPrayerStateReadyForToday,
          ) &&
          !await AdhanController.instance.hydratePrayerStateFromStorage()) {
        return;
      }
      final athanCtrl = AdhanController.instance;
      if (athanCtrl.state.prayerTimes == null ||
          athanCtrl.state.sunnahTimes == null) {
        log(
          'Adhan window refill skipped: prayer data not ready yet',
          name: 'ScheduleDailyExtension',
        );
        return;
      }
      log('Adhan window is short — refilling', name: 'ScheduleDailyExtension');
      try {
        await _reschedulePrayersNow();
        refilled = true;
      } catch (e, stackTrace) {
        // يُبتلع هنا: مستدعيا فتح الإشعار والعودة لا ينتظران النتيجة. الملء لم
        // يتم، فالمهمة الدورية تكمل تجديد الإقامة والتذكير كلٌّ على حدة.
        log(
          'reschedulePrayers failed: $e',
          error: e,
          stackTrace: stackTrace,
          name: 'ScheduleDailyExtension',
        );
      }
    });
    return refilled;
  }

  /// ابنِ ثم قلّم: إعادة جدولة نفس المعرف تستبدله، فلا مسح شامل يسبق
  /// البناء — إن قُطعت العملية في أي لحظة تبقى الإشعارات السابقة صالحة.
  Future<void> _reschedulePrayersNow({bool allowHealthRetry = true}) async {
    log(
      'إعادة جدولة إشعارات الصلوات اليومية...',
      name: 'ScheduleDailyExtension',
    );

    final adhanStorage = GetStorage('AdhanSounds');
    const prayers = <({int index, String name})>[
      (index: 0, name: 'Fajr'),
      (index: 2, name: 'Dhuhr'),
      (index: 3, name: 'Asr'),
      (index: 4, name: 'Maghrib'),
      (index: 5, name: 'Isha'),
    ];

    var anyAdhanEnabled = false;
    for (final prayer in prayers) {
      final prayerName = prayer.name;
      final String? notificationType = adhanStorage.read(
        'scheduledAdhan_$prayerName',
      );
      log('notification: $notificationType', name: 'ScheduleDailyExtension');

      if (notificationType != null && notificationType != 'nothing') {
        anyAdhanEnabled = true;
        await PrayersNotificationsCtrl.instance
            .scheduleDailyNotificationsForPrayer(
              prayer.index,
              prayerName,
              notificationType,
            );
      } else {
        // معطلة الآن → قلّم جدولها القديم وحده.
        await cancelPrayerNotificationsForAllDay(prayer.index);
      }
    }

    // توثيق آخر يوم تغطيه النافذة؛ يقرؤه refillAdhanWindowIfNeeded ليعرف متى
    // يقصر المتبقي. يُكتب بعد اكتمال الحلقة لا أثناءها. macOS: الأفق موحّد
    // فتُوثَّق النافذة ما دام أي إشعار قابلًا للملء.
    final windowTracked = Platform.isMacOS
        ? _hasRefillableNotifications()
        : anyAdhanEnabled;
    final storage = GetStorage();
    if (windowTracked) {
      final iso = AdhanWindowPolicy.lastCoveredDay(
        now: DateTime.now(),
        horizonDays: _daysToSchedule(),
      ).toIso8601String();
      await storage.write(ADHAN_WINDOW_SCHEDULED_UNTIL, iso);
      state.scheduledUntilIso.value = iso;
    } else {
      await storage.remove(ADHAN_WINDOW_SCHEDULED_UNTIL);
      state.scheduledUntilIso.value = '';
    }

    // إشعارات الإقامة: تُجدول إن كانت مفعلة (وتُلغى إن كانت معطلة).
    if (AdhanController.instance.state.iqamaNotificationsEnabled.value) {
      await _scheduleIqamaNotificationsNow();
    } else {
      // معطلة: إلغاء فقط إن سبقت جدولتها (يمنع إلغاءات عبثية كل تشغيل).
      // null تُعامل كمجدولة سابقًا — إلغاء أمان مرة واحدة بعد التحديث.
      if (GetStorage().read<bool>(_kIqamaScheduledFlag) ?? true) {
        await cancelAllIqamaNotifications();
        await GetStorage().write(_kIqamaScheduledFlag, false);
      }
    }

    // تذكيرات ما قبل الصلاة (المرحلة الثانية): مزامنة مع الإعدادات الحالية.
    await _synchronizePrayerRemindersNow();

    // فترات التصميت (المرحلة الثالثة): مزامنة مع الإعدادات والإقامات.
    await _synchronizePrayerSilenceNow();

    // إعادة جدولة إشعارات الصيام (السحور/الإفطار/العشر الأواخر)
    await RamadanController.instance.rescheduleFastingNotifications();

    // شفاء ذاتي: صلاة مفعلة بلا أي إشعار مؤجل بعد الجدولة → محاولة أخيرة.
    if (allowHealthRetry && !await _prayerNotificationsHealthy()) {
      log(
        'Prayer notifications missing after reschedule — retrying once',
        name: 'ScheduleDailyExtension',
      );
      await _reschedulePrayersNow(allowHealthRetry: false);
    }
  }

  /// تحقق ما بعد الجدولة: كل صلاة مفعلة يجب أن تملك إشعارًا مؤجلًا واحدًا
  /// على الأقل. فشل قراءة المؤجلات (null) لا يُعد خللًا مؤكدًا.
  Future<bool> _prayerNotificationsHealthy() async {
    final pendingIds = await NotifyHelper().pendingNotificationIds();
    if (pendingIds == null) return true;

    final adhanStorage = GetStorage('AdhanSounds');
    const enabledPrayers = <({int key, String name})>[
      (key: 0, name: 'Fajr'),
      (key: 1, name: 'Dhuhr'),
      (key: 2, name: 'Asr'),
      (key: 3, name: 'Maghrib'),
      (key: 4, name: 'Isha'),
    ];

    var healthy = true;
    for (final prayer in enabledPrayers) {
      final type = adhanStorage.read<String?>('scheduledAdhan_${prayer.name}');
      if (type == null || type == 'nothing') continue;

      var hasPending = false;
      for (var day = 0; day < _maxDaysToCancel(); day++) {
        if (pendingIds.contains(
          _scheduledPrayerNotificationId(prayerKey: prayer.key, day: day),
        )) {
          hasPending = true;
          break;
        }
      }
      if (!hasPending) {
        healthy = false;
        log(
          'No pending notification for ${prayer.name} after reschedule',
          name: 'ScheduleDailyExtension',
        );
      }
    }
    return healthy;
  }

  /// مزامنة تذكيرات ما قبل الصلاة مع إعدادات المميزات الحالية:
  /// جدولة الخطة النشطة ثم تقليم ما خرج عنها؛ لا تفعل شيئًا متى كانت
  /// الميزة معطلة دون تذكيرات سابقة (يمنع الإلغاء الدوري عبثًا).
  Future<void> synchronizePrayerReminders() async {
    await _runNotificationsSync(_synchronizePrayerRemindersNow);
  }

  Future<void> _synchronizePrayerRemindersNow() async {
    try {
      final preferences = StoredPrayerFeatureSettings(
        GetStorage(),
      ).read()[PrayerFeature.reminder];
      final storage = GetStorage();
      final previouslyScheduled =
          storage.read<bool>(_kPrayerRemindersScheduledFlag) ?? false;
      if (!preferences.enabled && !previouslyScheduled) return;

      await _reminderScheduler().synchronize(preferences);
      await storage.write(_kPrayerRemindersScheduledFlag, preferences.enabled);
    } catch (e) {
      log('Prayer reminders sync failed: $e', name: 'ScheduleDailyExtension');
    }
  }

  /// إلغاء جميع تذكيرات ما قبل الصلاة (معرفات الميزة وحدها).
  Future<void> cancelAllPrayerReminders() async {
    await _reminderScheduler().cancelReminders();
    await GetStorage().write(_kPrayerRemindersScheduledFlag, false);
    log('تم إلغاء جميع تذكيرات ما قبل الصلاة.', name: 'ScheduleDailyExtension');
  }

  /// مزامنة فترات التصميت مع إعدادات المميزات الحالية؛ لا تنفذ شيئًا
  /// على غير أندرويد، ولا تكرر الإلغاء متى كانت الميزة معطلة بلا جدولة.
  Future<void> synchronizePrayerSilence() async {
    await _runNotificationsSync(_synchronizePrayerSilenceNow);
  }

  Future<void> _synchronizePrayerSilenceNow() async {
    try {
      final preferences = StoredPrayerFeatureSettings(
        GetStorage(),
      ).read()[PrayerFeature.silence];
      final storage = GetStorage();
      final previouslyScheduled =
          storage.read<bool>(_kPrayerSilenceScheduledFlag) ?? false;
      if (!preferences.enabled && !previouslyScheduled) return;

      await _silenceScheduler().synchronize(preferences);
      await storage.write(_kPrayerSilenceScheduledFlag, preferences.enabled);
    } catch (e) {
      log('Prayer silence sync failed: $e', name: 'ScheduleDailyExtension');
    }
  }

  /// إنهاء فترة التصميت النشطة وإلغاء جدولتها (تعطيل الميزة مثلًا).
  Future<void> endAndCancelPrayerSilence() async {
    try {
      await _silenceScheduler().endAndCancelSilence();
      await GetStorage().write(_kPrayerSilenceScheduledFlag, false);
    } catch (e) {
      log('Prayer silence cancel failed: $e', name: 'ScheduleDailyExtension');
    }
  }

  Future<void> cancelPrayerNotificationsForAllDay(
    int prayerNotificationId,
  ) async {
    final originalPrayerIndex = prayerNotificationId;

    final prayerKey = _prayerKeyFromIndex(originalPrayerIndex);
    final daysToCancel = _maxDaysToCancel();
    for (int day = 0; day < daysToCancel; day++) {
      final id = _scheduledPrayerNotificationId(prayerKey: prayerKey, day: day);
      await NotifyHelper().cancelNotification(id);
      await _yieldToUi();
    }
    await NotifyHelper().cancelNotification(
      _openAppReminderIdForPrayer(prayerKey),
    );

    log(
      'تم إلغاء جميع إشعارات صلاة $originalPrayerIndex.',
      name: 'ScheduleDailyExtension',
    );
  }
}
