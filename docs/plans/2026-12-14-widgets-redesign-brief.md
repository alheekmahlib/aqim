# موجز جلسة التصميم: إعادة تصميم الودجات وإضافة ودجات جديدة

> كُتب في 2026-12-14 في نهاية جلسة نقاش، ليبدأ منه جلسة تصميم مستقلة.
> اقرأ هذا الملف أولاً، ثم افحص الملفات المذكورة قبل أي تعديل.

## المطلوب

1. إعادة تصميم ودجات الشاشة الرئيسية الحالية (iOS WidgetKit وAndroid AppWidget) بمستوى احترافي.
2. إضافة ودجات جديدة.
3. إضافة خيارات تخصيص يختارها المستخدم للودجت.

الترتيب المتفق عليه:
1. مراجعة تصميمية للودجات الحالية: ما الذي يُصلح.
2. تصاميم مقترحة قبل أي كود (صفحة تعرض كل الأحجام)، يختار منها المستخدم ويعدّل.
3. الاتفاق على قائمة الودجات الجديدة.
4. التنفيذ على iOS أولاً ثم Android، مع التخصيص.

## الوضع الحالي في الكود

### iOS (`ios/prayer_widgetExtension/`, هدف النشر 17.6)
- `PrayerWidget.swift`: الودجت `prayer_widget` (kind = `prayerWidget`، **لا يُغيَّر أبداً**: تغييره يحذف الودجت من شاشات المستخدمين)
  بـ `AppIntentConfiguration`، والأحجام: systemSmall/Medium/Large وaccessoryRectangular/Circular/Inline.
- في الملف نفسه `prayer_widget_small_fajr` (kind = `prayerWidgetSmallFajr`) بتصميم الفجر، **لكنها غير مضافة**
  في `prayer_widgetExtensionBundle.swift`، فلا تظهر للمستخدم.
- `prayer_widgetExtensionBundle.swift`: يضم `prayer_widget()` و`PrayerLiveActivity()`.
- `AppIntent.swift`: `ConfigurationAppIntent` **ما زال قالب Xcode** بمعامل `Favorite Emoji` لا يفعل شيئاً،
  ويظهر للمستخدم عند «تعديل الأداة». يجب استبداله بخيارات حقيقية.
- بقية الملفات: `Provider.swift`، `PrayerWidgetEntry.swift`، `PrayerWidgetEntryView.swift`،
  `PrayerWidgetHelpers.swift`، `WidgetBackground.swift`، `CustomProgressViewStyle.swift`،
  `RefreshPrayerCountdownIntent.swift`، `PrayerLiveActivity.swift`.
- `prayer_widgetExtension.swift`: كود قديم معطّل بـ `#if false`، للمرجع فقط.

### Android
- `android/app/src/main/java/com/alheekmah/alheekmahLibrary/PrayerWidget.kt` (كبير) و`PrayerWidgetSmall.kt` (صغير).
- التسجيل في `AndroidManifest.xml` يستخدم `xml/prayer_widget_large_info.xml` و`xml/prayer_widget_small_info.xml`.
  الملف `xml/prayer_widget_info.xml` غير مستخدم على ما يبدو.
- التخطيطات في `res/layout/prayer_widget_layout*.xml`، والخلفيات والأيقونات في `res/drawable/bg_widget_*` و`ic_widget_sun.xml`.
- `previewImage` في كل الودجات أيقونة التطبيق، لا معاينة حقيقية.
- لا توجد شاشة إعداد (`android:configure`) ولا `widgetFeatures`، فلا تخصيص حالياً. `minSdk = 27`.

### Flutter (مصدر البيانات)
- الحزمة `home_widget: ^0.10.0`.
- `lib/core/widgets/home_widget/home_widget.dart` و`prayers_widget/prayers_widget_config.dart`:
  تكتب أوقات الصلاة في App Group (`StringConstants.groupId`) ومفتاح شهري
  `monthly_prayer_times_${year}_$month`، وهو **عقد مشترك** يقرؤه `PrayerWidget.kt` و`Provider.swift`، فلا يُكسر.
- يوجد أيضاً `lib/core/services/macos_widget_service.dart` لودجت macOS.

## خطة التخصيص المقترحة

- **من النظام:**
  - iOS: معاملات `@Parameter` في `ConfigurationAppIntent`، يقرؤها `Provider` من `configuration`. الإعداد خاص بكل نسخة.
  - Android: Activity إعداد عبر `android:configure` مع `android:widgetFeatures="reconfigurable|configuration_optional"`
    (Android 12+)، وحفظ الإعداد بمفتاح `appWidgetId`.
- **من داخل التطبيق:** صفحة إعدادات للمظهر العام مع معاينة حية، تحفظ عبر `HomeWidget.saveWidgetData` ثم `updateWidget`.

خيارات مرشحة: نمط العرض (قياسي، الفجر، مبسّط)، إظهار الشروق وثلث الليل الأخير، التاريخ الهجري،
عدّ تنازلي أو وقت فقط، لون التمييز، خلفية شفافة أو ملوّنة، ودعم `widgetRenderingMode` / `.accented` في iOS 18.

## ودجات جديدة مقترحة (للنقاش)

- الصلاة القادمة بعدّ تنازلي كبير.
- التاريخ الهجري.
- ودجات شاشة القفل (accessory) مصممة خصيصاً.
- ذكر أو أذكار الوقت.

## مهارات التصميم المناسبة

`swiftui-app-design` (screens/review)، `anti-slop-design`، `ui-design-review`، و`guide` بـ intent=design لصفحة التصاميم المقترحة.

## قيود

- الردود بالعربية الفصحى، والمستخدم يُخاطب بصيغة المذكر.
- لا يُغيَّر أي `kind` لودجت موجودة، ولا مفاتيح البيانات المشتركة.

## القرارات المعتمدة (2026-12-14)

المراجعة والتصاميم المقترحة وقائمة الودجات الجديدة في لوحة التصميم:
https://claude.ai/artifact/1zCbrAzfkpFNMeaVvEfNYY

- **النظام البصري:** الأرضية `#001A23`، والتمييز `#9CC5A1` (داكن) و`#2F6B4F` (فاتح)، وخط النظام بلا `.serif`،
  وثلاثة مستويات للخط، وأرقام عربية في الأوقات والعدّاد معاً، وبلا شعار داخل الودجت.
- **ودجت الفجر** نمط عرض داخل `prayerWidget`، لا `kind` مستقل.
- **أنماط العرض:** قياسي، الفجر، مبسّط، عدّاد كبير.
- **التخصيص:** المحتوى من النظام لكل نسخة (النمط، العدّاد، التاريخ الهجري، الشروق وأوقات الليل،
  وألوان النظام في Android). والشكل من التطبيق لكل الودجات (لون التمييز، المظهر، الخلفية الشفافة في Android).
- **الودجات الجديدة بالترتيب:** 1) إعادة التصميم 2) التاريخ الهجري والمناسبة القادمة 3) سجل الصلوات التفاعلي
  4) نمط رمضان التلقائي قبل رمضان 1448. الأذكار مؤجلة حتى يتوفر محتوى موثّق، وأوقات النهي وزر القبلة غير معتمدة الآن.
