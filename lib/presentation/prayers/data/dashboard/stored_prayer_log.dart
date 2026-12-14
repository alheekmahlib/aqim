part of '../../prayers.dart';

class StoredPrayerLog implements PrayerLogRepository {
  StoredPrayerLog(this.storage);
  final GetStorage storage;
  static const storageKey = 'prayer_log_v1';

  @override
  PrayerLog load() => decode(storage.read(storageKey));

  static PrayerLog decode(Object? raw) {
    if (raw is! Map || raw['version'] != 1 || raw['days'] is! Map) {
      return PrayerLog();
    }
    return PrayerLog({
      for (final entry in (raw['days'] as Map).entries)
        if (entry.key is String && entry.value is int)
          entry.key as String: entry.value as int,
    });
  }

  @override
  Future<void> save(PrayerLog log) =>
      storage.write(storageKey, {'version': 1, 'days': log.days});
}
