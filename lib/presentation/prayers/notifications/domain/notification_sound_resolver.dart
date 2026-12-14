import '../../../../core/services/prayer_reminder_sound.dart';
import 'selected_adhan_sound.dart';

/// الصوت المختار لإشعار واحد على كل منصة.
class ResolvedNotificationSound {
  const ResolvedNotificationSound({
    required this.androidChannelId,
    required this.androidChannelName,
    required this.androidPlaySound,
    required this.androidSoundResource,
    required this.androidFullScreenIntent,
    required this.iosSound,
    required this.macOSSound,
  });

  final String androidChannelId;
  final String androidChannelName;
  final bool androidPlaySound;

  /// اسم المورد الخام لصوت أندرويد؛ null حين يكون الإشعار صامتًا.
  final String? androidSoundResource;

  /// شاشة كاملة لإشعار الأذان فقط.
  final bool androidFullScreenIntent;

  /// اسم ملف الصوت على iOS بالامتداد؛ null للصامت.
  final String? iosSound;

  /// اسم الصوت على macOS بلا امتداد؛ null للصامت.
  final String? macOSSound;
}

/// يختار صوت الإشعار وقناته من نوع الصوت والحمولة واختيار المقرئ. منطق
/// نقيّ بلا منصة ولا تخزين، يشترك فيه `LocalNotificationsService` وباني الخطة.
class NotificationSoundResolver {
  const NotificationSoundResolver();

  // ─── قنوات Android ───
  static const String bellChannelId = 'prayers_bell';
  static const String silentChannelId = 'prayers_silent';
  static const String bellChannelName = 'تنبيهات التطبيق';
  static const String silentChannelName = 'إشعارات صامتة';

  /// صوت الجرس المدمج (مورد أندرويد الخام، وملف داروين).
  static const String bellResource = 'notification';
  static const String bellDarwinFile = 'notification.aiff';

  /// مقطع الأذان المدمج في حزمة iOS، يُستعمل حين لا يوجد مقطع محمّل.
  static const String bundledAdhanDarwinFile = 'aqsa_athan.aiff';

  /// مقاطع المقرئين المدمجة في حزمة macOS بترتيب فهرس الكتالوج (0-5).
  static const List<String> bundledMacReciters = [
    'aqsa',
    'saqqaf',
    'sarihi',
    'baset',
    'qatami',
    'salah',
  ];

  /// اسم ملف مقطع المقرئ المدمج في حزمة macOS لصوت إشعار الأذان — macOS 26
  /// لا يقرأ أصوات الإشعارات إلا من Resources للحزمة فمقاطع المقرئين
  /// مضمّنة وقت البناء. الفهرس وفق ترتيب الكتالوج؛ عند غيابه يُشتق من
  /// المسار المخزّن، وإلا يُرجع للأقصى.
  static String macBundledReciterSoundFile({
    String? selectedIndex,
    String? legacyPathIndex,
    String? storedPath,
  }) {
    final idx = int.tryParse(selectedIndex ?? legacyPathIndex ?? '');
    String reciter;
    if (idx != null && idx >= 0 && idx < bundledMacReciters.length) {
      reciter = bundledMacReciters[idx];
    } else {
      final path = storedPath ?? '';
      reciter = bundledMacReciters.firstWhere(
        (r) => path.contains(r),
        orElse: () => 'aqsa',
      );
    }
    return '${reciter}_athan.aiff';
  }

  /// اسم صوت الأذان لإشعارات Darwin:
  /// - مقطع محمّل (≤30ث) من Library/Sounds إن وُجد، وإلا الصوت المدمج
  ///   aqsa_athan (الحزمة الافتراضية لا تضم غيره لغير المحمّل).
  /// - macOS يحل الأسماء بلا امتداد (سلوك NSSound) بينما iOS بالامتداد،
  ///   فتُجرَّد امتدادات الصوت المعروفة على macOS فقط.
  static String resolveDarwinAdhanSoundName({
    required bool isMacOS,
    String? downloadedSegmentName,
  }) {
    if (downloadedSegmentName != null) {
      return stripDarwinSoundExtension(downloadedSegmentName, isMacOS: isMacOS);
    }
    return stripDarwinSoundExtension(bundledAdhanDarwinFile, isMacOS: isMacOS);
  }

  /// تجريد امتداد ملف الصوت على macOS فقط؛ iOS تُمرر الاسم كما هو.
  static String stripDarwinSoundExtension(
    String fileName, {
    required bool isMacOS,
  }) {
    if (!isMacOS) return fileName;
    return fileName.replaceFirst(RegExp(r'\.(aiff|aif|caf|wav)$'), '');
  }

  /// يختار الصوت لنوع [soundType] (sound أو bell أو silent أو nothing).
  ///
  /// [isMacOS] يحدد مصدر صوت الأذان على داروين: على macOS مقطع المقرئ المدمج
  /// في الحزمة، وعلى غيره المقطع المحمّل أو المدمج. [adhanSound] لا يُقرأ إلا
  /// لنوع sound.
  ResolvedNotificationSound resolve({
    required String? soundType,
    required Map<String, String?> payload,
    required bool isMacOS,
    SelectedAdhanSound? adhanSound,
  }) {
    final reminderSound = PrayerReminderSound.fromPayload(
      payload,
      soundType: soundType,
    );
    final isAdhan = soundType == 'sound';
    final isSilent = soundType == 'nothing' || soundType == 'silent';

    // Android: إشعار الأذان صامت (heads-up) لأن خدمة التشغيل الأمامية
    // (AdhanPlaybackService) هي مصدر الصوت الفعلي عند وقت الصلاة.
    final muteAndroidNotification = isSilent || isAdhan;
    final String? androidSound = soundType == 'bell'
        ? reminderSound?.resourceName ?? bellResource
        : null;

    // Darwin: macOS = مقطع المقرئ المختار المدمج في الحزمة (Resources هو
    // موضع البحث الوحيد نظامياً — مثبت بفحص systemsoundserverd، ولا مسار
    // قابل للكتابة يبحث فيه)؛ التنزيل على الماك يخدم الأذان الكامل داخل
    // التطبيق فقط. iOS = المقطع المحمّل من Library/Sounds أو المدمج.
    final String? darwinSoundFile;
    switch (soundType) {
      case 'sound':
        darwinSoundFile = isMacOS
            ? stripDarwinSoundExtension(
                macBundledReciterSoundFile(
                  selectedIndex: adhanSound?.selectedIndex,
                  legacyPathIndex: adhanSound?.legacyPathIndex,
                  storedPath: adhanSound?.storedPath,
                ),
                isMacOS: true,
              )
            : resolveDarwinAdhanSoundName(
                isMacOS: false,
                downloadedSegmentName: adhanSound?.downloadedSegmentName,
              );
      case 'bell':
        darwinSoundFile = bellDarwinFile;
      default:
        darwinSoundFile = null;
    }

    return ResolvedNotificationSound(
      androidChannelId:
          reminderSound?.androidChannelId ??
          (soundType == 'bell' ? bellChannelId : silentChannelId),
      androidChannelName:
          reminderSound?.androidChannelName ??
          (soundType == 'bell' ? bellChannelName : silentChannelName),
      androidPlaySound: !muteAndroidNotification,
      androidSoundResource: muteAndroidNotification ? null : androidSound,
      androidFullScreenIntent: isAdhan,
      iosSound: reminderSound?.iosFileName ?? darwinSoundFile,
      macOSSound:
          reminderSound?.resourceName ??
          (darwinSoundFile == null
              ? null
              : stripDarwinSoundExtension(darwinSoundFile, isMacOS: true)),
    );
  }
}
