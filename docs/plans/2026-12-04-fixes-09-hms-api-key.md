# 09 — مفتاح HMS Site مكتوب في الكود

**الحالة:** معلَّق قرار الإغلاق — توصية المنسّق (6/12/2026): **الإغلاق بلا تغيير**، بانتظار تأكيد المستخدم.

## السبب الأصلي
قيمة المفتاح مكتوبة نصًّا حرفيًّا في `lib/core/services/location/huawei_location_helper.dart` (موضعان)، بخلاف اصطلاح المشروع لمفتاح MapTiler: الصنف `ApiKeys` في `lib/core/utils/constants/api_keys.dart` (مجهَّل في `.gitignore`)، وقالب `api_keys_example.dart`، وتوليد الملف في الـworkflows من أسرار المستودع.

## ما تغيّر في المقدمة (تحقّق 5/12/2026)
- القيمة نفسها موجودة أصلًا في `android/agconnect-services.json`، وهو ملف متوَج في Git يُحزَّم مع التطبيق، وفي تاريخ المستودع.
- مفتاح واجهة HMS من AppGallery Connect معرّف تطبيق مقيد باسم الحزمة وبصمة التوقيع على جانب هواوي، لا سرٌّ يُخفى بنقله إلى CI.
- فنقله إلى `ApiKeys` وأسرار GitHub تنظيم شكلي بلا حماية فعلية، ويكلّف سِرًّا جديدًا في ستة workflows (`deploy-web`، `release-appgallery`، `release-github`، `release-mac-appstore`، `release-play`، `release-testflight`).

## الخيارات
1. **الإغلاق بلا تغيير — موصى به.**
2. الاكتفاء بالتوسيط في `ApiKeys` (اتساقًا مع MapTiler): نقل القيمة إلى `api_keys.dart` محليًّا وإلى `api_keys_example.dart`، وإضافة سر `HMS_SITE_API_KEY` إلى الـworkflows الستة — **ويحتاج من المستخدم إضافة السر في GitHub ← Settings ← Secrets and variables ← Actions.**

## من أين يُؤتى بمفتاح جديد إن لزم
AppGallery Connect ← My projects ← المشروع ← General information ← تنزيل `agconnect-services.json`؛ المفتاح في الحقل `client.api_key` (بعد تفعيل Site Kit للمشروع).
