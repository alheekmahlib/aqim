part of '../../prayers.dart';

class PrayerLogController extends GetxController {
  PrayerLogController(this.repository);
  final PrayerLogRepository repository;
  final log = PrayerLog().obs;
  final saveFailed = false.obs;
  Future<void> _writes = Future.value();

  @override
  void onInit() {
    super.onInit();
    log.value = repository.load();
  }

  Future<void> toggle(DateTime day, int prayer) {
    final next = log.value.toggle(day, prayer);
    log.value = next;
    // Serialize disk writes so rapid taps cannot restore an older log.
    _writes = _writes.then((_) async {
      try {
        await repository.save(next);
        if (!isClosed) saveFailed.value = false;
      } catch (_) {
        if (!isClosed) saveFailed.value = true;
      }
    });
    return _writes;
  }
}
