import 'dart:convert';
import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:home_widget/home_widget.dart';

import '../../../presentation/prayers/domain/prayer_log.dart';
import '../../../presentation/prayers/prayers.dart';
import '../../utils/constants/string_constants.dart';
import 'prayer_widget_reload.dart';

/// يزامن سجلّ الصلوات مع ودجت «سجلّ الصلوات»، وهي تعدّله بلمسة دون فتح التطبيق.
///
/// عقد مع `PrayerLogStore` في PrayerLogStore.swift و`PrayerLogStore` في PrayerLogData.kt على أندرويد:
/// `{"v":1,"days":{"2026-12-14":3},"stamps":{"2026-12-14":<ms>},"streak":{"until":"2026-12-13","days":3}}`.
/// لكل يوم ختم بوقت آخر تعديل؛ والدمج يأخذ الأحدث في كل يوم وحده.
/// `prayer_log_v1` يبقى مصدر السجلّ كاملاً بصيغته، وهذا المفتاح نافذة على آخر أيامه.
class PrayerLogWidgetService {
  PrayerLogWidgetService._();

  static const key = 'widgetPrayerLog';
  static const stringsKey = 'widgetPrayerLogStrings';

  /// أختام تعديلات التطبيق، بجانب `prayer_log_v1` لا داخله.
  static const _stampsKey = 'prayer_log_stamps_v1';

  /// الأيام التي تراها الودجت: اليوم والأسبوع قبله.
  static const window = 8;

  static const _stringKeys = [
    'dashboardPanel_prayer_log',
    'dashboardPrayed',
    'dashboardNotYet',
    'dashboardPrayerNow',
    'dashboardNotLogged',
    'dashboardThisWeek',
    'widgetLogShort',
    'widgetLogCount',
    'widgetLogPrayedButton',
    'widgetLogComplete',
    'widgetLogNext',
    'widgetLogStreak',
    'widgetLogStreakShort',
  ];

  static Future<void> _queue = Future.value();

  /// يسجّل أن التطبيق عدّل [day] الآن، ليفوز تعديله في الدمج.
  static Future<void> stamp(DateTime day, {DateTime? now}) async {
    final storage = GetStorage();
    final stamps = _readStamps(storage);
    stamps[PrayerLog.key(day)] = (now ?? DateTime.now()).millisecondsSinceEpoch;
    await storage.write(_stampsKey, _pruned(stamps, now ?? DateTime.now()));
  }

  /// يدمج ما سجّلته الودجت، ثم يكتب لها آخر الأيام ونصوصها. المزامنات متتالية لا متزامنة.
  static Future<void> sync({bool reload = false}) {
    if (!prayerWidgetsSupported) return Future.value();
    return _queue = _queue.then((_) => _sync(reload: reload));
  }

  static Future<void> _sync({required bool reload}) async {
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await HomeWidget.setAppGroupId(StringConstants.groupId);
      }
      final storage = GetStorage();
      final repository = StoredPrayerLog(storage);
      final now = DateTime.now();
      var local = repository.load();
      final stamps = _readStamps(storage);

      final shared = _decode(await HomeWidget.getWidgetData<String>(key));
      var merged = false;
      for (final entry in shared.stamps.entries) {
        if (entry.value <= (stamps[entry.key] ?? 0)) continue;
        final day = DateTime.tryParse(entry.key);
        if (day == null) continue;
        local = _withMask(local, entry.key, shared.days[entry.key] ?? 0);
        stamps[entry.key] = entry.value;
        merged = true;
      }
      if (merged) {
        await repository.save(local);
        await storage.write(_stampsKey, _pruned(stamps, now));
        if (Get.isRegistered<PrayerLogController>()) {
          Get.find<PrayerLogController>().log.value = local;
        }
      }

      await HomeWidget.saveWidgetData<String>(
        key,
        jsonEncode(_encode(local, stamps, now)),
      );
      final strings = <String, String>{
        for (final k in _stringKeys)
          // في الخلفية قد لا تُحمَّل الترجمات؛ فلا يُكتب المفتاح بدل نصّه.
          if (k.tr != k) k: k.tr,
      };
      if (strings.isNotEmpty) {
        await HomeWidget.saveWidgetData<String>(stringsKey, jsonEncode(strings));
      }
      if (reload || merged) await reloadPrayerWidgets();
    } catch (e) {
      log('Failed to sync prayer log widget: $e', name: 'PrayerLogWidget');
    }
  }

  static PrayerLog _withMask(PrayerLog log, String day, int mask) {
    final days = Map<String, int>.of(log.days);
    final value = mask & PrayerLog.fullMask;
    if (value == 0) {
      days.remove(day);
    } else {
      days[day] = value;
    }
    return PrayerLog(days);
  }

  static Map<String, Object> _encode(
    PrayerLog log,
    Map<String, int> stamps,
    DateTime now,
  ) {
    final days = <String, int>{};
    final windowStamps = <String, int>{};
    for (var i = 0; i < window; i++) {
      final day = DateTime(now.year, now.month, now.day - i);
      final k = PrayerLog.key(day);
      final mask = log.mask(day);
      if (mask != 0) days[k] = mask;
      if (stamps[k] != null) windowStamps[k] = stamps[k]!;
    }
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    return {
      'v': 1,
      'days': days,
      'stamps': windowStamps,
      'streak': {
        'until': PrayerLog.key(yesterday),
        // `streak` يتخطّى يوماً لم يكتمل، فيُحسب الأمس شرطاً.
        'days': log.isComplete(yesterday) ? log.streak(yesterday) : 0,
      },
    };
  }

  static ({Map<String, int> days, Map<String, int> stamps}) _decode(
    String? raw,
  ) {
    try {
      final json = raw == null ? null : jsonDecode(raw);
      if (json is! Map || json['v'] != 1) return (days: {}, stamps: {});
      Map<String, int> ints(Object? value) => {
        if (value is Map)
          for (final e in value.entries)
            if (e.key is String && e.value is num)
              e.key as String: (e.value as num).toInt(),
      };
      return (days: ints(json['days']), stamps: ints(json['stamps']));
    } catch (_) {
      return (days: {}, stamps: {});
    }
  }

  static Map<String, int> _readStamps(GetStorage storage) {
    final raw = storage.read(_stampsKey);
    if (raw is! Map) return {};
    return {
      for (final e in raw.entries)
        if (e.key is String && e.value is num)
          e.key as String: (e.value as num).toInt(),
    };
  }

  static Map<String, int> _pruned(Map<String, int> stamps, DateTime now) {
    final oldest = PrayerLog.key(
      DateTime(now.year, now.month, now.day - PrayerLog.keepDays),
    );
    return {
      for (final e in stamps.entries)
        if (e.key.compareTo(oldest) >= 0) e.key: e.value,
    };
  }
}
