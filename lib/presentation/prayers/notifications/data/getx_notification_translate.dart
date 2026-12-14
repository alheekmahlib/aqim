import 'package:get/get.dart';

/// مترجم النصوص للباني بترجمات GetX الحالية (المفاتيح نفسها المستعملة في
/// الجدولة القائمة).
String getxNotificationTranslate(String key, [Map<String, String>? params]) =>
    params == null ? key.tr : key.trParams(params);
