part of '../../../prayers.dart';

extension AdhanUi on AdhanController {
  /// -------- [OnTaps] ----------

  Future<void> hanafiOnTap(bool value) async {
    // تفعيل المذهب الحنفي وإلغاء تفعيل الشافعي - Activate Hanafi madhab and deactivate Shafi'i
    state.isHanafi = value;
    state.box.write(SHAFI, state.isHanafi);
    state.isLoadingPrayerData.value = true;
    bool recalculated;
    try {
      if (GeneralController.instance.state.activeLocation.value) {
        await initializeStoredAdhan(forceUpdate: true);
        recalculated = true;
      } else {
        // الموقع غير نشط: يعيد initializeStoredAdhan(forceUpdate) الحساب من
        // المخزَّن لكنه لا يُبدي نتيجته — يُستدعى _recomputeFromStored مباشرةً
        // ليعرف المعالج النجاح فيعيد الجدولة، فلا يلزم إعادة تشغيل ليظهر
        // المذهب الجديد.
        recalculated = await _recomputeFromStored();
        if (!recalculated) {
          // لا موقع مخزَّن: لا شيء يُحسب، فلا يبقى مؤشر التحميل دائرًا
          // (_recomputeFromStored تعيد false بلا أن تمسّ العلم). والاختيار غيّر
          // isHanafi: تُعاد أزرار المذهب (init_athan) مع مؤشر التحميل.
          state.isLoadingPrayerData.value = false;
          update(['loading_state', 'init_athan']);
        }
      }
    } finally {
      // كل مسار — نجح أو فشل أو رمى — يُسقط علم التحميل ويعيد بناء أب المفتاح
      // (GetBuilder ذي المعرف init_athan) فيعرض قيمة المصدر.
      state.isLoadingPrayerData.value = false;
      update(['init_athan']);
    }
    // تبديل المذهب يغيّر وقت العصر: تُعاد جدولة الإشعارات كما بعد منتقي الدول،
    // وإلا بقي إشعار العصر بالمذهب القديم حتى إقلاع لاحق.
    if (recalculated) {
      await PrayersNotificationsCtrl.instance.reschedulePrayers();
    }
  }

  Future<void> adjustPrayerTime(int index, {bool isAdding = true}) async {
    log("Before adjustment: ${prayerNameList[index]['adjustment']}");
    state.adjustments.addAdjustment(
      prayerNameList[index]['sharedAdjustment'],
      isAdding ? 1 : -1,
    );

    log("After adjustment: ${prayerNameList[index]['adjustment']}");
    state.box.remove(PRAYER_TIME_DATE);
    state.box.remove(PRAYER_TIME);
    state.isLoadingPrayerData.value = true;
    // await ضروري كي يعكس مؤشر تحميل المفتاح المدة الفعلية لإعادة الحساب
    bool recalculated;
    try {
      if (GeneralController.instance.state.activeLocation.value) {
        await initializeStoredAdhan(forceUpdate: true);
        recalculated = true;
      } else {
        // الموقع غير نشط: يعيد initializeStoredAdhan(forceUpdate) الحساب من
        // المخزَّن لكنه لا يُبدي نتيجته — يُستدعى _recomputeFromStored مباشرةً
        // ليعرف المعالج النجاح فيعيد الجدولة.
        recalculated = await _recomputeFromStored();
        if (!recalculated) {
          // لا موقع مخزَّن: لا شيء يُحسب، فلا يبقى مؤشر التحميل دائرًا
          // (_recomputeFromStored تعيد false بلا أن تمسّ العلم).
          state.isLoadingPrayerData.value = false;
          update(['loading_state']);
        }
      }
    } finally {
      // كل مسار — نجح أو فشل أو رمى — يُسقط علم التحميل ويعيد بناء أب المفتاح
      // (GetBuilder ذي المعرف init_athan) فيعرض قيمة المصدر.
      state.isLoadingPrayerData.value = false;
      update(['init_athan']);
    }
    // تعديل الدقائق يغيّر مواقيت الإشعارات: تُعاد جدولتها كما بعد منتقي
    // الدول، وإلا بقيت بالوقت القديم حتى إقلاع لاحق. وفي الموقع غير النشط
    // بعد نجاح إعادة الحساب فقط.
    if (recalculated) {
      await PrayersNotificationsCtrl.instance.reschedulePrayers();
    }
  }

  Future<void> switchAutoCalculation(bool value) async {
    state.autoCalculationMethod.value = value;
    // sl<NotificationController>().initializeNotification();
    state.box.write(AUTO_CALCULATION, value);
    state.isLoadingPrayerData.value = true;
    // await ضروري كي يعكس مؤشر تحميل المفتاح المدة الفعلية لإعادة الحساب
    bool recalculated;
    try {
      if (GeneralController.instance.state.activeLocation.value) {
        await initializeStoredAdhan(forceUpdate: true);
        recalculated = true;
      } else {
        // الموقع غير نشط: يعيد initializeStoredAdhan(forceUpdate) الحساب من
        // المخزَّن لكنه لا يُبدي نتيجته — يُستدعى _recomputeFromStored مباشرةً
        // ليعرف المعالج النجاح فيعيد الجدولة، فلا يلزم إعادة تشغيل ليظهر
        // الطريقة الجديدة.
        recalculated = await _recomputeFromStored();
        if (!recalculated) {
          // لا موقع مخزَّن: لا شيء يُحسب، فلا يبقى مؤشر التحميل دائرًا
          // (_recomputeFromStored تعيد false بلا أن تمسّ العلم).
          state.isLoadingPrayerData.value = false;
          update(['loading_state']);
        }
      }
    } finally {
      // كل مسار — نجح أو فشل أو رمى — يُسقط علم التحميل ويعيد بناء أب المفتاح
      // (GetBuilder ذي المعرف init_athan) فيعرض قيمة المصدر.
      state.isLoadingPrayerData.value = false;
      update(['init_athan']);
    }
    // تبديل طريقة الحساب يغيّر المواقيت: تُعاد جدولة الإشعارات كما بعد منتقي
    // الدول، وإلا بقيت إشعارات بالطريقة القديمة حتى إقلاع لاحق. وفي الموقع
    // غير النشط بعد نجاح إعادة الحساب فقط.
    if (recalculated) {
      await PrayersNotificationsCtrl.instance.reschedulePrayers();
    }
  }

  Future<void> notificationOptionsOnTap(int i, int prayerIndex) async {
    // قبل الجدولة: الأذان الكامل على أندرويد يلزمه إذن المنبّهات الدقيقة.
    final exactAlarmsJustGranted =
        notificationOptions[i]['title'] == 'sound' &&
        await AdhanAlarmsScheduler.requestExactAlarmPermissionIfNeeded();
    await PrayersNotificationsCtrl.instance.scheduleDailyNotificationsForPrayer(
      prayerIndex,
      prayerNameList[prayerIndex]['title'],
      notificationOptions[i]['title'],
    );
    // تفعيل إشعار قد يفتح استيقاظات الخلفية (iOS مع موقع مخزَّن): يُقيَّم
    // التسجيل فورًا لا عند الإقلاع البارد التالي.
    unawaited(GeneralController.instance.syncPrayerBackgroundRegistration());
    // await NotifyHelper()
    //     .scheduledNotification(
    //       reminderId: 99999,
    //       title: 'Fajr'.tr,
    //       summary: 'وقت صلاة الفجر',
    //       body: 'fajrBody'.tr,
    //       isRepeats: false,
    //       time: DateTime.now().add(const Duration(seconds: 10)),
    //       payload: {'sound_type': 'sound'},
    //     )
    //     .then((_) => Get.back());
    update(['change_notification']);
    // بقية الصلوات جُدولت قبل الإذن بمنبّهات غير دقيقة.
    if (exactAlarmsJustGranted) {
      unawaited(PrayersNotificationsCtrl.instance.reschedulePrayers());
    }
  }

  /// تعديل إزاحة الإقامة لصلاة معينة بخطوة iqamaOffsetStep.
  Future<void> adjustIqamaOffset(int index, {bool isAdding = true}) async {
    if (!IqamaOffsets.hasIqama(index)) return;
    state.iqamaOffsets.adjustByIndex(
      index,
      isAdding ? iqamaOffsetStep : -iqamaOffsetStep,
    );
    update(['init_athan']);
    unawaited(
      WidgetContentService.sync(iqamaOffsets: state.iqamaOffsets.values),
    );
    // تحديث إشعارات الإقامة إن كانت مفعلة (نافذة قصيرة — عملية رخيصة).
    if (state.iqamaNotificationsEnabled.value) {
      try {
        await PrayersNotificationsCtrl.instance.scheduleIqamaNotifications();
      } catch (e) {
        log('Failed to refresh iqama notifications: $e', name: 'AdhanUi');
      }
    }
  }

  /// تفعيل/تعطيل إشعارات الإقامة. التبديل يغيّر ميزانية خانات iOS
  /// فيلزم إعادة جدولة كاملة لاشعارات الأذان.
  /// نداء المنصة داخل try/finally: `finally` يستدعي update(['init_athan'])
  /// فيُعاد بناء أب المفتاح (GetBuilder ذي المعرف) فيعرض قيمة المصدر (Rx
  /// والتخزين) ولو رمى النداء.
  Future<void> toggleIqamaNotifications(bool value) async {
    state.iqamaNotificationsEnabled.value = value;
    state.box.write(IQAMA_NOTIFICATIONS_ENABLED, value);
    try {
      await PrayersNotificationsCtrl.instance.reschedulePrayers();
      unawaited(GeneralController.instance.syncPrayerBackgroundRegistration());
    } finally {
      update(['init_athan']);
    }
  }

  /// إظهار/إخفاء وقت الإقامة في قائمة الصلوات (لا يؤثر على الإشعارات).
  /// لا نداء منصة هنا؛ والكتابة في التخزين داخل try/finally تكافؤًا مع أخواته:
  /// `finally` يستدعي update(['init_athan']) فيُعاد بناء أب المفتاح (GetBuilder
  /// ذي المعرف) ولو رمت الكتابة.
  void toggleShowIqamaTimes(bool value) {
    state.showIqamaTimes.value = value;
    try {
      state.box.write(SHOW_IQAMA_TIMES, value);
    } finally {
      update(['init_athan']);
    }
  }

  /// تفعيل/تعطيل الإشعار الدائم بالعدّ التنازلي للصلاة القادمة.
  /// يطلب أذونات الإشعارات عند التفعيل ويبني/يلغي الإشعار والمنبّهات.
  /// نداء المنصة داخل try/finally: `finally` يستدعي update(['init_athan'])
  /// فيُعاد بناء أب المفتاح (GetBuilder ذي المعرف) فيعرض قيمة المصدر (Rx
  /// والتخزين) ولو رمى النداء.
  Future<void> togglePrayerCountdownNotification(bool value) async {
    state.prayerCountdownEnabled.value = value;
    state.box.write(PRAYER_COUNTDOWN_NOTIFICATION_ENABLED, value);
    try {
      await PrayerCountdownNotificationService.instance.setEnabled(value);
    } finally {
      update(['init_athan']);
    }
  }
}
