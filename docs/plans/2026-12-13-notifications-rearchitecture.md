# خطة إعادة بناء جدولة الإشعارات: خطة واحدة، ومطبّق أصلي على iOS، ومهام خلفية

## السياق

المراجعة السابقة وجدت أربع مشكلات:
1. **حد الـ 64 على iOS يُتجاوز.** أزرار رمضان وتفعيل أذان صلاة واحدة لا تعيد الجدولة. وترتيب "اكتب ثم احذف" يتجاوز الحد لحظياً عند التعطيل، فيحذف iOS أبعد أيام الأذان دون تنبيه.
2. **الثقل.** عند كل فتح للتطبيق يُعاد كل شيء: نحو 600 نداء للنظام على أندرويد. ومكتبة `flutter_local_notifications` تعيد كتابة قائمة الإشعارات كلها مع كل عملية. وحد أندرويد البالغ نحو 500 منبّه قد يُتجاوز.
3. **أخطاء رمضان:** تعارض المعرّف 1001، وسحور يوم العيد، والعشر الأواخر في الليالي الزوجية، وفوات أول سحور.
4. **الخلفية على iOS ضعيفة.** المعرّف `com.transistorsoft.fetch` ناقص في `Info.plist`. ونافذتا الإقامة والتذكير يومان فقط، فتتوقفان قبل الأذان.

**الهدف** هو الاعتماد على طبقتين معاً، كما يفعل تطبيق أذان ليبيا:
- **(أ)** خطة إشعارات طويلة تُحسب مسبقاً وتُحفظ.
- **(ب)** مهام خلفية أصلية (Background Tasks) تملأ نافذة الـ 64 من هذه الخطة **دون تشغيل Flutter**. هذا يجعلها سريعة وتنجح داخل المهلة القصيرة التي يمنحها iOS.

ومع ذلك: مزامنة الفروق فقط، ونقطة دخول واحدة لكل التغييرات.

## المعمارية المستهدفة

```
الإعدادات/المواقيت ─► NotificationPlanBuilder (Dart خالص، قابل للاختبار)
                         │  ينتج List<PlannedNotification> مرتبة زمنيًا + توقيع المدخلات
                         ▼
               NotificationSyncService (نقطة دخول وحيدة، داخل _runNotificationsSync، مع debounce)
                ┌────────┴──────────────┐
      iOS: NativeWindowApplier     Android/macOS: DiffApplier (Dart)
      قناة واحدة setPlan(json)      يقرأ المؤجّل مرة، يحذف الخارج أولًا ثم يجدول الجديد/المتغيّر،
                │                   منبّهات الأذان دفعة واحدة
                ▼
      Swift: NotificationWindowScheduler.topUp()
      ← يُستدعى من: setPlan، وعودة التطبيق، وBGAppRefreshTask، وBGProcessingTask
```

## المراحل (كل مرحلة commit مستقل مع اختباراتها)

### المرحلة 0: إصلاحات رمضان العاجلة (مستقلة وصغيرة، وتُشحن أولاً)
- حذف `scheduleRamadanNotificationsIfNeeded` من [prayer_background_manager.dart](lib/core/services/prayer_background_manager.dart) ومن `executeDailyTasks`، لأنها سبب تعارض المعرّف 1001.
- في [ramadan_controller.dart](lib/presentation/ramadan/controller/ramadan_controller.dart):
  - يُجدول السحور والإفطار فقط للأيام التي تاريخها الهجري في رمضان، ويُحسب التاريخ الهجري لكل يوم على حدة.
  - شرط العشر الأواخر يصير `hDay >= 20 && hDay.isEven`، أي مغرب اليوم الذي تسبقه ليلة وتر.
  - تبدأ الجدولة إذا دخل رمضان ضمن مدة الجدولة، لا فقط إذا كان اليوم الحالي في رمضان.
  - يُستخدم `EventController.hijriNow` مع تعديل المستخدم للتاريخ الهجري بدل `HijriDate.now()`.
  - تمر أزرار رمضان عبر `reschedulePrayers()`. هذا حل مؤقت إلى أن تأتي المرحلة 3.
- حذف [notifications_manager.dart](lib/core/services/notifications_manager.dart) لأنه لا يُستدعى من أي مكان.
- اختبارات: آخر يوم في رمضان، وأول يوم فيه، والليالي 21 و23 و29، وعدم تكرار أي معرّف.

### المرحلة 1: بناء الخطة في Dart
مجلد جديد: `lib/presentation/prayers/notifications/` وفيه `domain/` و`data/`.
- `PlannedNotification`: يحمل `id`، و`fireAt` (توقيت عالمي UTC)، و`kind` (أذان، إقامة، تذكير، سحور، إفطار، عشر أواخر، افتح التطبيق)، و`title`، و`subtitle`، و`body`، و`payload`. ويحمل الصوت بصيغتين: `darwinSound` لـ iOS وmacOS، و`androidSoundType` لأندرويد. ومعه `adhanAlarm?` لمنبّه الأذان الأصلي على أندرويد، و`contentHash`.
- `NotificationPlanInputs`: لقطة من كل ما يؤثر في الخطة:
  - الإحداثيات ومعاملات الحساب والتعديلات وإزاحات الإقامة.
  - نوع الإشعار لكل صلاة، وتفضيلات التذكير.
  - إعدادات الصيام ودقائقه، وتعديل التاريخ الهجري.
  - اللغة، والصوت المختار.

  ومنها يُحسب `signature`.
- `NotificationPlanBuilder.build(inputs, now, days)`:
  - يُعاد استخدام حساب المواقيت الموجود: `PrayerTimes`، و`AdhanWindowPolicy.addCalendarDays`، و`iqamaOffsets.durationByIndex`.
  - ويُعاد استخدام `PrayerReminderPlanner` للتذكير، ونصوص المفاتيح الحالية `fajrBody` و`timeForIqama` وغيرها.
  - **تبقى مخططات المعرّفات الحالية كما هي** حتى لا تبقى إشعارات قديمة عالقة بعد التحديث. الأذان والإقامة: `20000 + day*10 + slot`. افتح التطبيق: `21000+`. التذكير: `21100+`. الصيام: `1000`/`1050`/`1100 + day`.
  - تذكير "افتح التطبيق" يُوضع بعد آخر عنصر في الخطة، لا بعد آخر أذان.
- يُستخرج منطق اختيار الصوت من `_buildNotificationDetails` في [local_notifications_service.dart](lib/core/services/local_notifications_service.dart) إلى `NotificationSoundResolver`، ليشترك فيه المطبّقان.
- مدة الخطة:
  - **iOS:** 35 يوماً، وهي تُحفظ فقط، والمطبّق الأصلي يختار منها الأقرب.
  - **macOS:** `MacOSSchedulePolicy.horizonDays` كما هي الآن.
  - **أندرويد:** سياسة جديدة `AndroidAlarmBudgetPolicy` بمدة تتغير حسب المفعّل، حسب اختيارك:
    - الميزانية نحو 450 منبّهاً، يُطرح منها الثابت: 5 تذكيرات "افتح التطبيق"، ومنبّهات العدّ التنازلي، والتصميت.
    - ثم تُقسم على المنبّهات اليومية: الأذان بصوت يحسب منبّهين، والإقامة 5، والتذكير 5، ونوع صيام مفعّل يحسب واحداً.
    - النتيجة تُحصر بين 7 و30 يوماً.
- اختبارات: `test/notification_plan_builder_test.dart` و`test/android_alarm_budget_policy_test.dart`. تغطي تفرّد المعرّفات، وتخطي الأوقات الماضية، وحدود رمضان، والتوقيت الصيفي، والإعدادات المعطلة.

### المرحلة 2: المطبّقان
**على iOS (Swift)**، في ملفات جديدة داخل `ios/Runner/`:
- `NotificationWindowStore.swift`: يحفظ الخطة JSON في `Application Support`، ويحفظ معها `planUntil` و`signature`.
- `NotificationWindowScheduler.swift`: دالة خالصة `computeChanges(plan, pending, now, capacity)` تعيد ما يُحذف وما يُضاف، ثم `topUp()` تنفّذ:
  - السعة = 64 − 4 (الخانات المحجوزة للمنشورات، أي `AdhanWindowPolicy.reservedPostSlots`).
  - المطلوب = أقرب عناصر الخطة بعد الآن، بعدد السعة، وتنتهي بتذكير "افتح التطبيق".
  - **الحذف أولاً:** كل معرّف مُدار خارج المطلوب، أو `contentHash` الخاص به تغيّر. ثم تُضاف الإشعارات الناقصة. هكذا لا يتجاوز العدد الحد ولو لحظياً.
  - المعرّفات المُدارة هي نطاقات الخطة فقط. منشورات الخادم وإشعارات الملاحظات لا تُمس.
  - كل إشعار يُبنى بـ `identifier = "\(id)"` و`userInfo` بالمفاتيح التي تتعرف بها مكتبة `flutter_local_notifications` على إشعاراتها: `NotificationId`، و`presentAlert`، و`presentSound`، و`presentBadge`، و`presentBanner`، و`presentList`، و`payload` (النص نفسه الذي تنتجه `encodePayload`). مع الـ subtitle والصوت `UNNotificationSound(named:)`. بذلك يعمل معالج النقر الحالي في `NotifyHelper._handleNotificationTap` دون تغيير. وقد تحققت من هذه المفاتيح في `isAFlutterLocalNotification` بكود المكتبة.
- `NotificationWindowChannel.swift`: قناة `com.alheekmah.aqimApp/notification_window` بثلاث دوال: `setPlan(json)` تحفظ ثم تملأ، و`topUp()`، و`status()` تعيد `scheduledUntil` و`planUntil` و`pendingCount`.
- `NotificationWindowBackgroundTasks.swift`، ويُسجَّل في [AppDelegate.swift](ios/Runner/AppDelegate.swift) داخل `didFinishLaunching` قبل `super`:
  - `BGAppRefreshTask` بالمعرّف `com.alheekmah.aqimApp.notificationWindow.refresh`: ينفّذ `topUp()` ثم يعيد إرسال الطلب فوراً. ويُعطى `earliestBeginDate` بعد نحو 4 ساعات، أو أقرب إن كانت النافذة ستقصر قبل ذلك.
  - `BGProcessingTask` بالمعرّف `com.alheekmah.aqimApp.notificationWindow.maintenance`: صيانة ليلية تعمل غالباً أثناء الشحن.
  - تُرسل الطلبات عند `applicationDidEnterBackground` وبعد كل `setPlan`. ويُستدعى `topUp()` عند `applicationDidBecomeActive`.
- `NativeWindowApplier` في Dart: نداء واحد بدل مئات.

**على أندرويد وmacOS (Dart)**: `DiffApplier`:
- يحفظ آخر ما طُبّق في `GetStorage` بصيغة `{id: contentHash}`، ويقرأ `pendingNotificationIds()` مرة واحدة.
- يحذف أولاً، ثم يجدول الجديد والمتغير فقط عبر `LocalNotificationsService.scheduleNotification`.
- منبّهات الأذان على أندرويد تُرسل دفعة واحدة عبر `AdhanAlarmsScheduler.schedule(list)` و`cancel(list)`، والدالة الأصلية تقبل قائمة أصلاً.
- يُنقل الشرط الخاص بأندرويد في `NotifyHelper.scheduledNotification`، الذي يضيف منبّه الأذان بجانب الإشعار، إلى داخل `DiffApplier`.
- اختبارات: `test/notification_diff_applier_test.dart` باستخدام بدائل وهمية للمنصة. وXCTest في `ios/RunnerTests/` لدالة `computeChanges`: السعة، والحذف قبل الإضافة، وتجاهل غير المُدار، وتغيّر الـ hash.

### المرحلة 3: نقطة الدخول الموحدة واستبدال المسارات القديمة
- `NotificationSyncService.sync({reason, force = false})`:
  - يعمل داخل `_runNotificationsSync` الموجودة، مع debounce نحو 400ms حتى تتجمع عدة نقرات متتالية في مزامنة واحدة.
  - يبني المدخلات ثم الخطة ثم يطبّقها، ثم يزامن التصميت عبر `_silenceScheduler()` كما هو.
  - يكتب `ADHAN_WINDOW_SCHEDULED_UNTIL` و`state.scheduledUntilIso` من `status()`، حتى تبقى لوحة الصلاة وشريط القوائم على حالهما.
- **عند الإقلاع:** إذا لم يتغير `signature` ولم تقصر الخطة، فلا بناء ولا تطبيق. على iOS يكفي `topUp()` الأصلي. وعلى أندرويد يطبّق `DiffApplier` الأيام الجديدة فقط. هذا يحل الثقل.
- كل المستدعين يمرون من هنا. يُستبدل بهم `sync()` في:
  - `notificationOptionsOnTap` و`toggleIqamaNotifications` و`adjustIqamaOffset` في [adhan_ui.dart](lib/presentation/prayers/controller/adhan/extensions/adhan_ui.dart).
  - `_applySettingsSideEffects` في [prayer_features_binding.dart](lib/presentation/prayers/features/presentation/prayer_features_binding.dart).
  - أزرار رمضان ودقائقها.
  - تغيير الصوت والمؤذن المخصص.
  - تغيير الدولة والمذهب وطريقة الحساب.
  - الاستدعاءات الحالية لـ `reschedulePrayers()`.
- تبقى `reschedulePrayers()` و`refillAdhanWindowIfNeeded()` كواجهتين رقيقتين تستدعيان `sync`، لتقليل التغيير في المستدعين.
- يُحذف من [schedule_daily_extension.dart](lib/presentation/prayers/controller/prayers_notifications/extensions/schedule_daily_extension.dart):
  - حلقات الجدولة والإلغاء.
  - `IqamaSchedulePolicy.adhanDaysForIOS`، فمطبّق iOS يملأ الأقرب من كل الأنواع معاً، فتنتهي كلها في اليوم نفسه.
  - فحص السلامة القديم، ويحل محله فحص يقارن `status().pendingCount` بالمتوقع.
- تنقل منطق الجدولة من `RamadanController` إلى `NotificationPlanBuilder`، ويبقى في المتحكم الحالة والأزرار فقط.

### المرحلة 4: طبقة الخلفية
- **iOS:** المهام الأصلية من المرحلة 2 هي الطبقة الأساسية. تبقى `background_fetch` طبقة ثانية لعمل Dart: تمديد الخطة، والودجت، والمنشورات.
  - تعديلات [Info.plist](ios/Runner/Info.plist):
    - إضافة `com.transistorsoft.fetch` ومعرّفَي المهام الجديدين.
    - إضافة `processing` إلى `UIBackgroundModes`.
    - حذف المعرّفات الأربعة غير المستخدمة: `fetchNotifications` و`fetchEvery24Hours` و`alheekmahLibrary.dailyTask` و`midnightWidgetUpdate`.
  - في مهمة Dart: إذا بقي من الخطة أقل من 14 يوماً، تُجهّز المواقيت من المخزَّن بـ `hydratePrayerStateFromStorage`، ثم `sync(reason: background)`.
- **أندرويد:** تبقى `background_fetch`، أي محرك headless. والمهمة الدورية تستدعي `sync(reason: background)`، وبفضل مزامنة الفروق تكون التكلفة اليومية بضع عمليات.
- حذف `BackgroundTaskHandler` وقناته `performDailyTasks` من [background_services.dart](lib/core/services/background_services.dart)، فلا يرسل إليها أي كود أصلي.
- لا تغيير على `PrayerRefillTicker` في macOS، سوى أنه يستدعي `sync`.

### المرحلة 5: التنظيف والتوثيق
- إزالة الدوال والثوابت التي لم تعد مستخدمة، مثل `_kIqamaScheduledFlag` والأعلام المشابهة. يبقى ترحيل واحد عند أول تشغيل بعد التحديث: `sync(force: true)` يحذف كل معرّف قديم مُدار خارج الخطة.
- تحديث [prayer-features-support-matrix.md](docs/prayer-features-support-matrix.md)، وإضافة `docs/plans/2026-12-13-notifications-rearchitecture.md` بنص هذه الخطة.

## خارج النطاق (يمكن إضافته لاحقاً)
- إشعارات push صامتة من الخادم لإيقاظ التطبيق. لا توجد بنية APNs أو FCM في المشروع حالياً.
- نقل macOS إلى المطبّق الأصلي. ملف Swift يصلح له بحد 100، لكنه يبقى الآن على `DiffApplier`.

## التحقق
1. **الاختبارات:** `flutter test`، وخاصة الاختبارات الجديدة والقائمة: `macos_schedule_policy_test` و`prayer_reminder_tap_test` و`local_notifications_service_test` و`prayer_refill_ticker_test`. ثم `flutter analyze`. ثم XCTest:

   ```bash
   xcodebuild test -workspace ios/Runner.xcworkspace -scheme Runner -destination 'platform=iOS Simulator,name=iPhone 17'
   ```
2. **iOS على المحاكي:**
   - تفعيل الأذان والإقامة والتذكير والصيام، ثم التأكد من أن `status().pendingCount` ≤ 60 وأن كل الأنواع موجودة.
   - النقر على إشعار أذان يفتح شيت الصلاة، والنقر على تذكير يفتح شاشة الصلاة، وهذا يثبت أن `userInfo` متوافق.
   - محاكاة المهمة الخلفية من مصحح Xcode:

     ```
     e -l objc -- (void)[[BGTaskScheduler sharedScheduler] _simulateLaunchForTaskWithIdentifier:@"com.alheekmah.aqimApp.notificationWindow.refresh"]
     ```

     ثم التأكد من أن النافذة تقدمت. ويُقدَّم تاريخ الجهاز يومين للتأكد من أن `topUp` يملأ من الخطة دون تشغيل Flutter.
3. **أندرويد:**
   - عدّ المنبّهات بالأمر التالي، والهدف أقل من 500 مع تفعيل كل شيء:

     ```bash
     adb shell dumpsys alarm | grep -c com.alheekmah.aqimApp
     ```
   - تشغيل المهمة الخلفية يدوياً، والتأكد من أن السجل يذكر عدداً قليلاً من العمليات:

     ```bash
     adb shell cmd jobscheduler run -f com.alheekmah.aqimApp 999
     ```
4. **الأداء:** تسجيل مدة `sync` وعدد العمليات عند الإقلاع قبل التغيير وبعده. المتوقع على أندرويد أن ينخفض العدد من نحو 600 إلى 0–20 عند عدم تغيّر الإعدادات. ومراقبة الإطارات في DevTools أثناء الإقلاع.
5. **رمضان:** تغيير تاريخ الجهاز إلى آخر شعبان، ثم آخر رمضان، ثم ليلة 20 رمضان، ومراجعة الإشعارات المجدولة.
6. **تجربة ميدانية:** نسخة TestFlight تبقى على جهاز دون فتح التطبيق 7 أيام، والتأكد من استمرار الأذان والإقامة والتذكير.


## ما نُفّذ وما خالف الخطة

- **المعرّفات**: بقيت النطاقات نفسها، لكن خانة اليوم صارت مربوطة بتاريخه (`رقم اليوم منذ 1970 % 50`) لا بموقعه من اليوم الحالي. هكذا يبقى معرّف الصلاة نفسها ثابتًا من يوم لآخر، فلا يعيد مطبّق الفروق إلا الأيام الجديدة. كل المعرّفات داخل النطاقات المُدارة، فأول تطبيق بعد التحديث يزيل ما جُدول بالمخطط القديم.
- **تذكير «افتح التطبيق»**: معرّف واحد (21000) بدل واحد لكل صلاة؛ 21001–21004 تُزال لأنها داخل النطاق المُدار.
- **قرار إعادة البناء** (`NotificationSyncPolicy`): عند تغيّر التوقيع أو غياب خطة محفوظة؛ وعلى iOS حين يبقى من الخطة أقل من 14 يومًا؛ وعلى أندرويد وmacOS مرة كل يوم. `reschedulePrayers()` تفرض البناء بعد تجميع النقرات 400ms، و`refillAdhanWindowIfNeeded()` لا تبني إلا عند الحاجة.
- **التغطية في اللوحة وشريط القوائم**: آخر يوم مجدول فعلًا لدى المنصة (على iOS نهاية نافذة الـ60 لا نهاية الخطة).
- **عملية الخلفية على أندرويد** تحمّل الترجمات بلغة المستخدم؛ وبلا لغة محمّلة تُتخطى المزامنة كي لا تخرج النصوص مفاتيح خامًا.
- **أُزيل**: حلقات الجدولة لكل نوع، `IqamaSchedulePolicy`، فحص السلامة، جدولة الصيام في `RamadanController`، `LocalPrayerReminderScheduler`، قناة `background_tasks` الأصلية، `AdhanWindowPolicy.needsRefill/lastCoveredDay`.
- **باقٍ للتحقق على الأجهزة**: بنود «التحقق» أعلاه من 2 إلى 6.
