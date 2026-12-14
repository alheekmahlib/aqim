import 'package:get_storage/get_storage.dart';

import '../domain/notification_plan_applier.dart';

/// [NotificationSyncStore] فوق GetStorage.
class GetStorageSyncStore implements NotificationSyncStore {
  GetStorageSyncStore([GetStorage? box]) : _box = box ?? GetStorage();

  final GetStorage _box;

  @override
  T? read<T>(String key) {
    final value = _box.read<Object?>(key);
    return value is T ? value : null;
  }

  @override
  Future<void> write(String key, Object? value) =>
      value == null ? _box.remove(key) : _box.write(key, value);
}
