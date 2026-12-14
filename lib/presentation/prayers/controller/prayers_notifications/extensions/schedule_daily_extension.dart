part of '../../../prayers.dart';

/// علم GetStorage يوثق وجود فترات تصميت مجدولة فعليًا.
const String _kPrayerSilenceScheduledFlag = 'prayer_silence_scheduled';

/// مفاتيح ما طُبّق آخر مرة من خطة الإشعارات.
const String _kPlanSignatureKey = 'notification_plan.signature';
const String _kPlanBuiltAtKey = 'notification_plan.builtAt';

/// توقيع الخطة الفارغة حين لا يُفعَّل أي إشعار.
const String _kEmptyPlanSignature = 'empty';

/// أفق فترات التصميت (أندرويد وحده)؛ منبّهاتها الأصلية اثنان أيًّا كان الأفق.
const int _kSilenceHorizonDays = 30;

/// مهلة تجميع النقرات المتتالية على الإعدادات في مزامنة واحدة.
const Duration _kSettingsSyncDebounce = Duration(milliseconds: 400);

/// مفتاح نوع إشعار الصلاة في حاوية AdhanSounds.
String _adhanStorageKey(PrayerId prayer) => switch (prayer) {
  PrayerId.fajr => 'scheduledAdhan_Fajr',
  PrayerId.dhuhr => 'scheduledAdhan_Dhuhr',
  PrayerId.asr => 'scheduledAdhan_Asr',
  PrayerId.maghrib => 'scheduledAdhan_Maghrib',
  PrayerId.isha => 'scheduledAdhan_Isha',
};

/// عدد الأذان المفعلة حاليًا (نوع إشعار غير nothing للصلوات الخمس).
int _enabledAdhanNotificationCount() {
  final adhanStorage = GetStorage('AdhanSounds');
  var count = 0;
  for (final prayer in PrayerId.values) {
    final type = adhanStorage.read<String?>(_adhanStorageKey(prayer));
    if (type != null && type != NotificationPlanInputs.noNotification) {
      count++;
    }
  }
  return count;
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

NotificationPlatform? _currentNotificationPlatform() {
  if (Platform.isIOS) return NotificationPlatform.ios;
  if (Platform.isAndroid) return NotificationPlatform.android;
  if (Platform.isMacOS) return NotificationPlatform.macos;
  return null;
}

/// هل في الإعدادات المخزنة إشعار واحد مفعّل على الأقل؟ صيام خارج رمضان يُحسب
/// مفعّلًا، والخطة نفسها تقرر أيامه.
bool _anyPlanNotificationEnabled() {
  if (enabledPrayerNotificationCount() > 0) return true;
  return readStoredFastingNotificationSettings(GetStorage()).enabledTypes > 0;
}

/// لقطة من كل ما يحدد الخطة، من التخزين مباشرة. [coordinates] و[params] من
/// حالة المواقيت؛ وقيم صورية حين لا تلزم (الخطة الفارغة).
NotificationPlanInputs _currentPlanInputs({
  required NotificationPlatform platform,
  required Coordinates coordinates,
  required CalculationParameters params,
}) {
  final storage = GetStorage();
  final adhanStorage = GetStorage('AdhanSounds');
  final offsets = IqamaOffsets.fromGetStorage();
  return NotificationPlanInputs(
    platform: platform,
    coordinates: coordinates,
    params: params,
    iqamaOffsetMinutes: {
      PrayerId.fajr: offsets.fajr,
      PrayerId.dhuhr: offsets.dhuhr,
      PrayerId.asr: offsets.asr,
      PrayerId.maghrib: offsets.maghrib,
      PrayerId.isha: offsets.isha,
    },
    adhanTypes: {
      for (final prayer in PrayerId.values)
        if (adhanStorage.read<String?>(_adhanStorageKey(prayer))
            case final String type)
          prayer: type,
    },
    iqamaEnabled: storage.read<bool>(IQAMA_NOTIFICATIONS_ENABLED) ?? false,
    reminders: StoredPrayerFeatureSettings(
      storage,
    ).read()[PrayerFeature.reminder],
    fasting: readStoredFastingNotificationSettings(storage),
    hijriAdjustDays:
        storage.read<int>(FastingNotificationStorageKeys.hijriAdjustDays) ?? 0,
    locale: Get.locale?.toLanguageTag() ?? '',
    sound: StoredSelectedAdhanSound.read(),
  );
}

const NotificationPlanBuilder _planBuilder = NotificationPlanBuilder(
  translate: getxNotificationTranslate,
);

NotificationPlanApplier _planApplier(
  NotificationPlatform platform,
  NotificationPlanInputs inputs,
) {
  if (platform == NotificationPlatform.ios) {
    return NativeWindowApplier(
      openAppFallback: () => _planBuilder.openAppReminder(inputs),
    );
  }
  final notify = NotifyHelper();
  final android = platform == NotificationPlatform.android;
  return DiffApplier(
    store: GetStorageSyncStore(),
    schedule: notify.schedulePlanned,
    cancel: notify.cancelScheduled,
    pendingIds: notify.pendingNotificationIds,
    scheduleAlarms: android
        ? (alarms) => AdhanAlarmsScheduler.schedule([
            for (final planned in alarms)
              AdhanAlarm(
                id: planned.id,
                time: planned.time.toLocal(),
                filePath: planned.alarm.filePath,
                notifId: planned.id,
                notifTitle: planned.alarm.title,
                notifText: planned.alarm.text,
                stopActionLabel: planned.alarm.stopActionLabel,
              ),
          ])
        : null,
    cancelAlarms: android ? AdhanAlarmsScheduler.cancel : null,
    yieldBetweenOps: _yieldToUi,
  );
}

/// موعد أذان الصلاة بعد dayOffset أيام من اليوم؛ null إن لم تجهز المواقيت.
DateTime? _prayerTimeAfterDays(PrayerId prayer, int dayOffset) {
  final athanCtrl = AdhanController.instance;
  if (athanCtrl.state.prayerTimes == null) return null;
  final prayerTimes = PrayerTimes(
    athanCtrl.state.coordinates,
    DateComponents.from(
      AdhanWindowPolicy.addCalendarDays(DateTime.now(), dayOffset),
    ),
    athanCtrl.state.params,
  );
  return switch (prayer) {
    PrayerId.fajr => prayerTimes.fajr,
    PrayerId.dhuhr => prayerTimes.dhuhr,
    PrayerId.asr => prayerTimes.asr,
    PrayerId.maghrib => prayerTimes.maghrib,
    PrayerId.isha => prayerTimes.isha,
  };
}

/// موعد إقامة الصلاة (أذان + إزاحة) بعد dayOffset أيام؛ مستقل عن تفعيل
/// إشعارات الإقامة، وnull إن لم تجهز المواقيت.
DateTime? _silenceIqamaTime(PrayerId prayer, int dayOffset) {
  final adhan = _prayerTimeAfterDays(prayer, dayOffset);
  if (adhan == null) return null;
  final offsets = AdhanController.instance.state.iqamaOffsets;
  return adhan.add(
    offsets.durationByIndex(IqamaOffsets.prayerIndexes[prayer.index]),
  );
}

const MethodChannel _silenceChannel = MethodChannel(
  'com.alheekmah.aqimApp/prayer_silence',
);

LocalPrayerSilenceScheduler _silenceScheduler() => LocalPrayerSilenceScheduler(
  iqamaTimeFor: _silenceIqamaTime,
  daysToSchedule: () => _kSilenceHorizonDays,
  isSupported: () => Platform.isAndroid,
  syncPeriods: (periods) =>
      _silenceChannel.invokeMethod('syncSilencePeriods', {'periods': periods}),
  endAndCancel: () => _silenceChannel.invokeMethod('endAndCancelSilence'),
);

/// سلسلة تنفيذ متسلسلة لكل عمليات مزامنة إشعارات الصلوات: الاستدعاءات
/// المتوازية (فتح التطبيق، مهمة الخلفية، تغيير الإعدادات) تنتظر دورها
/// بدل أن يتقاطع إلغاءُ مسارٍ مع جدولة مسارٍ موازٍ.
Future<void> _notificationsSyncChain = Future<void>.value();

Future<T> _runNotificationsSync<T>(Future<T> Function() action) {
  final run = _notificationsSyncChain.then((_) => action());
  // فشل خطوة لا يُجهض الخطوات اللاحقة في السلسلة.
  _notificationsSyncChain = run.then((_) {}, onError: (_) {});
  return run;
}

/// مزامنة تنتظر دورها ولم تبدأ بعد: الطلبات الجديدة تنضم إليها بدل أن تضيف
/// مزامنة أخرى، فعشر نقرات متتالية = مزامنة واحدة.
Future<bool>? _queuedPlanSync;
bool _queuedPlanSyncForce = false;

/// إتاحة دورة الأحداث بين عمليات الجدولة/الإلغاء المتتالية: يستعيد
/// الـ UI thread فرصته لخدمة الإطارات فلا تُقطّع السلاسلُ الطويلة الرسم.
Future<void> _yieldToUi() => Future<void>.delayed(Duration.zero);

DateTime? _storedPlanDate(GetStorage storage, String key) {
  final value = storage.read<int?>(key);
  return value == null ? null : DateTime.fromMillisecondsSinceEpoch(value);
}

extension ScheduleDailyExtension on PrayersNotificationsCtrl {
  /// نقطة الدخول الوحيدة لجدولة إشعارات الأذان والإقامة والتذكير والصيام:
  /// تبني الخطة من الإعدادات المخزنة وتطبّقها بالفروق، ثم تزامن التصميت.
  ///
  /// تُبنى الخطة فقط حين يلزم ([NotificationSyncPolicy])، إلا مع [force].
  /// يعيد true إن طُبّقت خطة فيها إشعارات.
  Future<bool> syncNotifications({
    required String reason,
    bool force = false,
    Duration debounce = Duration.zero,
  }) {
    _queuedPlanSyncForce |= force;
    final queued = _queuedPlanSync;
    if (queued != null) return queued;

    final run = Future<void>.delayed(debounce).then(
      (_) => _runNotificationsSync(() {
        final forced = _queuedPlanSyncForce;
        _queuedPlanSync = null;
        _queuedPlanSyncForce = false;
        return _syncNotificationsNow(reason: reason, force: forced);
      }),
    );
    _queuedPlanSync = run;
    return run;
  }

  /// إعادة الجدولة بعد تغيير في الإعدادات أو الموقع: تُجمَّع النقرات
  /// المتتالية، ويُطبَّق كل الفرق.
  Future<void> reschedulePrayers() async {
    await syncNotifications(
      reason: 'settings',
      force: true,
      debounce: _kSettingsSyncDebounce,
    );
  }

  /// فرصة للتجديد عند الإقلاع والعودة والخلفية وفتح الإشعار: لا تعمل إلا إن
  /// تغيّرت الإعدادات أو قصرت الخطة أو بدأ يوم جديد. آمنة للاستدعاء المتكرر.
  Future<bool> refillAdhanWindowIfNeeded() =>
      syncNotifications(reason: 'refill');

  Future<bool> _syncNotificationsNow({
    required String reason,
    required bool force,
  }) async {
    final platform = _currentNotificationPlatform();
    if (platform == null) return false;
    final storage = GetStorage();
    final stopwatch = Stopwatch()..start();

    try {
      if (!_anyPlanNotificationEnabled()) {
        return await _applyEmptyPlan(platform, storage);
      }

      // بلا لغة محمّلة (عملية خلفية لم تُهيأ) تخرج النصوص مفاتيحَ خامًا.
      if (Get.locale == null) {
        log(
          'Notification sync ($reason) skipped: no locale loaded',
          name: 'NotificationSync',
        );
        return false;
      }

      if (!await _ensurePrayerStateReady()) {
        log(
          'Notification sync ($reason) skipped: prayer data not ready yet',
          name: 'NotificationSync',
        );
        return false;
      }

      final athanCtrl = AdhanController.instance;
      final inputs = _currentPlanInputs(
        platform: platform,
        coordinates: athanCtrl.state.coordinates,
        params: athanCtrl.state.params,
      );
      final signature = NotificationPlanBuilder.planSignature(inputs);
      final now = DateTime.now();
      final applier = _planApplier(platform, inputs);

      if (!NotificationSyncPolicy.needsRebuild(
        platform: platform,
        signature: signature,
        now: now,
        force: force,
        storedSignature: storage.read<String?>(_kPlanSignatureKey),
        planUntil: _storedPlanDate(storage, DiffApplier.planUntilKey),
        builtAt: _storedPlanDate(storage, _kPlanBuiltAtKey),
      )) {
        await _publishCoverage(await applier.status(), storage);
        return false;
      }

      final plan = _planBuilder.buildPlan(
        inputs,
        now: now,
        days: NotificationPlanHorizon.daysFor(inputs, now: now),
      );
      final result = await applier.apply(plan);
      await storage.write(_kPlanSignatureKey, signature);
      await storage.write(_kPlanBuiltAtKey, now.millisecondsSinceEpoch);
      await storage.write(
        DiffApplier.planUntilKey,
        plan.planUntil.millisecondsSinceEpoch,
      );
      await _publishCoverage(result.status, storage);
      await _synchronizePrayerSilenceNow();

      log(
        'Notification sync ($reason): ${plan.notifications.length} planned '
        'until ${plan.planUntil}, removed ${result.removed}, '
        'added ${result.added} in ${stopwatch.elapsedMilliseconds} ms',
        name: 'NotificationSync',
      );
      return plan.notifications.isNotEmpty;
    } catch (e, stackTrace) {
      // لا يُحفظ التوقيع، فتعيد المحاولة أول مزامنة تالية.
      log(
        'Notification sync ($reason) failed: $e',
        error: e,
        stackTrace: stackTrace,
        name: 'NotificationSync',
      );
      return false;
    }
  }

  /// لا إشعار مفعّل: تُطبَّق خطة فارغة مرة واحدة فتُزال البقايا، ولا يلمس
  /// ما بعدها المنصة. لا تحتاج المواقيت.
  Future<bool> _applyEmptyPlan(
    NotificationPlatform platform,
    GetStorage storage,
  ) async {
    final stored = storage.read<String?>(_kPlanSignatureKey);
    if (stored == _kEmptyPlanSignature) return false;
    if (stored != null) {
      final inputs = _currentPlanInputs(
        platform: platform,
        coordinates: Coordinates(0, 0),
        params: CalculationMethod.other.getParameters(),
      );
      final result = await _planApplier(platform, inputs).apply(
        NotificationPlan(
          signature: _kEmptyPlanSignature,
          planUntil: DateTime.now(),
          notifications: const [],
        ),
      );
      log(
        'Notification sync: nothing enabled, removed ${result.removed}',
        name: 'NotificationSync',
      );
    }
    await storage.write(_kPlanSignatureKey, _kEmptyPlanSignature);
    await storage.remove(DiffApplier.planUntilKey);
    await _publishCoverage(const NotificationWindowStatus(), storage);
    await _synchronizePrayerSilenceNow();
    return false;
  }

  /// من أطفأ تحديد الموقع: حالته فارغة في عملية جديدة (الخلفية مثلًا)، فتُملأ
  /// من المخزَّن أولًا؛ بلا موقع مخزَّن لا شيء يُبنى.
  Future<bool> _ensurePrayerStateReady() async {
    final athanCtrl = AdhanController.instance;
    if (AdhanWindowPolicy.shouldHydrateFromStorage(
      supported: true,
      locationActive: GetStorage().read<bool>(ACTIVE_LOCATION) ?? false,
      stateReady: athanCtrl.isPrayerStateReadyForToday,
    )) {
      try {
        if (!await athanCtrl.hydratePrayerStateFromStorage()) return false;
      } catch (e) {
        log('Filling prayer state failed: $e', name: 'NotificationSync');
        return false;
      }
    }
    return athanCtrl.state.prayerTimes != null &&
        athanCtrl.state.sunnahTimes != null;
  }

  /// آخر يوم مجدول فعلًا: تقرؤه لوحة الصلاة وشريط القوائم.
  Future<void> _publishCoverage(
    NotificationWindowStatus status,
    GetStorage storage,
  ) async {
    final until = status.scheduledUntil?.toLocal();
    if (until == null) {
      await storage.remove(ADHAN_WINDOW_SCHEDULED_UNTIL);
      state.scheduledUntilIso.value = '';
      return;
    }
    final iso = DateTime(until.year, until.month, until.day).toIso8601String();
    await storage.write(ADHAN_WINDOW_SCHEDULED_UNTIL, iso);
    state.scheduledUntilIso.value = iso;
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
      log('Prayer silence sync failed: $e', name: 'NotificationSync');
    }
  }

  /// إنهاء فترة التصميت النشطة وإلغاء جدولتها (تعطيل الميزة مثلًا).
  Future<void> endAndCancelPrayerSilence() async {
    try {
      await _silenceScheduler().endAndCancelSilence();
      await GetStorage().write(_kPrayerSilenceScheduledFlag, false);
    } catch (e) {
      log('Prayer silence cancel failed: $e', name: 'NotificationSync');
    }
  }
}
