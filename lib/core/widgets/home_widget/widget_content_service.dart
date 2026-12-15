import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:home_widget/home_widget.dart';

import '../../utils/constants/string_constants.dart';

/// مقاسات الودجت التي يُختار محتواها من التطبيق.
enum WidgetSize {
  small(capacity: 2),
  medium(capacity: 4),
  large(capacity: 6);

  const WidgetSize({required this.capacity});

  /// مجموع أوزان العناصر الثانوية المسموح به، حتى لا تُقَصّ أو تتزاحم.
  final int capacity;

  String get labelKey => 'widgetSize_$name';
}

/// العنصر البارز. القيم عقد مع `WidgetMainElement` في WidgetContent.swift.
enum WidgetMainElement {
  next,
  countdown,
  hijri;

  String get labelKey => 'widgetMain_$name';
}

/// العناصر الثانوية. القيم عقد مع `WidgetItem` في WidgetContent.swift.
enum WidgetItem {
  countdown,
  progress,
  hijri,
  date,
  sunrise,
  midnight,
  lastThird,
  iqama,
  city,
  prayers;

  String get labelKey => 'widgetItem_$name';

  /// صف الصلوات الخمس يأخذ مساحة سطرين.
  int get weight => this == prayers ? 2 : 1;

  bool availableIn(WidgetSize size, WidgetMainElement main) {
    if (this == prayers && size == WidgetSize.small) return false;
    if (this == countdown && main == WidgetMainElement.countdown) return false;
    if (this == hijri && main == WidgetMainElement.hijri) return false;
    return true;
  }
}

class WidgetLayout {
  const WidgetLayout({required this.main, required this.items});

  final WidgetMainElement main;
  final List<WidgetItem> items;

  int get usedWeight => items.fold(0, (sum, item) => sum + item.weight);

  /// تطابق `WidgetLayout.fallback` في WidgetContent.swift.
  static WidgetLayout fallback(WidgetSize size) {
    switch (size) {
      case WidgetSize.small:
        return const WidgetLayout(
          main: WidgetMainElement.next,
          items: [WidgetItem.countdown, WidgetItem.progress],
        );
      case WidgetSize.medium:
        return const WidgetLayout(
          main: WidgetMainElement.next,
          items: [
            WidgetItem.countdown,
            WidgetItem.progress,
            WidgetItem.prayers,
          ],
        );
      case WidgetSize.large:
        return const WidgetLayout(
          main: WidgetMainElement.next,
          items: [
            WidgetItem.countdown,
            WidgetItem.progress,
            WidgetItem.hijri,
            WidgetItem.prayers,
            WidgetItem.lastThird,
          ],
        );
    }
  }

  /// "next:countdown,progress"
  String encode() => '${main.name}:${items.map((i) => i.name).join(',')}';

  static WidgetLayout decode(String? raw, WidgetSize size) {
    if (raw == null || raw.isEmpty) return fallback(size);
    final parts = raw.split(':');
    final main = WidgetMainElement.values.firstWhereOrNull(
      (m) => m.name == parts.first,
    );
    if (main == null) return fallback(size);
    final items = <WidgetItem>[];
    var weight = 0;
    if (parts.length > 1 && parts[1].isNotEmpty) {
      for (final name in parts[1].split(',')) {
        final item = WidgetItem.values.firstWhereOrNull((i) => i.name == name);
        if (item == null ||
            items.contains(item) ||
            !item.availableIn(size, main) ||
            weight + item.weight > size.capacity) {
          continue;
        }
        items.add(item);
        weight += item.weight;
      }
    }
    return WidgetLayout(main: main, items: items);
  }

  WidgetLayout copyWith({WidgetMainElement? main, List<WidgetItem>? items}) =>
      WidgetLayout(main: main ?? this.main, items: items ?? this.items);
}

/// يحفظ محتوى نمط «مخصّص» لكل مقاس ويكتبه في App Group لودجت iOS، مع البيانات
/// التي لا تصل إليها الودجت من مفاتيح الصلاة: المدينة وإزاحات الإقامة.
class WidgetContentService {
  WidgetContentService._();

  static final GetStorage _box = GetStorage();
  static Future<void> _pending = Future.value();

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static String _storageKey(WidgetSize size) =>
      'WIDGET_LAYOUT_${size.name.toUpperCase()}';

  static String _groupKey(WidgetSize size) => 'widgetLayout_${size.name}';

  static WidgetLayout layout(WidgetSize size) =>
      WidgetLayout.decode(_box.read<String>(_storageKey(size)), size);

  static Future<void> setLayout(WidgetSize size, WidgetLayout layout) async {
    await _box.write(_storageKey(size), layout.encode());
    await sync();
  }

  static Future<void> reset(WidgetSize size) async {
    await _box.remove(_storageKey(size));
    await sync();
  }

  /// [city] اسم المدينة، و[iqamaOffsets] بالدقائق للفجر والظهر والعصر والمغرب والعشاء.
  /// إن لم تُمرَّر بقيت القيم المكتوبة سابقاً.
  static Future<void> sync({String? city, List<int>? iqamaOffsets}) {
    if (!isSupported) return Future.value();
    return _pending = _pending.then(
      (_) => _write(city: city, iqamaOffsets: iqamaOffsets),
    );
  }

  static Future<void> _write({String? city, List<int>? iqamaOffsets}) async {
    final values = <String, String>{
      for (final size in WidgetSize.values)
        _groupKey(size): layout(size).encode(),
      'widgetIqamaLabel': 'iqama'.tr,
      if (city != null) 'widgetCity': city,
      if (iqamaOffsets != null && iqamaOffsets.length == 5)
        'widgetIqamaOffsets': iqamaOffsets.join(','),
    };
    try {
      await HomeWidget.setAppGroupId(StringConstants.groupId);
      var changed = false;
      for (final entry in values.entries) {
        final current = await HomeWidget.getWidgetData<String>(entry.key);
        if (current == entry.value) continue;
        await HomeWidget.saveWidgetData<String>(entry.key, entry.value);
        changed = true;
      }
      if (changed) {
        await HomeWidget.updateWidget(
          iOSName: StringConstants.iosPrayersWidget,
        );
      }
    } catch (e) {
      log('Widget content sync failed: $e', name: 'WidgetContent');
    }
  }
}
