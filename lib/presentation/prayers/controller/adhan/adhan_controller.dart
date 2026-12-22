part of '../../prayers.dart';

class AdhanController extends GetxController {
  static AdhanController get instance =>
      GetInstance().putOrFind(() => AdhanController());

  AdhanState state = AdhanState();

  // Tracks and updates current prayer highlighting reliably
  int _lastCurrentPrayerIndex = -1;
  Timer? _currentPrayerTimer;

  /// ضمانة تشغيل واحد: إعادة جدولة الإشعارات عند أول جهوزية للبيانات فقط
  /// (ما عداها من إعادة تهيئة تستدعيها صراحةً عند تغيير الإعدادات/الموقع).
  bool _prayerNotificationsBootstrapped = false;

  /// ثقب اختبار: ترحيل رمز الدولة غير الحاجب
  /// (resolveStoredCountryCodeInBackground) تطفئه الاختبارات إلا المعنيَّة به —
  /// فكثير من اختبارات المخزَّن القائمة لا تسجّل خدمة الاتصال، وهو أول ما يلمسه
  /// الترحيل.
  @visibleForTesting
  static bool enableBackgroundCountryCodeMigration = true;

  /// ترحيل رمز الدولة الجاري: النداء المتزامن ينتظر هذا المستقبل نفسه ولا
  /// يعود قبله، ففحص الصلاحية الذي يليه في مسار الخلفية يرى النتيجة. null = لا
  /// ترحيل جارٍ.
  Future<void>? _resolvingCountryCode;

  /// macOS: مسح نافذة الإشعارات كل ساعة وإعادة جدولتها عند تغيّر المنطقة
  /// الزمنية؛ بدءه بعد أول جدولة وإيقافه مع المتحكم.
  final PrayerRefillTicker? refillTicker = Platform.isMacOS
      ? PrayerRefillTicker(
          onTick: () =>
              PrayersNotificationsCtrl.instance.refillAdhanWindowIfNeeded(),
          onTimeZoneChanged: () =>
              PrayersNotificationsCtrl.instance.reschedulePrayers(),
        )
      : null;

  @override
  Future<void> onInit() async {
    // تحميل المستودع أولًا وبلا انتظار: فحص صلاحية الكاش يعتمد على طريقة الحساب،
    // ولا فحص لها إن لم يكن المستودع محمَّلًا.
    CountryDefaultsRepository.load();
    loadMadhabSelection();
    super.onInit();
    if (BGServices.isHeadless) {
      getShared;
      return;
    }
    if (GeneralController.instance.state.activeLocation.value) {
      // if (Platform.isAndroid || Platform.isIOS) {
      //   geo.setLocaleIdentifier('en');
      // }
      getShared;

      // ✅ FIX (race condition): انتظر تحميل بيانات الأذان من الكاش/الحساب
      // قبل بدء أي مؤقت يعتمد على state.prayerTimes. previously كانت المؤقتات
      // تبدأ فوراً بينما initializeStoredAdhan (المستدعاة من GeneralController)
      // لم تكتمل بعد، مما يؤدي لـ Null crash.
      // نترك initializeStoredAdhan للـ GeneralController._activateLocation لتجنب
      // الاستدعاء المزدوج، لكن نضمن أن المؤقتات لا تبدأ إلا بعد توفر البيانات.
      _startTimersWhenReady();
    }
  }

  /// إعادة جدولة الإقلاع: تنتظر أول فريم مرسوم ثم مهلة تتجاوز مدة السبلاش
  /// (4.3 ثانية + التنقل) قبل بدء العمل الثقيل كي لا يزاحم الرسم.
  Future<void> _bootstrapPrayerNotificationsAfterSplash() async {
    try {
      // macOS قد يُطلق بلا نافذة (مع تسجيل الدخول) فلا يُرسم أول إطار: مهلة كي
      // لا يقف جدول الإشعارات على انتظاره.
      final firstFrame = WidgetsBinding.instance.waitUntilFirstFrameRasterized;
      await (Platform.isMacOS
          ? firstFrame.timeout(const Duration(seconds: 10))
          : firstFrame);
    } catch (_) {}
    await Future<void>.delayed(const Duration(seconds: 5));
    if (BGServices.isHeadless) return;
    await PrayersNotificationsCtrl.instance.reschedulePrayers();
    refillTicker?.start();
    await _promptExactAlarmsOnce();
  }

  /// أندرويد: من فعّل الأذان الكامل قبل طلب إذن المنبّهات الدقيقة لا يمرّ بمسار
  /// الطلب، فيُسأل مرة واحدة. اختيار «الأذان» من الإعدادات يعيد السؤال لاحقًا.
  Future<void> _promptExactAlarmsOnce() async {
    if (!Platform.isAndroid ||
        fullAdhanPrayerCount() == 0 ||
        (GetStorage().read<bool>(EXACT_ALARM_PROMPTED) ?? false) ||
        await AdhanAlarmsScheduler.hasExactAlarmPermission()) {
      return;
    }
    // المستخدم غادر التطبيق أو أمامه نافذة أخرى: تُترك للفتح التالي.
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
        Get.context == null ||
        (Get.isDialogOpen ?? false) ||
        (Get.isBottomSheetOpen ?? false)) {
      return;
    }
    final accepted = await Get.dialog<bool>(const ExactAlarmDialog());
    await GetStorage().write(EXACT_ALARM_PROMPTED, true);
    if (accepted != true) return;
    if (await AdhanAlarmsScheduler.requestExactAlarmPermissionIfNeeded()) {
      await PrayersNotificationsCtrl.instance.reschedulePrayers();
    }
  }

  /// يبدأ المؤقتات الدورية فقط بعد أن تصبح بيانات الصلاة جاهزة.
  /// إذا لم تكن جاهزة بعد، يعيد المحاولة بعد ثانيتين (لمدة محدودة).
  void _startTimersWhenReady({int retries = 15}) {
    if (state.prayerTimes != null && state.sunnahTimes != null) {
      // البيانات جاهزة — ابدأ المؤقتات بأمان
      // لا نستدعي initializeStoredAdhan هنا — _activateLocation في
      // GeneralController تستدعيها بالفعل مع await. الاستدعاء المزدوج
      // كان يسبب سباق (race condition) يؤدي لبيانات خاطئة في الويدجت.
      // إعادة جدولة الإشعارات تنطلق من _finalizePrayerTimeInitialization
      // فور جهوزية البيانات — لا مهلة 8 ثوانٍ كانت تضيع إذا أُغلق التطبيق
      // قبل انقضائها.
      updateProgressBar();
      // Start periodic watcher after initial data likely loaded
      Future.delayed(const Duration(seconds: 10), () {
        updateCurrentPrayer();
      });
      Future.delayed(
        const Duration(seconds: 2),
        () async => state.location = await localizedLocation,
      );
      return;
    }

    if (retries <= 0) {
      log(
        'Timers not started: prayer data never became ready after retries',
        name: 'AdhanController',
      );
      return;
    }

    // أعد المحاولة بعد ثانيتين
    Future.delayed(
      const Duration(seconds: 2),
      () => _startTimersWhenReady(retries: retries - 1),
    );
  }

  @override
  void onClose() {
    state.timer?.cancel();
    _currentPrayerTimer?.cancel();
    refillTicker?.stop();
    super.onClose();
  }

  /// -------- [Methods] ----------

  Future<void> fetchCountryList() async {
    state.countryListFuture ??= getCountryList();
  }

  String prayerNameFromEnum(Prayer prayer) {
    switch (prayer) {
      case Prayer.fajr:
        return 'Fajr';
      case Prayer.sunrise:
        return 'Sunrise';
      case Prayer.dhuhr:
        return 'Dhuhr';
      case Prayer.asr:
        return 'Asr';
      case Prayer.maghrib:
        return 'Maghrib';
      case Prayer.isha:
        return 'Isha';
      default:
        return 'Fajr';
    }
  }

  Future<void> initTimes() async {
    // Guard: لا تحاول قراءة الأوقات إذا لم تكن مهيأة بعد
    if (state.prayerTimes == null || state.sunnahTimes == null) {
      log(
        'initTimes skipped: prayer data not ready yet',
        name: 'AdhanController',
      );
      return;
    }
    log('====================');
    log('Updating times...');
    log('====================');
    await Future.wait([
      getPrayerTime(
        0,
        state.prayerTimes!.fajr,
      ).then((v) => state.fajrTime.value = v),
      getPrayerTime(
        1,
        state.prayerTimes!.sunrise,
      ).then((v) => state.sunriseTime.value = v),
      getPrayerTime(
        2,
        state.prayerTimes!.dhuhr,
      ).then((v) => state.dhuhrTime.value = v),
      getPrayerTime(
        3,
        state.prayerTimes!.asr,
      ).then((v) => state.asrTime.value = v),
      getPrayerTime(
        4,
        state.prayerTimes!.maghrib,
      ).then((v) => state.maghribTime.value = v),
      getPrayerTime(
        5,
        state.prayerTimes!.isha,
      ).then((v) => state.ishaTime.value = v),
      getPrayerTime(
        6,
        state.sunnahTimes!.middleOfTheNight,
      ).then((v) => state.midnightTime.value = v),
      getPrayerTime(
        7,
        state.sunnahTimes!.lastThirdOfTheNight,
      ).then((v) => state.lastThirdTime.value = v),
    ]);
    log('Times updated, calling update...');
    // update();
  }

  Future<void> initializeAdhanVariables() async {
    if (GeneralController.instance.state.activeLocation.value) {
      final pos = Location.instance.position;
      if (pos == null) return;
      state.coordinates = Coordinates(pos.latitude, pos.longitude);
      state.dateComponents = DateComponents.from(state.now);
      await _buildPrayerState(country: Location.instance.country);
    }
  }

  /// يضبط علم الواجهة من المذهب المتوقع (اختيار المستخدم، وإلا افتراض دولته).
  void _syncIsHanafi() {
    state.isHanafi = MonthlyPrayerCache.expectedMadhabNow() == Madhab.hanafi;
  }

  /// يحمّل المذهب المتوقع إلى `state.isHanafi` — المصدر الوحيد
  /// MonthlyPrayerCache.expectedMadhabNow. يُستدعى عند بدء المتحكم (onInit)
  /// وقبل كل ملء من المخزَّن (getShared): فلا يُقرأ الحقل بقيمته الافتراضية في
  /// مسارٍ لم يمرّ بـgetShared (إقلاعٌ بلا موقع تلقائي ثم تفعيله داخل الجلسة).
  ///
  /// في الإقلاع البارد يُنداء (onInit) قبل اكتمال تحميل المستودع، فقيمة العلم
  /// حينها افتراضٌ مؤقت (الشافعي ما لم يكن هناك اختيار يدوي)؛ يُعاد ضبطه بعد
  /// اكتمال التحميل — يُحمَّل هنا إن لم يكن (idempotent، ولا يرمي) — فلا يظهر
  /// الشافعي مؤقتًا لمن بلده حنفية.
  void loadMadhabSelection() {
    final repository = CountryDefaultsRepository.load();
    _syncIsHanafi();
    unawaited(repository.then((_) => _syncIsHanafi()));
  }

  /// يبني معاملات الحساب والمواقيت من `state.coordinates` والإعدادات
  /// المخزَّنة — بلا موقع حي ولا شبكة. تشترك فيه المسار الحي
  /// (initializeAdhanVariables) ومسار المخزَّن (hydratePrayerStateFromStorage).
  Future<void> _buildPrayerState({required String country}) async {
    // تحميل المستودع مضمون هنا: _currentCalculationParams تنتظله قبل العودة.
    state.params = await _currentCalculationParams(autoCountryName: country);
    state.adjustments = OurPrayerAdjustments.fromGetStorage();
    state.params.adjustments = state.adjustments;

    // if (state.params.ishaAngle == null && state.params.ishaInterval == null) {
    //   throw const FormatException(
    //       "ishaAngle or ishaInterval must be defined for the selected calculation method");
    // }

    // المذهب المتوقع — اختيار المستخدم، وإلا افتراض دولته — للمعاملات وعلم
    // الواجهة معًا، فلا يعرض الواجهة مذهبًا غير الذي حُسب به.
    final madhab = MonthlyPrayerCache.expectedMadhabNow();
    state.params
      ..madhab = madhab
      // تحويل نقي بلا أثر جانبي: فعلُ الواجهة getHighLatitudeRule كان يُستدعى
      // هنا فيكتب التخزين ويُنبّه الواجهة من داخل مسار الحساب.
      ..highLatitudeRule = applicableHighLatitudeRule(
        getHighLatitudeRuleFromIndex(state.highLatitudeRuleIndex.value),
        state.params,
      );
    state.isHanafi = madhab == Madhab.hanafi;

    state.prayerTimesNow = PrayerTimes(
      state.coordinates,
      state.dateComponents,
      state.params,
    );
    state.sunnahTimes = SunnahTimes(state.prayerTimesNow!);
    state.prayerTimes = state.prayerTimesNow;
    // update();
    await initTimes();
    // بُنيت حالات المواقيت (من المخزَّن أو من الموقع الحي): لا فشلَ يُذكر.
    _fillFromStoredFailed = false;
  }

  /// معاملات طريقة الحساب الآن — من المصدر الواحد الذي يفحص به الكاش صلاحيته
  /// (MonthlyPrayerCache.currentCalculationDefaults): فلا يبقى انتخابان
  /// للافتتراضات ولا بحثان بالاسم — الوضع التلقائي رمزُ الدولة المخزَّن أولًا ثم
  /// اسمها كما خُزِّن، واليدوي الدولة المختارة كما كان؛ وما لم يُعرف فالاحتياطي.
  ///
  /// تحميل المستودع أولًا (القارئ متزامن ولا يحمّل). وبعدها يُعلَّم الرمز من
  /// الاسم ([autoCountryName]: المخزَّن في مسار المخزَّن، أو الحيّ في المسار
  /// الحي) إن كان غائبًا (بلا شبكة) في الوضع التلقائي، فيلحق الموقع القديم
  /// بالمسار بالرمز قبل القراءة.
  Future<CalculationParameters> _currentCalculationParams({
    required String autoCountryName,
  }) async {
    await CountryDefaultsRepository.load();
    if (state.autoCalculationMethod.value) {
      await learnStoredCountryCode(autoCountryName);
    }
    return MonthlyPrayerCache.currentCalculationDefaults().method
        .getParameters();
  }

  /// هل الحالة جاهزة لليوم الحالي؟ أي أن المواقيت محمّلة ومحسوبة لتاريخ اليوم.
  bool get isPrayerStateReadyForToday {
    if (state.prayerTimes == null || state.sunnahTimes == null) return false;
    final now = state.now;
    final d = state.dateComponents;
    return d.year == now.year && d.month == now.month && d.day == now.day;
  }

  /// فشل آخر ملءٍ من المخزَّن (في الذاكرة فقط، بلا مفتاح تخزين): يُرفع حين لا
  /// يُنتج الملءُ حالةً (رمى بناءُها أو ما قبله في initializeStoredAdhan)، ويُسقط
  /// عند بدء كل محاولة ملء، وعند بناء الحالة، وعند إنهاء كل تهيئة ناجحة (بالكاش
  /// أو بالحساب) حالاتُ اليوم جاهزة. تقرأه availability: غير النشط ذي الموقع
  /// المخزَّن يرى شاشة التفعيل بعد الفشل لا دائرة تحميل أبدًا، وبلا وميض عند
  /// الإقلاع (العلمُ بالفشل لا بغياب الحالة).
  /// ويُسقطه ذيلُ معالج الخطأ العام إن بقيت حالاتُ اليوم جاهزة بعد محاولةٍ رمت.
  bool _fillFromStoredFailed = false;

  /// آخر ملءٍ من المخزَّن فشل فلم يُنتج حالةً (تقرأه availability في المستودع).
  bool get fillFromStoredFailed => _fillFromStoredFailed;

  Future<bool>? _hydrateInFlight;

  /// يملأ حالة المواقيت من المخزَّن وحده — الموقع والإعدادات المخزَّنة — بلا موقع
  /// حي ولا شبكة. لمَن أطفأ «تحديد الموقع تلقائيًا»: كل مسارات التهيئة الأخرى
  /// مشروطة بموقع مفعّل، فتبقى الحالة فارغة في عملية جديدة ولا تنفعه
  /// استيقاظات الخلفية. الاستدعاءات المتوازية تتشارك عمليةً واحدة. يعيد false
  /// إن لم يوجد موقع مخزَّن.
  Future<bool> hydratePrayerStateFromStorage() {
    final running = _hydrateInFlight;
    if (running != null) return running;
    final run = _hydrateFromStorage().whenComplete(
      () => _hydrateInFlight = null,
    );
    _hydrateInFlight = run;
    return run;
  }

  Future<bool> _hydrateFromStorage() async {
    // بداية محاولة الملء: يُسقط علم فشل المحاولة السابقة.
    _fillFromStoredFailed = false;
    if (isPrayerStateReadyForToday) return true;
    return _recomputeFromStored();
  }

  /// جسم الملء من المخزَّن بلا فحص الجاهزية: يملأ الحالة من الموقع والإعدادات
  /// المخزَّنة وحدها. يُستعمل أيضاً لإعادة الحساب حين يتغيّر ما تعتمد عليه
  /// المعاملات (المذهب أو الطريقة أو القاعدة أو رمز الدولة) والموقع غير نشط.
  /// بعد بناء الحالة وقبل قراءة المواقيت منه يُحدَّث الكاش الشهري على الموقع
  /// المخزَّن (updateMonthlyDataInBackground): يُعاد بناء ما صار غير صالح من
  /// الشهر الجاري والتالي بعد تغيير المذهب أو الطريقة أو القاعدة، ويُعاد بناء
  /// الكاش القديم مرةً عند الإقلاع، والكاش الصالح لا يُعاد كتابته.
  Future<bool> _recomputeFromStored() async {
    // بداية محاولة الملء: يُسقط علم فشل المحاولة السابقة (تُنادى معالجات
    // الإعدادات هذه الدالة مباشرةً بلا مرور بـ_hydrateFromStorage).
    _fillFromStoredFailed = false;
    final stored = PrayerCacheManager.getStoredLocation();
    if (stored == null) {
      log(
        'No stored location to fill prayer state from',
        name: 'AdhanController',
      );
      return false;
    }
    var built = false;
    try {
      getShared;
      state.coordinates = Coordinates(stored.latitude, stored.longitude);
      state.dateComponents = DateComponents.from(state.now);
      await _buildPrayerState(country: PrayerCacheManager.getStoredCountry());
      built = true;
      // الكاش الشهري يُحدَّث على الموقع المخزَّن قبل قراءة المواقيت منه.
      await updateMonthlyDataInBackground();
      await _finalizePrayerTimeInitialization();
      log('Prayer state filled from stored location', name: 'AdhanController');
      return true;
    } catch (e) {
      // فشلُ الملء: لم يتمّ البناء فلا حالةَ أنتجها الملء — العلم مرفوع فلا
      // تبقى الواجهة دائرة تحميل أبدًا. وتمّ ثم رمى ما بعده (كاش الشهر أو
      // الإنهاء) فالعلم يتبع الجهوزية: بُنيت حالاتُ اليوم فلا فشلَ يُذكر.
      _fillFromStoredFailed = !built || !isPrayerStateReadyForToday;
      log(
        'Error filling prayer state from storage: $e',
        name: 'AdhanController',
      );
      return false;
    }
  }

  /// تهيئة بيانات الأذان المخزنة مع التحقق من الحاجة للتحديث
  /// Initialize stored adhan data with update check
  Future<void> initializeStoredAdhan({
    LatLng? currentLocation,
    LatLng? newLocation,
    bool forceUpdate = false,
  }) async {
    try {
      // ضمان تحميل المستودع قبل فحص صلاحية أي كاش (يعتمد على طريقة الحساب).
      await CountryDefaultsRepository.load();

      final controller = ConnectionController.instance;

      // تعيين حالة التحميل إلى true
      state.isLoadingPrayerData.value = true;
      update(['loading_state']);
      log('Initializing adhan data...', name: 'AdhanController');

      // الحصول على الموقع الحالي إذا لم يتم توفيره
      // Get current location if not provided
      currentLocation ??= PrayerCacheManager.getStoredLocation();

      if (currentLocation == null) {
        log('No location available', name: 'AdhanController');
        state.isLoadingPrayerData.value = false;
        update(['loading_state']);
        return;
      }

      // غير النشط الذي عنده موقع مخزَّن (وبلا forceUpdate): تُملأ حالته من
      // المخزَّن بالمسار القائم — فروع الكاش أدناه تشترط موقعها مفعَّلًا
      // (_convertDayPrayerTimesToState) فتنتهي بلا مواقيت. الملء يعيد بناء
      // الكاش الشهري إن كان قديمًا ويُسقط علم التحميل بنفسه؛ فإن فشل، أو كانت
      // الحالة جاهزة أصلًا فلا تمرّ بالإنهاء، يُسقط العلم هنا.
      if (!forceUpdate &&
          !GeneralController.instance.state.activeLocation.value) {
        var filled = false;
        try {
          filled = await hydratePrayerStateFromStorage();
        } catch (e) {
          // رمى الملء نفسه (خارج بناء الحالة): فشلُ بناء حالةٍ كذلك.
          _fillFromStoredFailed = true;
          log(
            'Error filling prayer state from storage: $e',
            name: 'AdhanController',
          );
        }
        if (!filled || state.isLoadingPrayerData.value) {
          state.isLoadingPrayerData.value = false;
          update(['loading_state']);
        }
        return;
      }

      // Offline: استخدم البيانات المخزنة قدر الإمكان (موقع + صلوات) بدون محاولة "تحديث".
      if (!controller.isOnline && !forceUpdate) {
        log(
          'Offline mode: using stored location/prayer data',
          name: 'AdhanController',
        );

        // 1) جرّب الكاش الشهري بفحص معاملاته (المذهب وطريقة الحساب وقاعدة خطوط
        // العرض): ما لا يجتاز الفحص يُرفض ويُمحى — مواقيت اليوم تُبنى محليًا
        // بالمذهب المتوقع أصلًا، لكن مواقيت التواريخ المختارة تُقرأ من هذا
        // الكاش بلا فحص، فبمحه تُحسب هذه عند الطلب بالمذهب المتوقع لا القديم.
        if (await _loadFromMonthlyCache(requireValidParams: true)) {
          return;
        }

        // 2) جرّب الكاش اليومي (أفضل من لا شيء عند عدم توفر الشهري)؛ ومعاملاتُه
        //    يفحصها fromJson: ما خالف المذهب أو الطريقة أو قاعدة العرض يُرفض.
        final cachedData = PrayerCacheManager.getCachedPrayerData();
        if (cachedData != null && state.fromJson(cachedData)) {
          await _finalizePrayerTimeInitialization();
          return;
        }

        // 3) كحل أخير: احسب محليًا باستخدام الموقع المخزن و params من الكاش الشهري إن وجدت.
        if (GeneralController.instance.state.activeLocation.value) {
          await _fetchAndCalculatePrayerTimes(currentLocation);
          await _finalizePrayerTimeInitialization();
        } else {
          state.isLoadingPrayerData.value = false;
          update(['loading_state']);
        }
        return;
      }

      // أولاً: محاولة استخدام النظام الشهري الجديد
      // First: Try to use monthly cache system
      if (!forceUpdate &&
          MonthlyPrayerCache.isMonthlyDataValid(
            currentLocation: currentLocation,
          )) {
        log('Using monthly cached prayer data', name: 'AdhanController');

        if (await _loadFromMonthlyCache()) {
          return;
        }
      }

      // ثانياً: محاولة استخدام النظام اليومي القديم كـ fallback
      // Second: Try to use daily cache system as fallback
      if (!forceUpdate &&
          PrayerCacheManager.isCacheValid(currentLocation: currentLocation)) {
        log('Using daily cached prayer data', name: 'AdhanController');

        // استرداد البيانات المخزنة
        // Restore cached data
        final cachedData = PrayerCacheManager.getCachedPrayerData();
        if (cachedData != null && state.fromJson(cachedData)) {
          await _finalizePrayerTimeInitialization();
          return;
        }
      }

      // ثالثاً: جلب بيانات جديدة وحفظها في النظام الشهري
      // Third: Fetch new data and save to monthly system
      log('Fetching new prayer data', name: 'AdhanController');

      if (GeneralController.instance.state.activeLocation.value) {
        await _fetchAndCalculatePrayerTimes(newLocation ?? currentLocation);
        await _saveToMonthlyCache(newLocation ?? currentLocation);
        await _finalizePrayerTimeInitialization();
      } else if (forceUpdate) {
        // غير النشطين = شريحة الطريقة اليدوية: تعديل الدقائق ومنتقي الدول ومسح
        // الكاش تستدعي بـforceUpdate، فيُعاد الحساب من الموقع المخزَّن دون جلب.
        // بلا موقع مخزَّن لا شيء يُحسب: يُسقط العلم هنا فقط؛ وعند النجاح يُسقطه
        // _finalizePrayerTimeInitialization وينبّه init_athan.
        final recalculated = await _recomputeFromStored();
        if (!recalculated) {
          state.isLoadingPrayerData.value = false;
          update(['loading_state']);
        }
      } else {
        // إيقاف حالة التحميل إذا لم يكن الموقع نشطاً
        state.isLoadingPrayerData.value = false;
        update(['loading_state']);
      }
    } catch (e) {
      log('Error initializing adhan: $e', name: 'AdhanController');
      // فشلُ بناء الحالة: يُرفع العلم قبل أي إشعارٍ للوحة (حقلٌ عادي لا Rx فلا
      // يُنبّه بنفسه)، فلا تُقرأ loading بين الإشعار ورفعه.
      _fillFromStoredFailed = true;
      // إيقاف حالة التحميل في حالة الخطأ
      state.isLoadingPrayerData.value = false;
      update(['loading_state']);
      // في حالة الخطأ، حاول استخدام البيانات المخزنة
      // In case of error, try to use cached data
      await _tryUseCachedData();
      // ذيل المحاولة: العلم يتبع الحالة كما صارت — إن جهزت حالاتُ اليوم (بنيت قبل
      // الرمي أو أعادها الكاش) أُسقط وأُنبّه اللوحة (حقلٌ عادي لا Rx فلا يُنبّه
      // بنفسه)؛ وإلا بقي مرفوعًا كما رُفع أعلاه.
      if (isPrayerStateReadyForToday && _fillFromStoredFailed) {
        _fillFromStoredFailed = false;
        update(['loading_state']);
      }
    }
  }

  /// جلب وحساب أوقات الصلاة
  /// Fetch and calculate prayer times
  Future<void> _fetchAndCalculatePrayerTimes(LatLng? currentLocation) async {
    try {
      await initializeAdhanVariables();
      await fetchCountryList();
      await state.countryListFuture;

      // حفظ البيانات الجديدة
      // Save new data (skip when uninitialized to avoid writing junk cache)
      final json = state.toJson();
      if (json.isNotEmpty) {
        PrayerCacheManager.savePrayerData(json, currentLocation);
      }
    } catch (e) {
      log('Error fetching prayer times: $e', name: 'AdhanController');
      rethrow;
    }
  }

  /// إنهاء تهيئة أوقات الصلاة
  /// Finalize prayer time initialization
  Future<void> _finalizePrayerTimeInitialization() async {
    // ذيلُ كل تهيئة ناجحة (بالكاش أو بالحساب) وحالاتُ اليوم جاهزة: لا فشلَ يُذكر،
    // قبل إشعارات الإنهاء فترى اللوحة النتيجة. وإن جاء الإنهاء بحالةٍ غير جاهزة
    // (فرعُ كاشٍ شهري لغير النشط) فالعلم كما هو.
    if (isPrayerStateReadyForToday) _fillFromStoredFailed = false;
    await initTimes();
    state.isPrayerTimesInitialized.value = true;

    // إعادة جدولة إشعارات الإقلاع مؤجلة حتى ما بعد السبلاش: سلاسل الجدولة
    // الطويلة كانت تزاحم رسمه فتقطّع الفتح. البناء-فوق-الموجود يجعل التأجيل
    // آمنًا — إشعارات الفتح السابق تبقى صالحة حتى انطلاق هذه.
    if (!BGServices.isHeadless && !_prayerNotificationsBootstrapped) {
      _prayerNotificationsBootstrapped = true;
      unawaited(_bootstrapPrayerNotificationsAfterSplash());
    }

    // إيقاف حالة التحميل
    state.isLoadingPrayerData.value = false;
    update(['loading_state', 'init_athan']);

    // حساب أوقات الصلاة للتاريخ المختار (اليوم الحالي في البداية)
    // Calculate prayer times for selected date (current day initially)
    await calculatePrayerTimesForDate(state.selectedDate);

    update(['init_athan', 'update_progress']);
    PrayerProgressController.instance.updateProgress();

    // Ensure precise scheduling starts after times are ready
    updateCurrentPrayer();

    // إعادة بناء الإشعار الدائم بعد جهوزية الأوقات (تغيّر موقع/طريقة/تعديل)
    unawaited(PrayerCountdownNotificationService.instance.refresh());

    // ترحيل رمز الدولة للموقع القديم (حُفظ بلا رمز) بعد أول عرض للمواقيت:
    // غير حاجب، ولا يُنفَّذ دون اتصال، ولا يرمي.
    unawaited(resolveStoredCountryCodeInBackground());

    // تحديث الـ widget بعد تهيئة أوقات الصلاة مباشرة
    // Update widget immediately after prayer times initialization
    if (Platform.isIOS || Platform.isAndroid || Platform.isMacOS) {
      Future.delayed(const Duration(milliseconds: 500), () {
        PrayersWidgetConfig().updatePrayersDate();
        log(
          'Widget update triggered after prayer times initialization',
          name: 'AdhanController',
        );
      });
    }
  }

  /// تحميل البيانات من التخزين الشهري
  /// Load data from monthly cache
  ///
  /// [requireValidParams]: يُفعَّل حيث يُحمَّل الكاش بلا فحص صلاحيته الكامل
  /// (الفرع غير المتصل) — يرفض ما لا يجتاز فحص المعاملات (المذهب المتوقع
  /// وطريقة الحساب وقاعدة خطوط العرض)، وعند الرفض يُمحى الكاش الشهري كله
  /// (كل الأشهر — لا الشهر المرفوض وحده) ولا يُترك في مكانه.
  Future<bool> _loadFromMonthlyCache({bool requireValidParams = false}) async {
    try {
      final today = DateTime.now();
      final todayPrayerTimes = MonthlyPrayerCache.getPrayerTimesForDate(today);

      if (todayPrayerTimes != null) {
        if (requireValidParams) {
          final storedData = MonthlyPrayerCache.dataForMonth(today);
          final storedParams = storedData == null
              ? null
              : MonthlyPrayerData.fromJson(storedData).params;
          if (storedParams == null ||
              !MonthlyPrayerCache._areParamsValid(storedParams)) {
            log(
              'Monthly cache rejected: calculation params mismatch — clearing it',
              name: 'AdhanController',
            );
            MonthlyPrayerCache.clearMonthlyCache();
            return false;
          }
        }

        // تحويل بيانات اليوم إلى البيانات المطلوبة للحالة
        await _convertDayPrayerTimesToState(todayPrayerTimes);
        // تحديث مبكر للواجهة لعرض الأوقات المخزّنة قبل أي حسابات إضافية
        update(['init_athan']);
        await _finalizePrayerTimeInitialization();
        return true;
      }

      return false;
    } catch (e) {
      log('Error loading from monthly cache: $e', name: 'AdhanController');
      return false;
    }
  }

  /// تحويل بيانات يوم واحد إلى حالة الكونترولر
  /// Convert single day prayer times to controller state
  Future<void> _convertDayPrayerTimesToState(DayPrayerTimes dayTimes) async {
    // تعيين الإحداثيات والمعاملات (يجب الحصول عليها من المخزن أو إعادة حسابها)
    if (GeneralController.instance.state.activeLocation.value) {
      final pos = Location.instance.position;
      if (pos == null) return;
      state.coordinates = Coordinates(pos.latitude, pos.longitude);
      state.dateComponents = DateComponents.from(dayTimes.date);

      // الحصول على المعاملات المحفوظة وإنشاء PrayerTimes
      await initializeAdhanVariables();
    }
  }

  /// حفظ البيانات في التخزين الشهري
  /// Save data to monthly cache
  Future<void> _saveToMonthlyCache(LatLng location) async {
    try {
      final now = DateTime.now();
      await MonthlyPrayerCache.saveMonthlyPrayerData(
        location: location,
        params: state.params,
        month: DateTime(now.year, now.month, 1),
      );
      log('Data saved to monthly cache', name: 'AdhanController');
    } catch (e) {
      log('Error saving to monthly cache: $e', name: 'AdhanController');
      // في حالة الخطأ، لا نعيد رمي الاستثناء لأن الحفظ اليومي ما زال يعمل
      // Don't rethrow as daily saving still works as fallback
    }
  }

  /// محاولة استخدام البيانات المخزنة في حالة الخطأ
  /// Try to use cached data in case of error
  Future<void> _tryUseCachedData() async {
    try {
      // ضمان تحميل المستودع قبل فحص صلاحية أي كاش (يعتمد على طريقة الحساب).
      await CountryDefaultsRepository.load();

      // محاولة النظام الشهري أولاً
      final currentLocation = PrayerCacheManager.getStoredLocation();
      if (currentLocation != null &&
          MonthlyPrayerCache.isMonthlyDataValid(
            currentLocation: currentLocation,
          )) {
        if (await _loadFromMonthlyCache()) {
          return;
        }
      }

      // محاولة النظام اليومي كـ fallback
      final cachedData = PrayerCacheManager.getCachedPrayerData();
      if (cachedData != null && state.fromJson(cachedData)) {
        await _finalizePrayerTimeInitialization();
        return;
      }

      log('No valid cached data available', name: 'AdhanController');
      // إيقاف حالة التحميل
      state.isLoadingPrayerData.value = false;
      update(['init_athan', 'loading_state']);
    } catch (e) {
      log('Error in _tryUseCachedData: $e', name: 'AdhanController');
      // إيقاف حالة التحميل في حالة الخطأ أيضا
      state.isLoadingPrayerData.value = false;
      update(['loading_state']);
    }
  }

  Future<List<String>> getCountryList() async {
    // Normalize existing cache (useful after hot-reload or legacy code paths)
    if (state.countries.isNotEmpty) {
      final normalized =
          state.countries
              .map((c) => c.trim())
              .where((c) => c.isNotEmpty)
              .toSet()
              .toList()
            ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      state.countries = normalized;
      return state.countries;
    }

    await CountryDefaultsRepository.load();
    if (!CountryDefaultsRepository.isLoaded) {
      // مسار الخطأ كما كان قبل المستودع: قائمة فارغة بلا تفسير تُخفي السبب.
      throw StateError('country defaults asset unavailable');
    }
    final List<CountryDefaults> all = CountryDefaultsRepository.all;

    final countriesSet = <String>{};
    for (final entry in all) {
      final country = entry.name.trim();
      if (country.isEmpty) continue;
      countriesSet.add(country);
    }

    final countries = countriesSet.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    state.countries = countries;
    return countries;
  }

  void updateProgress() {
    var now = DateTime.now();
    var totalMinutes = 24 * 60;
    var currentMinutes = now.hour * 60 + now.minute;
    state.timeProgress.value = (currentMinutes / totalMinutes) * 100;
    update(['update_progress']);
  }

  /// تحديث شريط التقدم بصورة دورية
  /// Update progress bar periodically
  void updateProgressBar() {
    Timer.periodic(const Duration(minutes: 1), (timer) {
      // Refresh progress widgets and lightly rebuild prayer list for visual
      // tweaks. prohibitionTimes: إعادة تقييم أوقات النهي (getter نقي بلا update)
      update(['update_progress', 'init_athan', 'prohibitionTimes']);
    });
  }

  /// قائمة أسماء الصلوات مع التفاصيل
  /// Prayer names list with details
  List<Map<String, dynamic>> get prayerNameList {
    // تجنّب Null أثناء الإقلاع: أعد قائمة فارغة حتى تُهيّأ الأوقات
    if (state.prayerTimes == null || state.sunnahTimes == null) {
      return const [];
    }
    try {
      return generatePrayerNameList(state);
    } catch (e) {
      log('generatePrayerNameList error: $e', name: 'AdhanController');
      return const [];
    }
  }

  /// تحديث قائمة أسماء الصلوات
  /// Update prayer names list
  set updatePrayerNameList(List<Map<String, dynamic>> newList) {
    update(['init_athan']);
  }

  /// تحديث الصلاة الحالية بصورة دورية مع إعادة بناء عناصر الواجهة عند التغيير
  /// Update current prayer periodically and rebuild related UI when it changes
  void updateCurrentPrayer() {
    // Cancel any previous timer and seed the current prayer index
    _currentPrayerTimer?.cancel();
    _lastCurrentPrayerIndex = getCurrentPrayerByDateTime();

    // Push a lightweight update for time-dependent widgets
    update(['update_progress', 'init_athan']);

    // Schedule an exact tick at the next prayer change
    _scheduleNextPrayerTick();
  }

  /// جدولة مؤقّت لموعد تغيّر الصلاة التالي بدقّة
  /// Schedule a one-shot timer to fire exactly at the next prayer boundary
  void _scheduleNextPrayerTick() {
    // Determine duration until next prayer change using existing helper
    final Duration wait = _timeUntilNextPrayerChange();

    // Safety: ensure at least 1s to avoid zero/negative durations
    final Duration safeWait = wait.inSeconds <= 0
        ? const Duration(seconds: 1)
        : wait;

    _currentPrayerTimer = Timer(safeWait, () {
      final currentIndex = getCurrentPrayerByDateTime();
      getTimeNowColor();

      final changed = currentIndex != _lastCurrentPrayerIndex;
      _lastCurrentPrayerIndex = currentIndex;

      if (changed) {
        // Update only the necessary widgets: list highlight, selected date views, and progress visuals
        update(['init_athan', 'selected_date_prayers', 'update_progress']);
        // قلب الإشعار الدائم لحظة دخول الصلاة الجديدة بدقة
        unawaited(PrayerCountdownNotificationService.instance.refresh());
      } else {
        // Still refresh progress/time-bound widgets
        update(['update_progress']);
      }

      // Schedule the next tick for the following boundary
      _scheduleNextPrayerTick();
    });
  }

  /// الوقت المتبقي حتى تغيّر الصلاة الحاليّة إلى التي تليها
  /// Uses controller's duration helper for current prayer
  Duration _timeUntilNextPrayerChange() {
    try {
      final int idx = getCurrentPrayerByDateTime();
      final Duration d = getDurationLeftForPrayerByIndex(idx).value;
      // Guard against unrealistic values
      if (d.isNegative) return const Duration(seconds: 1);
      // Cap extremely long waits to avoid potential platform timer quirks (optional)
      return d;
    } catch (_) {
      // Fallback to a short retry if anything goes wrong
      return const Duration(seconds: 5);
    }
  }

  /// مسح البيانات المخزنة وإعادة الحساب
  /// Clear cached data and recalculate
  Future<void> clearCacheAndRecalculate() async {
    state.isLoadingPrayerData.value = true;
    update(['loading_state']);
    state.box.remove(PRAYER_TIME_DATE);
    state.box.remove(PRAYER_TIME);
    await initializeStoredAdhan(forceUpdate: true);
  }

  /// حساب أوقات الصلاة لتاريخ محدد
  /// Calculate prayer times for specific date
  Future<void> calculatePrayerTimesForDate(DateTime selectedDate) async {
    try {
      if (!GeneralController.instance.state.activeLocation.value) return;

      // أولاً: الكاش الشهري — إن كان صالحًا (الموقع المخزَّن ولقطة الإعدادات
      // ومعاملات الحساب، ومنها قاعدة خطوط العرض): الشهر الجاري وحده يُعاد
      // توليده عند تغيّر المعاملات، فكانت تواريخ شهر آخر تُعرض بالقديمة.
      // First: Try to get data from monthly cache, only while it is valid
      final cacheLocation = PrayerCacheManager.getStoredLocation();
      final DayPrayerTimes? cachedDayData =
          cacheLocation != null &&
              MonthlyPrayerCache.isMonthlyDataValid(
                currentLocation: cacheLocation,
                date: selectedDate,
              )
          ? MonthlyPrayerCache.getPrayerTimesForDate(selectedDate)
          : null;
      if (cachedDayData != null) {
        log(
          'Using monthly cached data for selected date',
          name: 'AdhanController',
        );
        await _loadSelectedDateFromCache(cachedDayData);
        return;
      }

      // ثانياً: حساب البيانات يدوياً إذا لم تكن متوفرة في التخزين
      // Second: Calculate manually if not available in cache
      log(
        'Calculating prayer times for selected date manually',
        name: 'AdhanController',
      );
      await _calculateSelectedDateManually(selectedDate);
    } catch (e) {
      log(
        'Error calculating prayer times for date: $e',
        name: 'AdhanController',
      );
    }
  }

  /// تحميل بيانات التاريخ المختار من البيانات المخزنة
  /// Load selected date data from cached data
  Future<void> _loadSelectedDateFromCache(DayPrayerTimes cachedData) async {
    // تحويل البيانات المخزنة إلى النصوص المطلوبة للواجهة
    await Future.wait([
      getPrayerTime(
        0,
        cachedData.fajr,
      ).then((v) => state.selectedDateFajrTime.value = v),
      getPrayerTime(
        1,
        cachedData.sunrise,
      ).then((v) => state.selectedDateSunriseTime.value = v),
      getPrayerTime(
        2,
        cachedData.dhuhr,
      ).then((v) => state.selectedDateDhuhrTime.value = v),
      getPrayerTime(
        3,
        cachedData.asr,
      ).then((v) => state.selectedDateAsrTime.value = v),
      getPrayerTime(
        4,
        cachedData.maghrib,
      ).then((v) => state.selectedDateMaghribTime.value = v),
      getPrayerTime(
        5,
        cachedData.isha,
      ).then((v) => state.selectedDateIshaTime.value = v),
      getPrayerTime(
        6,
        cachedData.midnight,
      ).then((v) => state.selectedDateMidnightTime.value = v),
      getPrayerTime(
        7,
        cachedData.lastThird,
      ).then((v) => state.selectedDateLastThirdTime.value = v),
    ]);

    // تحديث الواجهة
    update(['init_athan', 'selected_date_prayers']);
  }

  /// حساب بيانات التاريخ المختار يدوياً
  /// Calculate selected date data manually
  Future<void> _calculateSelectedDateManually(DateTime selectedDate) async {
    final pos = Location.instance.position;
    if (pos == null) return;
    state.coordinates = Coordinates(pos.latitude, pos.longitude);
    state.dateComponents = DateComponents.from(selectedDate);

    state.params = await _currentCalculationParams(
      autoCountryName: Location.instance.country,
    );
    state.adjustments = OurPrayerAdjustments.fromGetStorage();
    state.params.adjustments = state.adjustments;
    // المذهب المتوقع — اختيار المستخدم، وإلا افتراض دولته — للمعاملات وعلم
    // الواجهة معًا (المستودع محمَّل: _currentCalculationParams تنتظله).
    final madhab = MonthlyPrayerCache.expectedMadhabNow();
    state.params
      ..madhab = madhab
      // تحويل نقي بلا أثر جانبي: فعلُ الواجهة getHighLatitudeRule كان يُستدعى
      // هنا فيكتب التخزين ويُنبّه الواجهة من داخل مسار الحساب.
      ..highLatitudeRule = applicableHighLatitudeRule(
        getHighLatitudeRuleFromIndex(state.highLatitudeRuleIndex.value),
        state.params,
      );
    state.isHanafi = madhab == Madhab.hanafi;

    state.selectedDatePrayerTimes = PrayerTimes(
      state.coordinates,
      state.dateComponents,
      state.params,
    );
    state.selectedDateSunnahTimes = SunnahTimes(state.selectedDatePrayerTimes!);

    await Future.wait([
      getPrayerTime(
        0,
        state.selectedDatePrayerTimes!.fajr,
      ).then((v) => state.selectedDateFajrTime.value = v),
      getPrayerTime(
        1,
        state.selectedDatePrayerTimes!.sunrise,
      ).then((v) => state.selectedDateSunriseTime.value = v),
      getPrayerTime(
        2,
        state.selectedDatePrayerTimes!.dhuhr,
      ).then((v) => state.selectedDateDhuhrTime.value = v),
      getPrayerTime(
        3,
        state.selectedDatePrayerTimes!.asr,
      ).then((v) => state.selectedDateAsrTime.value = v),
      getPrayerTime(
        4,
        state.selectedDatePrayerTimes!.maghrib,
      ).then((v) => state.selectedDateMaghribTime.value = v),
      getPrayerTime(
        5,
        state.selectedDatePrayerTimes!.isha,
      ).then((v) => state.selectedDateIshaTime.value = v),
      getPrayerTime(
        6,
        state.selectedDateSunnahTimes!.middleOfTheNight,
      ).then((v) => state.selectedDateMidnightTime.value = v),
      getPrayerTime(
        7,
        state.selectedDateSunnahTimes!.lastThirdOfTheNight,
      ).then((v) => state.selectedDateLastThirdTime.value = v),
    ]);

    // تحديث الواجهة
    update(['init_athan', 'selected_date_prayers']);
  }

  /// تحديث التاريخ المختار وحساب أوقات الصلاة
  /// Update selected date and calculate prayer times
  Future<void> updateSelectedDate(DateTime newDate) async {
    state.selectedDate = newDate;
    await calculatePrayerTimesForDate(newDate);
  }

  /// تحديث الكاش الشهري على الموقع المخزَّن — للنشط وغير النشط ما دام موقعٌ
  /// مخزَّن: يُعاد بناء الشهر الجاري ثم الشهر التالي إن لم يكونا صالحين (الموقع
  /// ولقطة الإعدادات والمعاملات)، ولا يُكتب شيءٌ إن كانا صالحين. حارس: تُكتب
  /// الأشهر بمعاملات الحالة الحالية، فلا تُكتب إلا إذا طابقت الإعدادات المتوقعة
  /// الآن (المذهب والطريقة والقاعدة) — وإلا فالحالة لم تُعَد بناءها بعد (والإعادة
  /// تسبق الكتابة في _recomputeFromStored) ويُكتفى بتسجيل سطر.
  /// Update the monthly cache on the stored location — active or not, and only
  /// when the state params match the settings expected now.
  Future<void> updateMonthlyDataInBackground() async {
    try {
      // ضمان تحميل المستودع قبل فحص صلاحية الكاش (يعتمد على طريقة الحساب).
      await CountryDefaultsRepository.load();

      final currentLocation = PrayerCacheManager.getStoredLocation();
      if (currentLocation != null) {
        // الحارس: معاملات الحالة لا تطابق الإعدادات المتوقعة الآن — الحالة
        // قديمة ولم تُعَد بناءها، فلا تُكتب الأشهر بحسابٍ لا يريده المستخدم.
        if (!MonthlyPrayerCache._areParamsValid(state.params)) {
          log(
            'Monthly data not updated: state params mismatch current settings',
            name: 'AdhanController',
          );
          return;
        }
        log(
          'Updating monthly prayer data in background',
          name: 'AdhanController',
        );

        final now = DateTime.now();
        final currentCacheValid = MonthlyPrayerCache.isMonthlyDataValid(
          currentLocation: currentLocation,
        );
        if (!currentCacheValid) {
          await MonthlyPrayerCache.saveMonthlyPrayerData(
            location: currentLocation,
            params: state.params,
            month: DateTime(now.year, now.month, 1),
          );
        }

        // أيضاً تحديث الشهر التالي للاستعداد
        final nextMonth = DateTime(now.year, now.month + 1, 1);
        if (!MonthlyPrayerCache.isMonthlyDataValid(
          currentLocation: currentLocation,
          date: nextMonth,
        )) {
          await MonthlyPrayerCache.saveMonthlyPrayerData(
            location: currentLocation,
            params: state.params,
            month: nextMonth,
          );
        }

        log('Monthly data updated successfully', name: 'AdhanController');
      }
    } catch (e) {
      log('Error updating monthly data: $e', name: 'AdhanController');
    }
  }

  /// فحص وتنظيف البيانات القديمة
  /// Check and clean old data
  Future<void> cleanupOldData() async {
    try {
      // ضمان تحميل المستودع قبل فحص صلاحية الكاش (يعتمد على طريقة الحساب).
      await CountryDefaultsRepository.load();

      // تنظيف البيانات اليومية القديمة إذا كان لدينا بيانات شهرية صالحة
      final currentLocation = PrayerCacheManager.getStoredLocation();
      if (currentLocation != null &&
          MonthlyPrayerCache.isMonthlyDataValid(
            currentLocation: currentLocation,
          )) {
        log('Cleaning up old daily cache data', name: 'AdhanController');
        PrayerCacheManager.clearCache();
      }
    } catch (e) {
      log('Error during cleanup: $e', name: 'AdhanController');
    }
  }
}
