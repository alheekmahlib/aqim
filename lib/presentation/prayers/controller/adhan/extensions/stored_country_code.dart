part of '../../../prayers.dart';

/// رمز الدولة المخزَّن: تعلّمه من الاسم بلا شبكة، وترحيله غير الحاجب للمواقع
/// التي حُفظت قبل معرفة الرمز (اسمها بلغة التطبيق أو 'غير معروف'، فلا يطابق
/// شيئًا بالاسم).
extension AdhanStoredCountryCode on AdhanController {
  /// يعلّم رمز الدولة المخزَّن من اسمها دون شبكة: إن كان الرمز غائبًا واسم
  /// الدولة ([countryName] كما خُزِّن) له مدخل في المستودع برمز، كُتب رمزه في
  /// الموقع المخزَّن. ويُستدعى في الوضع التلقائي قبل قراءة افتراضات الحساب:
  /// قارئها متزامن ولا يقبل اسمًا، فيُكتب الرمز أولًا فيلحق الموقع القديم به.
  Future<void> learnStoredCountryCode(String countryName) async {
    if (PrayerCacheManager.getStoredCountryCode().isNotEmpty) return;
    final defaults = await CountryDefaultsRepository.lookup(name: countryName);
    final code = defaults?.code ?? '';
    if (code.isNotEmpty) Location.instance.updateCountryCode(code);
  }

  /// ترحيل غير حاجب لرمز الدولة: ترميزٌ عكسي واحد للإحداثيات المخزَّنة، فإن
  /// عاد برمز — ولم يتغيّر المكان المخزَّن أثناء الطلب — كُتب في الموقع
  /// المخزَّن، وأُعيد بناء المواقيت (من الموقع الحي إن كان الموقع نشطًا، وإلا
  /// من المخزَّن)، ثم أُعيدت جدولة الإشعارات. لا يُنفَّذ دون اتصال (القرار 5)،
  /// ولا إن كان الرمز معروفًا أو لا موقع مخزَّن. ولا تنفيذَين متزامنين: إن كان
  /// ترحيل جارٍ فالنداء ينتظر المستقبل الجاري نفسه ولا يعود قبله — ففحص
  /// الصلاحية الذي يليه يرى النتيجة. ولا يرمي أبدًا.
  Future<void> resolveStoredCountryCodeInBackground() async {
    // فحص العلم أول عبارة: ConnectionController.instance يرمي StateError بلا
    // خدمة اتصال مسجَّلة، وكثير من اختبارات المخزَّن القائمة لا تسجّلها.
    if (!AdhanController.enableBackgroundCountryCodeMigration) return;
    try {
      if (PrayerCacheManager.getStoredCountryCode().isNotEmpty) return;
      final stored = PrayerCacheManager.getStoredLocation();
      if (stored == null) return;
      if (!ConnectionController.instance.isOnline) return;

      // ترحيل جارٍ: يُنتظر هو نفسه، لا يُبدأ آخر ولا يُعود فورًا.
      final inFlight = _resolvingCountryCode;
      if (inFlight != null) {
        await inFlight;
        return;
      }
      final migration = _migrateStoredCountryCode(stored);
      _resolvingCountryCode = migration;
      try {
        await migration;
      } finally {
        _resolvingCountryCode = null;
      }
    } catch (e) {
      log(
        'Country code migration failed: $e',
        name: 'AdhanController',
        stackTrace: StackTrace.current,
      );
    }
  }

  /// جسم الترحيل لموقع مخزَّن [stored]. لا يرمي أبدًا، فيصلح مستقبلُه للانتظار
  /// المشترك.
  Future<void> _migrateStoredCountryCode(LatLng stored) async {
    try {
      // اللغة الافتراضية (en): مفتاح الكاش نفسه الذي يكتبه الترميز العكسي
      // في مسار الموقع التلقائي.
      final address = await NominatimReverseGeocodingService.instance.reverse(
        latitude: stored.latitude,
        longitude: stored.longitude,
      );

      // حارس الاستجابة المتأخرة: طُلب المكان القديم، فإن كان المخزَّن قد تغيّر
      // أثناء الطلب فالجواب لا يخصّ المكان الحالي — يُتجاهل ولا يُكتب فوق
      // رمز مكان جديد.
      final current = PrayerCacheManager.getStoredLocation();
      if (current == null ||
          current.latitude != stored.latitude ||
          current.longitude != stored.longitude) {
        log(
          'Country code migration ignored: stored location changed during the request',
          name: 'AdhanController',
        );
        return;
      }

      if (address.countryCode.isEmpty) return;
      Location.instance.updateCountryCode(address.countryCode);
      if (GeneralController.instance.state.activeLocation.value) {
        await initializeStoredAdhan(forceUpdate: true);
      } else {
        await _recomputeFromStored();
      }
      // الكاش المعاد بناؤه يبدو صالحًا، فلا يمرّ مسار الخلفية بالجدولة: وإلا
      // بقيت إشعارات العصر بطريقة قديمة.
      await PrayersNotificationsCtrl.instance.reschedulePrayers();
    } catch (e) {
      log(
        'Country code migration failed: $e',
        name: 'AdhanController',
        stackTrace: StackTrace.current,
      );
    }
  }
}
