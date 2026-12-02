part of '../../prayers.dart';

/// منطق «التشغيل في شريط القوائم» على macOS 13+: التفعيل والتخزين، تلميح الأيقونة،
/// وتمرير بيانات لوحة شريط القوائم إلى محركها الثاني (نافذة مستقلة) عبر Swift.
/// خارج macOS لا يفعل شيئًا. القرارات النقية في [MacOSSchedulePolicy] و
/// [RefillTickPolicy]، والجسر مع Swift في [MacOSMenuBarService].
class MenuBarController extends GetxController {
  static MenuBarController get instance => Get.find<MenuBarController>();

  final MacOSMenuBarService _service = MacOSMenuBarService.instance;

  final enabled = false.obs;
  final supported = false.obs;

  /// حالة «التشغيل مع تسجيل الدخول» كما يراها النظام:
  /// enabled | requiresApproval | disabled | notFound | unsupported.
  final loginItemStatus = 'unsupported'.obs;

  DashboardData? _today;
  bool _mainWindowShown = true;
  bool _panelVisible = false;
  bool _panelLoading = false;
  bool _adhanPlaying = false;
  Timer? _panelTimer;
  Timer? _tooltipTimer;
  StreamSubscription<PlayerState>? _adhanSubscription;
  int _panelTicks = 0;

  /// هل النافذة الكاملة ظاهرة؟ يُستأذن قبل فتح شيتات داخل التطبيق.
  bool get isMainWindowShown => _mainWindowShown;

  static const _rtlLanguages = {'ar', 'ku', 'ur', 'fa'};

  @override
  void onInit() {
    super.onInit();
    if (!Platform.isMacOS) return;
    _service.onEvent = _onNativeEvent;
    _service.attach();
    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
    supported.value = await _service.isSupported();
    if (isClosed) return;
    // الافتراضي مفعّل على 13+ (قرار المستخدم): يُكتب صراحةً في أول تشغيل.
    // على 13- لا يُكتب شيء، فلو رُقي النظام لاحقًا أخذ الافتراضي لا قيمة قديمة.
    final stored = GetStorage().read<bool?>(MACOS_MENU_BAR_ENABLED);
    await setEnabled(stored ?? supported.value, persist: supported.value);
  }

  /// يفعّل الوضع أو يوقفه: يكتب الاختيار، ثم يركّب/يزيل أيقونة الشريط وتسجيل
  /// الدخول (Swift)، ثم يحدّث القائمة والتلميح وحالة تسجيل الدخول.
  Future<void> setEnabled(bool value, {bool persist = true}) async {
    enabled.value = value;
    if (persist) await GetStorage().write(MACOS_MENU_BAR_ENABLED, value);
    if (!supported.value) return;
    await _service.setEnabled(value);
    if (value) {
      await _service.setContextMenu(
        openLabel: 'openAqim'.tr,
        settingsLabel: 'prayerSetting'.tr,
        quitLabel: 'quitAqim'.tr,
      );
      await refreshTooltip();
    } else {
      _stopPanelUpdates();
      _tooltipTimer?.cancel();
    }
    if (isClosed) return;
    loginItemStatus.value = await _service.loginItemStatus();
  }

  /// «الإعدادات» من اللوحة أو القائمة: النافذة الكاملة ثم شيت إعدادات الصلاة،
  /// وفيه مفتاح الشريط نفسه.
  Future<void> openPrayerSettings() async {
    await _service.showMainWindow();
    // ننتظر حتى تُعلَم النافذة الكاملة ظاهرة ويُرسم إطار قبل فتح الشيت فوقه.
    for (var i = 0; i < 30 && !_mainWindowShown; i++) {
      await WidgetsBinding.instance.endOfFrame;
    }
    await WidgetsBinding.instance.endOfFrame;
    // السياق يُقرأ بعد الانتظار لا قبله.
    unawaited(
      Get.context?.customFamilyBottomSheet(
            textTitle: 'prayerSetting',
            containerColor: Get.theme.colorScheme.primaryContainer,
            child: const PrayerSettings(),
          ) ??
          Future<void>.value(),
    );
  }

  /// تلميح الأيقونة: الصلاة القادمة ووقتها، ويُحدَّث عند حلولها. نص فارغ (بلا
  /// بيانات) يعيد Swift إلى اسم التطبيق.
  Future<void> refreshTooltip() async {
    _tooltipTimer?.cancel();
    if (!enabled.value) return;
    final data = await _loadToday();
    if (isClosed || !enabled.value) return;
    final now = DateTime.now();
    final countdown = data == null
        ? null
        : PreparePrayerDashboard.countdown(data.liveTimes, now);
    if (countdown == null) {
      await _service.setTooltip('');
      return;
    }
    await _service.setTooltip(
      '${countdown.next.name.tr} • '
      '${const DashboardPresenter().formatDate(countdown.next.at, 'h:mm a')}',
    );
    // تحديث عند حلول الصلاة القادمة. المؤقت يتوقف والماك نائم فيستكمله didWake.
    _tooltipTimer = Timer(
      countdown.next.at.difference(now) + const Duration(seconds: 2),
      () => unawaited(refreshTooltip()),
    );
  }

  Future<DashboardData?> _loadToday() async =>
      Get.isRegistered<DashboardController>()
      ? Get.find<DashboardController>().loadToday()
      : null;

  Future<void> _onNativeEvent(String event, String? payload) async {
    switch (event) {
      case 'didWake':
        // المؤقتات تتوقف والماك نائم: فحص فوري للنافذة والمنطقة الزمنية والتلميح.
        unawaited(
          AdhanController.instance.refillTicker?.checkNow() ??
              Future<void>.value(),
        );
        unawaited(refreshTooltip());
      case 'surfaceChanged':
        _mainWindowShown = payload == 'main';
        if (_mainWindowShown) {
          // شيت مناسبة اليوم أُجِّل لأن النافذة كانت مخفية: يُعرض الآن.
          if (Get.isRegistered<EventController>()) {
            unawaited(EventController.instance.showPendingGreeting());
          }
          unawaited(refreshTooltip());
        }
      case 'panelShown':
        // اللوحة (محرك ثانٍ) فُتحت: ثيمها ثم لقطات محدَّثة كل ثانية.
        unawaited(_startPanelUpdates());
      case 'panelHidden':
        _stopPanelUpdates();
      case 'menuAction':
        switch (payload) {
          case 'settings':
            await openPrayerSettings();
          case 'stopAdhan':
            // المسار الموحّد للإيقاف: يعمل على macOS خلاف تجاوزات أندرويد.
            await InAppAdhanSession.instance.handleNativeStopRequest();
          default:
            await _service.showMainWindow();
        }
    }
  }

  // MARK: - Panel feed (to the second engine via Swift)

  Future<void> _startPanelUpdates() async {
    _panelVisible = true;
    await _pushPanelTheme();
    if (!_panelVisible) return;
    _cancelPanelTimers();
    final player = PrayersNotificationsCtrl.instance.state.adhanPlayer;
    _adhanPlaying = player.playing;
    _adhanSubscription = player.playerStateStream.listen((state) {
      if (state.playing == _adhanPlaying) return;
      _adhanPlaying = state.playing;
      _pushPanel();
    });
    _panelTicks = 0;
    await _reloadPanel();
    if (!_panelVisible) return;
    _pushPanel();
    _panelTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      unawaited(_onPanelTick());
    });
  }

  void _cancelPanelTimers() {
    _panelTimer?.cancel();
    _panelTimer = null;
    _adhanSubscription?.cancel();
    _adhanSubscription = null;
  }

  void _stopPanelUpdates() {
    _panelVisible = false;
    _cancelPanelTimers();
  }

  /// كل ثانية: العدّ التنازلي؛ وكل دقيقة إعادة تحميل تتبع تغيّر اليوم والمنطقة.
  Future<void> _onPanelTick() async {
    if (_today == null) {
      await _reloadPanel();
    } else if (++_panelTicks % 60 == 0) {
      await _reloadPanel();
    }
    if (_panelVisible) _pushPanel();
  }

  Future<void> _reloadPanel() async {
    _panelLoading = true;
    final data = await _loadToday();
    if (isClosed) return;
    _panelLoading = false;
    _today = data;
  }

  /// لقطة اللوحة: نصوص جاهزة (مترجمة ومنسّقة) لا تحتاج محرك اللوحة شيئًا بعدها.
  void _pushPanel() {
    unawaited(
      _service.updatePanel(
        buildMenuBarPanelData(
          today: _today,
          loading: _panelLoading,
          adhanPlaying: _adhanPlaying,
          scheduledUntilIso:
              PrayersNotificationsCtrl.instance.state.scheduledUntilIso.value,
        ).toMap(),
      ),
    );
  }

  Future<void> _pushPanelTheme() async {
    await _service.updatePanelTheme(
      MenuBarPanelTheme.fromThemeData(
        Get.theme,
        isRtl: _rtlLanguages.contains(Get.locale?.languageCode),
      ).toMap(),
    );
  }

  @override
  void onClose() {
    _stopPanelUpdates();
    _tooltipTimer?.cancel();
    super.onClose();
  }
}

/// يبني لقطة اللوحة من بيانات اليوم: نصوص التطبيق نفسها (المقدِّم والترجمة)
/// جاهزة للإرسال إلى محرك اللوحة. خالص عدا قراءة الترجمة.
MenuBarPanelData buildMenuBarPanelData({
  required DashboardData? today,
  required bool loading,
  required bool adhanPlaying,
  required String scheduledUntilIso,
  DateTime? now,
}) {
  const presenter = DashboardPresenter();
  final coverage = presenter.coverageLine(scheduledUntilIso);
  final coverageUntil = presenter.coverageUntilLabel(scheduledUntilIso);
  final coverageActive =
      AdhanWindowPolicy.parseScheduledUntil(
        scheduledUntilIso.isEmpty ? null : scheduledUntilIso,
      ) !=
      null;
  final data = today;
  if (data == null) {
    return MenuBarPanelData.empty(
      nextTitle: 'nextPrayer'.tr,
      coverageLine: coverage,
      coverageUntil: coverageUntil,
      coverageActive: coverageActive,
      notificationsLabel: 'notificationsSection'.tr,
      locationNeeded: 'menuBarLocationNeeded'.tr,
      openLabel: 'openAqim'.tr,
      settingsLabel: 'settings'.tr,
      stopLabel: 'stopAdhan'.tr,
      adhanPlaying: adhanPlaying,
      loading: loading,
    );
  }
  final moment = now ?? DateTime.now();
  final view = presenter.present(data, moment);
  // العدّ يمتد إلى فجر الغد (liveTimes)؛ والقادمة هنا اسمها ووقتها للبطاقة الرئيسية.
  final countdown = PreparePrayerDashboard.countdown(data.liveTimes, moment);
  final next =
      countdown?.next ?? PreparePrayerDashboard.nextPrayer(data.times, moment);
  // ترتيب القادمة في صف مواقيت اليوم يُطابق بالوقت لا بالاسم (فجر الغد ليس منه).
  final nextIndex = next == null
      ? -1
      : view.prayers.indexWhere((p) => p.legacy['dateTime'] == next.at);
  final progress = PreparePrayerDashboard.sameDay(data.date, moment)
      ? PreparePrayerDashboard.dayProgress(data.times, moment)
      : 0.0;
  return MenuBarPanelData(
    weekday: view.weekday,
    gregorianDate: view.gregorianDate,
    hijriDay: view.hijriDay,
    hijriMonth: view.hijriMonth,
    hijriYear: view.hijriYear,
    prayers: [
      for (final prayer in view.prayers)
        MenuBarPanelPrayer(prayer.name, prayer.time),
    ],
    nextIndex: nextIndex,
    nextTitle: 'nextPrayer'.tr,
    nextName: next?.name.tr ?? '',
    nextTime: next == null ? '' : presenter.time(next.at),
    remaining: countdown != null
        ? presenter.countdownClock(countdown.remaining)
        : next == null
        ? ''
        : presenter.countdownClock(next.at.difference(moment)),
    dayProgressText: '${presenter.number((progress * 100).round())}%',
    coverageLine: coverage,
    coverageUntil: coverageUntil,
    coverageActive: coverageActive,
    locationNeeded: 'menuBarLocationNeeded'.tr,
    timeLeftLabel: 'timeLeft'.tr,
    todayLabel: 'menuBarToday'.tr,
    dayProgressLabel: 'menuBarDayProgress'.tr,
    notificationsLabel: 'notificationsSection'.tr,
    timesLabel: 'prayerTimesTitle'.tr,
    openLabel: 'openAqim'.tr,
    settingsLabel: 'settings'.tr,
    stopLabel: 'stopAdhan'.tr,
    adhanPlaying: adhanPlaying,
    loading: loading,
  );
}
