# الإصلاح 07 — المرحلة ب-1: اقتراح ترجمات المفاتيح الناقصة (للمراجعة فقط)

> **اقتراح غير مُطبَّق.** لم تُمسّ `assets/locales/*.json` ولا أي ملف في `lib/`، ولا تُدمج ترجمة قبل اعتماد صاحب التطبيق صراحةً (المرحلة ب-2).
> **أُعدّ:** 2026-12-05 · **المرجع:** موجز الإصلاح 07 `docs/plans/2026-12-04-fixes-07-i18n-parity.md` (المرحلة ب-1). · **مصدر القوائم:** استُخرجت قائمة الـ54 الغائبة وقائمة الـ13 غير المعرَّفة (11 من الكود + عنوانان من `assets/json/religious_event.json` أُضيفا بتحديث الموجز 2026-12-05) مباشرةً من `assets/locales/*.json` و`assets/json/` و`lib/` بسكربت، وطُوبقت صفوف الجدولين عليها عند الإعداد (2026-12-05). ملفا الحقائق المؤقتان اللذان استُعملت قوائمُهما أولًا (`facts-07.md` و`facts-07-parity.json` في `/tmp/aqim-sdd/`) فُقدا بمسح `/tmp` ولم يعودا موجودين.
> **أصل الترجمة:** المعنى العربي أولًا (العربية هي لغة الارتداد المعرفة في `lib/my_app.dart`)، والإنجليزية قرينة. وحيث اختلف المصدران بُيِّن ما اعتُمد ولماذا (§1.7).
> **عُدّلت الخلايا المعلَّمة بعد مراجعة مستقلة (2026-12-06):** الخلايا الحاملة العلامة ✎ نصُّها الحالي هو قيمتُها في ملفات اللغة، والعلامة ليست من القيمة؛ وقيمة كل خلية قبل التعديل وبعده ومرجعه في قسم «جولة الإصلاح 1» من تقرير المهمة E (`~/.cache/aqim-sdd/task-e-report.md`). وما في المتن من تعليل لقيمة عُدِّلت (مثل جمع `Day` في `en` و`es`، وإملاء `so` للمناسبتين) فهو تعليل الحالة قبل التعديل.

## كيف تُقرأ الوثيقة

| الرمز | المعنى |
|---|---|
| ⚑ | المفتاح فيه مصطلح شرعي؛ ما اعتُمد فيه في كل لغة ودرجة الثقة في **القسم 3**. |
| ⚠ | للمفتاح قيد عرض أو إلصاق في الكود يؤثر في الصياغة؛ التفصيل في **§1.7** (وللجدول الثاني **§2.3**). |
| «غير مستعمل» | هو «غير مستعمل ساكنًا» في الموجز، وأشدّ دلالة: لا إحالة إلى المفتاح كنص ترجمة في `lib/` اليوم لا ساكنًا ولا بوسيط. اقتُرحت ترجمته كاملًا لأن المرحلة ب-2 تُفرِّغ قائمة السماح وتشترط وجود كل مفتاح من مفاتيح المرجع في اللغات التسع. ويقيَّد القول بعبارة «فعليًا» أو «كترجمة» حيث يظهر المفتاح في `lib` بلا استعمال حيّ (كود معلَّق، أو اسم حقل). |

- أعمدة اللغات بأكواد الملفات `es bn ur so id fil tr ku ms` بترتيب `AppConstants.languages`، و`ku` هي الكردية السورانية (بخط عربي، من اليمين إلى اليسار).
- درجات الثقة (القسم 3): **أ** اصطلاح متداول وأنا متيقن منه نسبيًا · **ب** مرجَّح ومفهوم لكنه لم يُتحقق من تداوله · **ج** اقتراض مباشر أو ترجمة حرفية لعدم علمي باصطلاح قائم؛ وهو أول ما يُستحسن مراجعته.
- كلمة «تحقَّق» تعني أن المصطلح ورد في ملخصات نتائج بحث شُغِّلت أثناء إعداد هذا الملف (§3.5). لم تُفتح الصفحات لقراءة سياقها الكامل، فلا يُعدّ ذلك حجة قطعية.
- **لم يُتحقق من أي عرض على جهاز:** لا تُشغَّل أدوات flutter في هذه المرحلة؛ وما ورد من «يُتوقع» في القيود هو استنتاج من قراءة الكود.

## 0. الأرقام

| البند | العدد |
|---|---|
| المفاتيح الغائبة عن اللغات التسع (`qadaDays` … `download`) | 54 |
| خلايا مقترحة لها (54 × 9) | 486 |
| المفاتيح المستعملة غير المعرَّفة في كل اللغات (11 من الكود + عنوانان من `assets/json/religious_event.json`) | 13 |
| خلايا مقترحة لها (13 × 11) | 143 (منها 22 لـ`ar` و`en` **مؤلَّفة** لغياب أي مصدر، و2 نصَّهما المنسّق: «يوم عرفة» و«يوم عاشوراء») |
| مجموع الخلايا المقترحة | 629 |
| مفاتيح فيها مصطلح شرعي (القسم 3.1) | 41 |
| من المفاتيح الـ13: فيها مصطلح شرعي — يوم عرفة ويوم عاشوراء (`arafah`, `ashura`) (§3.3) | 2 |
| من المفاتيح الـ13: نص ديني مؤلَّف يحتاج اعتمادًا (§3.3) | 3 |
| من الـ54: مستعمل فعليًا | 28 |
| من الـ54: غير مستعمل | 26 |
| من الـ13: يصل إليه المستخدم في الواجهة الآن | 3 (`delete`؛ و`arafah` و`ashura` يومَ المناسبة) |

## 1. جدول المفاتيح الـ54 الغائبة عن اللغات التسع

المفاتيح مقسمة موضوعيًا إلى ستة جداول لتسهيل القراءة فقط: داخل كل مجموعة بترتيب `ar.json` نفسه، والمجموعات مرتبة موضوعيًا (فليس ترتيب الجداول مجتمعةً هو ترتيب `ar.json` حرفيًا). عمودا `ar` و`en` منقولان حرفيًا من الملفين ولا يقترح عليهما تغيير.

### 1.1 قضاء الصيام (14)

| المفتاح | `ar` (المصدر) | `en` | الاستعمال في `lib/` | es | bn | ur | so | id | fil | tr | ku | ms |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `qadaDays` ⚑ | أيام القضاء | Qada Days | غير مستعمل (لا إحالة إليه في `lib/`) | Días de qada | কায়া রোজার দিন | قضا کے دن | Maalmaha Qada | Hari Qadha | Mga Araw ng Qada | Kaza Günleri | ڕۆژەکانی قەزا | Hari Qada |
| `tapToSelectMissedDays` ⚑ | اضغط على الأيام التي لم تصمها لإضافتها للقضاء | Tap on the days you missed to add them to Qada | `qada_calendar_widget.dart:151` — شريط تعليمات أسفل التقويم (14px، يلتف) | Toca los días que no ayunaste para añadirlos a tus ayunos de qada | যে দিনগুলো রোজা রাখেননি, সেগুলোতে ট্যাপ করে কায়ায় যোগ করুন | جو دن روزے نہیں رکھے، ان پر ٹیپ کریں تاکہ وہ قضا میں شامل ہو جائیں | Taabo maalmaha aad soonkii ka dayday si aad u darto qada ✎ | Ketuk hari yang Anda lewatkan untuk menambahkannya ke qadha | I-tap ang mga araw na hindi ka nakapag-ayuno upang idagdag sa mga qada | Kazaya eklemek için kaçırdığınız günlere dokunun | بۆ زیادکردن بۆ قەزا، لەسەر ڕۆژەکان دابگرە کە ڕۆژووت نەگرتووە | Ketik hari puasa yang anda tertinggal untuk menambahkannya ke qada |
| `markAsFasted` ⚑ | تسجيل صيام | Mark as Fasted | `qada_calendar_widget.dart:194` — عنوان حوار (16 غامق) | Marcar como ayunado | রোজা পালিত হিসেবে চিহ্নিত করুন | روزہ رکھنے کے طور پر نشان لگائیں | Calaamadee inaad soomtay | Tandai sebagai sudah berpuasa | Markahan bilang naka-ayuno na | Oruçlu olarak işaretle | وەک ڕۆژووگیراو نیشانی بکە | Tandakan sebagai sudah berpuasa |
| `markDayAsFastedConfirm` ⚑ ⚠ | هل تريد تسجيل صيام اليوم | Do you want to mark day as fasted | `qada_calendar_widget.dart:205` — نص الحوار؛ يُلصق الكود بعده «مسافة + رقم اليوم + ؟» فتأتي صيغته منتهية بكلمة «اليوم/التاريخ» | ¿Quieres marcar como ayunado el día | রোজা পালিত হিসেবে চিহ্নিত করার দিন | روزہ رکھا ہوا نشان لگانے کا دن | Maalinta la calaamadeynayo inay soomantay | Tandai sebagai berpuasa pada tanggal | Markahan bilang naka-ayuno ang araw | Oruçlu olarak işaretlenecek gün | ئەو ڕۆژەی وەک ڕۆژووگیراو نیشان دەکرێت | Tandakan sebagai berpuasa pada hari |
| `confirm` | تأكيد | Confirm | `qada_calendar_widget.dart:237` — زر الحوار الإيجابي (12px) | Confirmar | নিশ্চিত করুন | تصدیق کریں | Xaqiiji | Konfirmasi | Kumpirmahin | Onayla | دڵنیاکردنەوە | Sahkan |
| `totalMissedDays` ⚑ | إجمالي أيام القضاء | Total Missed Days | `qada_progress_widget.dart:124` — تسمية إحصائية (12px) بجانب شارة رقم؛ يُفضَّل القِصر | Total de días de qada | মোট কায়ার দিন | کل قضا کے دن | Wadarta maalmaha qada | Total hari qadha | Kabuuang araw ng qada | Toplam kaza günü | کۆی ڕۆژەکانی قەزا | Jumlah hari qada |
| `fastedDays` ⚑ | أيام تم صيامها | Fasted Days | `qada_progress_widget.dart:132` — تسمية إحصائية (12px)؛ يُفضَّل القِصر | Días ayunados | রোজা পালিত হয়েছে | روزے رکھے گئے | Maalmaha la soomay | Hari sudah diqadha | Mga araw na naka-ayuno | Tutulan oruçlar | ڕۆژووگیراوەکان | Hari sudah berpuasa |
| `remainingQada` ⚑ | المتبقي من القضاء | Remaining Qada | `qada_progress_widget.dart:140` — تسمية إحصائية (12px، مميَّزة بلون)؛ يُفضَّل القِصر | Qada pendiente | বাকি কায়া | باقی قضا | Qada hadhay | Qadha tersisa | Natitirang qada | Kalan kaza | قەزای ماوە | Baki qada |
| `noMissedDays` ⚑ | لا توجد أيام قضاء | No Qada Days | `qada_progress_widget.dart:250` — عنوان الحالة الفارغة (15 غامق) | No tienes días de qada | কোনো কায়ার দিন নেই | کوئی قضا کے دن نہیں | Ma jiraan maalmaha qada | Tidak ada hari qadha | Walang mga araw ng qada | Kaza günü yok | هیچ ڕۆژێکی قەزا نییە | Tiada hari qada |
| `tapCalendarToAddMissedDays` ⚑ | اضغط على التقويم لإضافة الأيام الفائتة | Tap the calendar to add missed days | `qada_progress_widget.dart:259` — عنوان فرعي للحالة الفارغة (12px) | Toca el calendario para añadir los días que faltan | ছুটে যাওয়া দিন যোগ করতে ক্যালেন্ডারে ট্যাপ করুন | چھوٹے ہوئے دن شامل کرنے کے لیے تقویم پر ٹیپ کریں ✎ | Taabo jadwalka si aad u darto maalmaha aad soonkii ka dayday | Ketuk kalender untuk menambahkan hari yang terlewat | I-tap ang kalendaryo upang magdagdag ng mga araw na naligtaan | Kaçan günleri eklemek için takvime dokunun | بۆ زیادکردنی ڕۆژە وەرمەزراوەکان لەسەر ڕۆژژمێرەکە دابگرە | Ketik kalendar untuk menambahkan hari puasa yang tertinggal |
| `qadaSection` ⚑ | قسم القضاء | Qada Section | `ramadan_screen.dart:25` — عنوان قسم بين خطّين (16 غامق). المفتاح يُمرَّر وسيطًا إلى `_sectionTitle` فيُستدعى `.tr` داخله | Ayunos de qada | কায়া রোজা | قضا کے روزے | Qada | Puasa Qadha | Qada | Kaza Oruçları | ڕۆژووی قەزا | Puasa Qada |
| `completed` ⚠ | مكتمل | Completed | `qada_progress_widget.dart:101` — تحت النسبة المئوية داخل دائرة عرضها 80 (خط 10) → قصير جدًا | Completado | সম্পন্ন | مکمل | La dhammeeyay | Selesai | Tapos na | Tamamlandı | تەواو بوو | Selesai |
| `missedDay` ⚑ | يوم فائت | Missed | `qada_calendar_widget.dart:119` — مفتاح ألوان أسفل التقويم (14px) → قصير | No ayunado | রোজা না রাখা | چھوٹا ہوا | Maalinta la dayay | Terlewat | Naligtaan | Kaçılan | ڕۆژووی وەرمەزراو | Tertinggal |
| `fastedDay` ⚑ | تم صيامه | Fasted | `qada_calendar_widget.dart:125` — مفتاح ألوان (14px) → قصير | Ayunado | রোজা রাখা | روزہ رکھا | Maalinta la soomay | Sudah berpuasa | Naka-ayuno | Oruç tutuldu | ڕۆژوو گیراوە | Sudah berpuasa |

### 1.2 رمضان: الإشعارات والسحور والإفطار والعشر الأواخر والجدول (16)

| المفتاح | `ar` (المصدر) | `en` | الاستعمال في `lib/` | es | bn | ur | so | id | fil | tr | ku | ms |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `notificationsSection` | التنبيهات | Notifications | `ramadan_screen.dart:35` — عنوان قسم؛ `menu_bar_controller.dart:270,319` — تسمية «التنبيهات» في لوحة شريط القوائم (macOS) | Notificaciones | বিজ্ঞপ্তি | اطلاعات | Ogeysiinta | Notifikasi | Mga Abiso | Bildirimler | ئاگادارییەکان | Pemberitahuan |
| `timetableSection` ⚑ | إمساكية رمضان | Ramadan Timetable | غير مستعمل (لا إحالة إليه في `lib/`) | Horario de Ramadán | রমজান ক্যালেন্ডার | رمضان تقویم ✎ | Jadwalka Ramadaan | Jadwal Ramadhan | Iskedyul ng Ramadan | Ramazan İmsakiyesi | ڕۆژژمێری ڕەمەزان | Jadual Ramadan |
| `ramadanTimetable` ⚑ | إمساكية رمضان | Ramadan Timetable | غير مستعمل (لا إحالة إليه في `lib/`؛ الشاشة `ramadan_timetable_widget.dart` معلَّقة بالكامل) | Horario de Ramadán | রমজান ক্যালেন্ডার | رمضان تقویم ✎ | Jadwalka Ramadaan | Jadwal Ramadhan | Iskedyul ng Ramadan | Ramazan İmsakiyesi | ڕۆژژمێری ڕەمەزان | Jadual Ramadan |
| `day` | اليوم | Day | غير مستعمل فعليًا: لا يظهر إلا داخل كود معلَّق (`ramadan_timetable_widget.dart:42`) | Día | দিন | دن | Maalin | Hari | Araw | Gün | ڕۆژ | Hari |
| `ramadanNotifications` ⚑ | تنبيهات رمضان | Ramadan Notifications | غير مستعمل (لا إحالة إليه في `lib/`) | Notificaciones de Ramadán | রমজানের বিজ্ঞপ্তি | رمضان کی اطلاعات | Ogeysiinta Ramadaan | Notifikasi Ramadhan | Mga Abiso sa Ramadan | Ramazan Bildirimleri | ئاگادارییەکانی ڕەمەزان | Pemberitahuan Ramadan |
| `suhoorReminder` ⚑ | تذكير السحور | Suhoor Reminder | عنوان إشعار (`ramadan_controller.dart:16` — `titleKey`)؛ وعنوان بلاطة (16 غامق) في `ramadan_notifications_settings.dart:20` | Recordatorio de suhoor | সেহরির স্মরণিকা | سحری کی یاد دہانی | Xusuusin Suhoor | Pengingat Sahur | Paalala sa Sahur | Sahur Hatırlatması | بیرخەرەوەی سەحوری ✎ | Peringatan Sahur |
| `iftarReminder` ⚑ | تذكير الإفطار | Iftar Reminder | عنوان إشعار (`ramadan_controller.dart:17` — `titleKey`)؛ وعنوان بلاطة في `ramadan_notifications_settings.dart:41` | Recordatorio del iftar | ইফতারের স্মরণিকা | افطار کی یاد دہانی | Xusuusin Iftarka | Pengingat Buka Puasa | Paalala sa Iftar | İftar Hatırlatması | بیرخەرەوەی ئیفتار ✎ | Peringatan Berbuka Puasa |
| `beforeFajr` ⚑ ⚠ | قبل الفجر بـ | Before Fajr by | `ramadan_notifications_settings.dart:22` — عنوان فرعي (12px)؛ يُلصق الكود بعده «مسافة + العدد + مسافة + `minutes`» | Antes del Fajr: | ফজরের আগে: | فجر سے پہلے: | Fajr ka hor: | Sebelum Subuh: | Bago ang Fajr: | Fecr'den önce: | پێش بەیانی: | Sebelum Subuh: |
| `beforeMaghrib` ⚑ ⚠ | قبل المغرب بـ | Before Maghrib by | `ramadan_notifications_settings.dart:43` — مثل `beforeFajr` | Antes del Maghrib: | মাগরিবের আগে: | مغرب سے پہلے: | Maghrib ka hor: | Sebelum Maghrib: | Bago ang Maghrib: | Akşam'dan önce: | پێش مەغریب: | Sebelum Maghrib: |
| `suhoorTime` ⚑ ⚠ | وقت تنبيه السحور | Suhoor Reminder Time | `ramadan_notifications_settings.dart:28` — عنوان حوار يختار فيه المستخدم مدة التقدم (15/30/45/60/90/120 دقيقة) | Tiempo de aviso de suhoor | সেহরির স্মরণের সময় | سحری کی یاد دہانی کا وقت | Waqtiga xusuusinta suhoor | Waktu pengingat sahur | Oras ng paalala sa Sahur | Sahur hatırlatma zamanı | کاتی بیرهێنانەوەی سەحوری | Waktu peringatan sahur |
| `iftarTime` ⚑ ⚠ | وقت تنبيه الإفطار | Iftar Reminder Time | `ramadan_notifications_settings.dart:49` — مثل `suhoorTime` | Tiempo de aviso del iftar | ইফতারের স্মরণের সময় | افطار کی یاد دہانی کا وقت | Waqtiga xusuusinta iftarka | Waktu pengingat buka puasa | Oras ng paalala sa Iftar | İftar hatırlatma zamanı | کاتی بیرهێنانەوەی ئیفتار | Waktu peringatan berbuka puasa |
| `lastTenNights` ⚑ | العشر الأواخر | Last Ten Nights | عنوان إشعار (`ramadan_controller.dart:20` — `titleKey`)؛ وعنوان بلاطة (16 غامق) في `ramadan_notifications_settings.dart:62` | Últimas diez noches | শেষ দশ রাত | آخری عشرہ | Toban habeen ee u dambeeya ✎ | Sepuluh Malam Terakhir | Huling Sampung Gabi | Son On Gece | دوا دە شەوی ڕەمەزان | Sepuluh Malam Terakhir |
| `lastTenNightsDesc` ⚑ | تذكيرات مكثفة لليالي الوتر | Intensive reminders for odd nights | عنوان فرعي للبلاطة (12px) في `ramadan_notifications_settings.dart:63` (نص إشعار «العشر» في الكود مفتاح آخر: `laylatAlQadrReminder`) | Recordatorios frecuentes para las noches impares | বেজোড় রাতের জন্য বারবার স্মরণিকা | طاق راتوں کی بار بار یاد دہانی | Xusuusin badan oo ah habeennada kisi ah | Pengingat intensif untuk malam ganjil | Masidhing paalala para sa mga gabi na may bilang na gasal ✎ | Tek geceler için yoğun hatırlatmalar | بیرخەرەوەی چڕ بۆ شەوە تاکەکان | Peringatan intensif untuk malam ganjil |
| `timeForSuhoor` ⚑ | حان وقت السحور | Time for Suhoor | نص إشعار (`ramadan_controller.dart:16` — `bodyKey` عبر `_FastingNotificationType`) | Es hora del suhoor | সেহরির সময় হয়েছে | سحری کا وقت ہو گیا | Waqtiga suhoor ayaa yimid | Sudah waktunya sahur | Oras na para sa Sahur | Sahur vakti geldi | کاتی سەحوری هاتووە | Telah masuk waktu sahur |
| `prepareForIftar` ⚑ | استعد للإفطار | Prepare for Iftar | نص إشعار (`ramadan_controller.dart:17` — `bodyKey`) | Prepárate para el iftar | ইফতারের জন্য প্রস্তুত নিন | افطار کے لیے تیار ہو جائیں | U diyaargaroow iftarka | Bersiap untuk berbuka puasa | Maghanda para sa Iftar | İftar için hazırlanın | خۆئامادەبکە بۆ ئیفتار | Bersedia untuk berbuka puasa |
| `days` | أيام | days | غير مستعمل كترجمة (يظهر فقط اسم حقل في النماذج ومفتاح معامل في `trParams`) | días | দিন | دن | maalmood | hari | araw | gün | ڕۆژ | hari |

### 1.3 القرآن: الختمة والجزء (5)

| المفتاح | `ar` (المصدر) | `en` | الاستعمال في `lib/` | es | bn | ur | so | id | fil | tr | ku | ms |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `quranSection` ⚑ ⚠ | ختمة القرآن | Quran Khatma | `ramadan_screen.dart:31` — عنوان قسم؛ `quran_tracker_widget.dart:25` — تسمية رأسية مدوَّرة داخل إطار عرضه 30 وارتفاعه 150 (16 غامق) → يجب أن تكون قصيرة في سطر واحد | Jatm del Corán | কুরআন খতম | ختم القرآن | Khatam Qur'aan | Khatam Quran | Khatma ng Quran | Kur'an Hatmi | خەتمی قورئان | Khatam Quran |
| `quranTracker` ⚑ | متتبع الختمات | Khatma Tracker | غير مستعمل (لا إحالة إليه في `lib/`) | Seguimiento del jatm | খতম ট্র্যাকার | ختموں کا ریکارڈ | Diiwaangelinta khatamka | Pelacak Khatam | Subaybay sa Khatma ✎ | Hatim Takipçisi | بەدواداچوونی خەتم | Penjejak Khatam |
| `completedJuz` ⚑ | الأجزاء المقروءة | Completed Juz | غير مستعمل كترجمة (الظهور الوحيد اسم حقل JSON في `quran_tracker_model.dart`) | Partes leídas | সম্পন্ন পারা | مکمل شدہ پارے | Qaybaha la dhammeeyay | Juz selesai | Natapos na juz | Tamamlanan cüzler | جوزە خوێندراوەکان ✎ | Juz selesai |
| `juz` ⚑ | جزء | Juz | `quran_tracker_widget.dart:79` — تحت العدد داخل دائرة عرضها 100 (14 غامق) → كلمة واحدة | Juz | পারা | پارہ | Juz' | Juz | Juz | Cüz | جوز | Juz |
| `khatmas` ⚑ ⚠ | ختمة | Khatma | `quran_tracker_widget.dart:127` — «العدد + مسافة + النص»، والعدد يشمل صفرًا | jatm | খতম | ختم | khatam | khatam | khatma | hatim | خەتم | khatam |

### 1.4 الصدقة (6)

| المفتاح | `ar` (المصدر) | `en` | الاستعمال في `lib/` | es | bn | ur | so | id | fil | tr | ku | ms |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `sadaqahSection` ⚑ | الصدقات | Sadaqah | غير مستعمل (لا إحالة إليه في `lib/`) | Sadaqas | সদকা | صدقہ | Sadaqo | Sedekah | Sadaqah | Sadakalar | سەدەقەکان | Sedekah |
| `sadaqahTracker` ⚑ | متتبع الصدقات | Sadaqah Tracker | غير مستعمل (لا إحالة إليه في `lib/`) | Registro de sadaqas | সদকা ট্র্যাকার | صدقات کا ریکارڈ | Diiwaangelinta sadaqada | Pelacak Sedekah | Tracker ng Sadaqah | Sadaka Takipçisi | بەدواداچوونی سەدەقە | Penjejak Sedekah |
| `totalSadaqah` ⚑ | إجمالي الصدقات | Total Sadaqah | غير مستعمل (لا إحالة إليه في `lib/`) | Total de sadaqas | মোট সদকা | کل صدقہ | Wadarta sadaqada | Total sedekah | Kabuuang Sadaqah | Toplam sadaka | کۆی سەدەقە | Jumlah sedekah |
| `sadaqahDays` ⚑ | أيام الصدقة | Sadaqah Days | غير مستعمل (لا إحالة إليه في `lib/`) | Días de sadaqa | সদকার দিন | صدقے کے دن | Maalmaha sadaqada | Hari sedekah | Mga Araw ng Sadaqah | Sadaka günleri | ڕۆژەکانی سەدەقە | Hari sedekah |
| `addSadaqah` ⚑ | إضافة صدقة | Add Sadaqah | غير مستعمل (لا إحالة إليه في `lib/`) | Añadir sadaqa | সদকা যোগ করুন | صدقہ شامل کریں | Ku dar sadaqo | Tambah sedekah | Magdagdag ng Sadaqah | Sadaka ekle | زیادکردنی سەدەقە | Tambah sedekah |
| `recentSadaqah` ⚑ | آخر الصدقات | Recent Sadaqah | غير مستعمل (لا إحالة إليه في `lib/`) | Sadaqas recientes | সাম্প্রতিক সদকা | حالیہ صدقات | Sadaqooyinkii u dambeeyay | Sedekah terbaru | Mga Nakaraang Sadaqah | Son sadakalar | دوا سەدەقەکان | Sedekah terkini |

### 1.5 زكاة الفطر (7)

| المفتاح | `ar` (المصدر) | `en` | الاستعمال في `lib/` | es | bn | ur | so | id | fil | tr | ku | ms |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `zakatSection` ⚑ | زكاة الفطر | Zakat Al-Fitr | غير مستعمل (لا إحالة إليه في `lib/`) | Zakat al-Fitr | ফিতরা | فطرانہ | Zakada Fitri | Zakat Fitrah | Zakat al-Fitr | Fitre | زەکاتی فیتر | Zakat Fitrah |
| `zakatCalculator` ⚑ | حاسبة زكاة الفطر | Zakat Al-Fitr Calculator | غير مستعمل (لا إحالة إليه في `lib/`) | Calculadora de Zakat al-Fitr | ফিতরার হিসাব | فطرانے کا حساب | Xisaabiyaha Zakada Fitri | Kalkulator Zakat Fitrah | Kalkulator ng Zakat al-Fitr | Fitre Hesaplayıcı | حیسابکردنی زەکاتی فیتر | Kalkulator Zakat Fitrah |
| `familyMembers` | عدد أفراد الأسرة | Family Members | غير مستعمل (لا إحالة إليه في `lib/`) | Miembros de la familia | পরিবারের সদস্য সংখ্যা | گھر کے افراد کی تعداد | Xubnaha qoyska | Jumlah anggota keluarga | Bilang ng miyembro ng pamilya | Aile fertleri | ژمارەی ئەندامانی خێزان | Bilangan ahli keluarga |
| `pricePerPerson` ⚑ | سعر الصاع للفرد | Price Per Person | غير مستعمل (لا إحالة إليه في `lib/`) | Precio de un sa' de comida por persona | প্রতি ব্যক্তির জন্য এক সা' খাবারের মূল্য | فی فرد ایک صاع کی قیمت | Qiimaha sa' cunto ah ee qof kasta | Harga satu sha' makanan pokok per orang | Presyo ng isang sa' ng pagkain bawat tao | Kişi başı bir sâ' fiyatı | نرخی سەعێک لە خواردن بۆ هەر کەس | Harga satu sa' makanan bagi setiap orang ✎ |
| `enterAmount` | أدخل المبلغ | Enter Amount | غير مستعمل (لا إحالة إليه في `lib/`) | Introduce el importe | পরিমাণ লিখুন | رقم درج کریں | Geli lacagta | Masukkan jumlah | Ilagay ang halaga | Tutarı gir | بڕەکە بنووسە | Masukkan jumlah |
| `totalZakat` ⚑ | إجمالي الزكاة | Total Zakat | غير مستعمل (لا إحالة إليه في `lib/`) | Total del zakat | মোট ফিতরা | کل فطرانہ | Wadarta zakada | Total zakat fitrah | Kabuuang Zakat | Toplam fitre | کۆی زەکات | Jumlah zakat fitrah |
| `zakatNote` ⚑ | زكاة الفطر واجبة على كل مسلم يملك قوت يومه وليلته. تُخرج قبل صلاة العيد. | Zakat Al-Fitr is obligatory for every Muslim who has food for the day. It should be given before Eid prayer. | غير مستعمل (لا إحالة إليه في `lib/`) | El Zakat al-Fitr es obligatorio para todo musulmán que tenga comida para su día y su noche. Se entrega antes de la oración del Eid. | নিজের দিন ও রাতের খাবার যার থাকে, তার ওপর ফিতরা ওয়াজিব। ঈদের নামাজের আগে তা আদায় করতে হয়। | زکوٰۃ الفطر ہر اس مسلمان پر واجب ہے جو اپنے دن اور رات کی خوراک رکھتا ہو۔ یہ عید کی نماز سے پہلے ادا کرنی چاہیے۔ | Zakada Fitri waa waajib muslin kasta oo haysan cunto maalintiisa iyo habeenkiisa. Waxaa la bixinayaa kahor salaada Ciida. | Zakat fitrah wajib bagi setiap muslim yang memiliki makanan untuk seharian semalam. Bayarlah sebelum shalat Id. | Ang Zakat al-Fitr ay obligado para sa bawat Muslim na may pagkain para sa isang araw at gabi. Ibinibigay ito bago ang panalangin ng Eid. | Fitre, günlük ve gecelik yiyeceği bulunan her Müslüman için vaciptir. Bayram namazından önce verilir. | زەکاتی فیتر واجبە لەسەر هەر موسڵمانێک کە ڕزقی ڕۆژ و شەوەکەی هەبێت. دەبێت پێش نوێژی جەژن بدرێت. | Zakat fitrah wajib ke atas setiap Muslim yang mempunyai makanan untuk dirinya sehari semalam. Ia disedekahkan sebelum solat Hari Raya. |

### 1.6 عام (6)

| المفتاح | `ar` (المصدر) | `en` | الاستعمال في `lib/` | es | bn | ur | so | id | fil | tr | ku | ms |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `amount` | المبلغ | Amount | غير مستعمل كترجمة (الظهور الوحيد اسم حقل JSON في `quran_tracker_model.dart`) | Importe | পরিমাণ | رقم | Lacagta | Jumlah | Halaga | Tutar | بڕ | Jumlah |
| `note` | ملاحظة | Note | غير مستعمل كترجمة (الظهور الوحيد اسم حقل JSON في `quran_tracker_model.dart`) | Nota | নোট | نوٹ | Fiiro | Catatan | Tala | Not | تێبینی | Nota |
| `optional` | اختياري | Optional | غير مستعمل (لا إحالة إليه في `lib/`) | Opcional | ঐচ্ছিক | اختیاری | Ikhtiyaari | Opsional | Opsyonal | İsteğe bağlı | ئارەزوومەندانە | Pilihan |
| `add` | إضافة | Add | غير مستعمل (لا إحالة إليه في `lib/`) | Añadir | যোগ করুন | شامل کریں | Ku dar | Tambah | Magdagdag | Ekle | زیادکردن | Tambah |
| `hijri` | هـ | H | غير مستعمل (لا إحالة إليه في `lib/`) | H | হিজরি | ہجری | H | H | H | H | کۆچی | H |
| `download` | تحميل | Download | `presentation/ourApp/widgets/app_card.dart:122` — زر 160×45 في بطاقة تطبيق | Descargar | ডাউনলোড | ڈاؤن لوڈ | Soo dejiso | Unduh | I-download | İndir | داگرتن | Muat turun |

### 1.7 ملاحظات تؤثر في المعنى أو العرض (تُقرأ مع الجداول)

**1) اختلاف المصدرين — ما اعتُمد في كلٍّ منهما**

- `pricePerPerson`: العربية «سعر الصاع للفرد» (الصاع مكيال شرعي)، والإنجليزية «Price Per Person». **حكم المنسّق (2026-12-05): المرجع `ar`** — أي ثمن صاعٍ من الطعام لكل فرد في زكاة الفطر، لا «السعر للفرد» مجردًا. فاعتُمدت العربية، وعُدِّلت خلايا اللغات التسع لتذكر «الصاع» صراحةً، ومصطلحه في كل لغة ومصدره في صف «الصاع» من §3.2.
- `zakatNote`: العربية تنصّ «قوت يومه وليلته» و«تُخرج قبل صلاة العيد»، والإنجليزية أسقطت «وليلته». تُرجمت اللغات التسع على العربية (المرجع)، ونُقلت «واجبة» بوزن «واجب» حيث تفرّق اللغة (مثل التركية `vacip`).

**2) إلصاق في الكود يقيّد الصياغة**

- `beforeFajr` و`beforeMaghrib` ⚠: الكود يبني `[النص] + " " + العدد + " " + minutes` (`ramadan_notifications_settings.dart:22,43`). العربية والإنجليزية تصلح بادئةً («قبل الفجر بـ 30 دقيقة»). وفي اللغات التي لا تصح فيها البادئة نفسها (لأن المدة تتقدم أو يليها حرف الجرّ) اعتُمدت صيغة «قبل الفجر: 30 دقيقة» بنقطتين، وهي طبيعية كعنوان فرعي.
- `markDayAsFastedConfirm` ⚠: الكود يبني `[النص] + " " + رقم اليوم + "?"` (`qada_calendar_widget.dart:205`). فصيغت كل ترجمة منتهية بكلمة «اليوم/التاريخ» ليتمّم الرقمُ العبارة، وعلامة الاستفهام تأتي من الكود (ASCII). يُتوقع في `ar` و`ur` و`ku` أن تُعرض العلامة في الطرف الأيسر بحسب اتجاه الفقرة (استنتاج من خوارزمية الاتجاه، لم يُتحقق منه على جهاز)؛ يُستحسن رؤية الحوار على الجهاز.
- `khatmas` ⚠: يُعرض `[العدد] + " " + [النص]` والعدد قد يكون صفرًا (`quran_tracker_widget.dart:127`)، فاعتُمدت صيغة مجرَّدة تصلح بعد أي عدد.
- `suhoorTime` و`iftarTime` ⚠: «الوقت» هنا مدى التقدم بالدقائق (الحوار يعرض 15/30/45/60/90/120)، لا ساعة؛ عكست الترجمات هذا المعنى.

**3) قيود الطول**

- `quranSection` ⚠ يستعمل أيضًا تسميةً رأسية مدوَّرة داخل إطار عرضه 30 وارتفاعه 150 بخط 16 (`quran_tracker_widget.dart:22-35`)؛ يُتوقع أن يلتفّ ما زاد عن سطر إلى سطرين خارج الإطار (استنتاج من قيود `RotatedBox`، لم يُتحقق منه على جهاز). طول المقترح بالحروف: es 14, bn 9, ur 10, so 14, id 12, fil 15, tr 12, ku 12, ms 12 (العربية 11 والإنجليزية 12). يُستحسن رؤيته على الجهاز قبل الاعتماد.
- `completed` ⚠ داخل دائرة عرضها 80 بخط 10: كلمة واحدة (es 10, bn 7, ur 4, so 13, id 7, fil 8, tr 10, ku 9, ms 7). و`juz` كلمة واحدة داخل دائرة.
- مفاتيح مفتاح الألوان (`missedDay`/`fastedDay`) والتسميات الإحصائية (`totalMissedDays`/`fastedDays`/`remainingQada`) قصيرة؛ ما زاد يلتفّ إلى سطرين بلا قطع.

**4) اتجاه النص والأرقام**

- الاتجاه مفروض في `lib/my_app.dart:63-64` (`rtlLangs = {'ar','ku','ur','fa'}`): الأردية والكردية من اليمين إلى اليسار، والباقي عكسه.
- الأرقام تُحوَّل إلى أرقام محلية في `ar` و`bn` و`ur` فقط (`convert_number_extension.dart`). لذلك تُجنّبت الأرقام داخل النصوص الكردية («دوا دە شەوی ڕەمەزان»، «دوو ڕۆژ»)، وكُتب رقم «يومان» بالأرقام المحلية في `bn` و`ur`.

**5) مواضع الاستعمال: ثلاثة مفاتيح مستعملة بوسيط لا يلتقطها العدّ النمطي**

العدّ بالتعبير النمطي وحده (المعتمد في تصميم حارس التكافؤ بالمرحلة أ: `'key'.tr` و`"key".trParams(`) يعطي 26 مستعملًا و28 غير مستعمل من الـ54. وبقراءة الملفات:

- `qadaSection` **مستعمل**: `ramadan_screen.dart:25` يمرّره وسيطًا إلى `_sectionTitle(context, 'qadaSection')` الذي يستدعي `.tr` داخله.
- `timeForSuhoor` و`prepareForIftar` **مستعملان** كنصَّي إشعار: `ramadan_controller.dart:16-17` عبر `titleKey`/`bodyKey` في `_FastingNotificationType`.
- `day` لا يظهر إلا داخل كود معلَّق بالكامل (`ramadan_timetable_widget.dart`).
- `amount` و`note` و`completedJuz` و`days` تظهر فقط أسماء حقول في نماذج البيانات (ومفتاح معامل في `trParams`).

فالحصيلة الفعلية: **28 مستعملًا و26 غير مستعمل** (قِيست من `lib/` عند إعداد هذا الملف). و`qadaSection` و`timeForSuhoor` و`prepareForIftar` **تظهر اليوم فعلًا للمستخدم غير العربي** بلسان العربية (بالارتداد إلى لغة الارتداد). ولا يختل اختبار التكافؤ بذلك: قائمة السماح `_knownMissing54` ثابتة وتضم المفاتيح الـ54 كلها.

**6) صياغة العناوين**

حُذفت كلمة «قسم/Section» الحرفية من `qadaSection` و`sadaqahSection` و`zakatSection` و`timetableSection` لأنها عناوين، واستُعملت كلمة «تتبّع/سجلّ» بدل Tracker حيث يقتضي أسلوب اللغة.

## 2. جدول المفاتيح الـ13 المستعملة وغير المعرَّفة في كل اللغات (11 من الكود + عنوانان من `assets/json/religious_event.json`)

لا توجد لهذه المفاتيح قيمة في أي ملف من الملفات الـ11، فلا مصدر عربي ولا إنجليزي لها في الملفات. قيمتا `ar` و`en` للمفاتيح الـ11 الأولى **مؤلَّفتان** في هذا الاقتراح، وتُرجمت اللغات التسع عليهما؛ وهي أول ما يحتاج اعتمادًا. أما `arafah` و`ashura` فنصُّهما بالعربية والإنجليزية **من تسمية المنسّق** («يوم عرفة» و«يوم عاشوراء»)، وتُرجمت اللغات التسع عليهما. جدول واحد منطقيًا، معروض في قطعتين لضيق العرض: (أ) المفتاح ونوعه وموضعه وسياقه والمصدران، (ب) اللغات التسع.

### 2.1 الجدول

**أ) المفتاح والنوع والموضع والسياق والمصدران:**

| المفتاح | نوع النص | موضع الاستعمال | السياق | ar | en |
|---|---|---|---|---|---|
| `Day` ⚠ | نص واجهة (عدّاد أيام) | `event_controller.dart:249,255` — `daysArabicConvert` | حين يتبقى يوم واحد يُعرض النص **وحده بلا رقم**؛ وحين يتبقى 11 يومًا أو أكثر يُعرض «الرقم + مسافة + النص». | يوم | day ✎ |
| `Days` | نص واجهة (عدّاد أيام) | `event_controller.dart:253` — `daysArabicConvert` | حين يتبقى 3–10 أيام: «الرقم + مسافة + النص». | أيام | days |
| `twoDays` ⚠ | نص واجهة (عدّاد أيام) | `event_controller.dart:251` — `daysArabicConvert` | حين يتبقى يومان: يُعرض النص وحده بلا رقم من الكود، فكُتب الرقم داخله. | يومان | 2 days |
| `delete` | نص واجهة (زر) | `custom_adhan_section.dart:255` — زر التأكيد في حوار حذف مؤذن مخصص | حوار تأكيد حذف ملف أذان مخصص؛ بجانبه زر «إلغاء» (`cancel`) ونص `customAdhanDeleteConfirm`. | حذف | Delete |
| `editHijriDay` ⚠ | نص واجهة (تسمية 18px) | `calender_settings.dart:36` — تسمية يسار مبدِّل «± عدد الأيام» لضبط التاريخ الهجري | تسمية بجانب مبدِّل «−/+ عدد الأيام» يضبط الفرق بين التاريخ الهجري المحسوب والمعلن. | ضبط التاريخ الهجري | Adjust Hijri date |
| `eidGreetingContent` ⚑ | نص واجهة (تهنئة) — مُؤلَّف | `general_getters.dart:20-23` — يُختار حين يكون الشهر الهجري 10 (شوال) | تهنئة تُختار حين يكون الشهر الهجري 10 (شوال) — أيام عيد الفطر. | تقبل الله منا ومنكم، وعيدكم مبارك | May Allah accept from us and from you. Eid Mubarak! |
| `eidGreetingContent2` ⚑ | نص واجهة (تهنئة) — مُؤلَّف | `general_getters.dart:20-23` — يُختار في غير شوال (أيام العيد 10–13 ذو الحجة) | تهنئة تُختار في غير شوال — أيام عيد الأضحى (10–13 ذو الحجة) وفق `eidDaysList`. | تقبل الله منا ومنكم، وعيد أضحى مبارك | May Allah accept from us and from you. Eid al-Adha Mubarak! |
| `hasPassed` ⚠ | نص واجهة (داخل شريط تقدّم) | `calculating_date_events_widget.dart:63` — «اسم المناسبة: + النص» | بعد انقضاء المناسبة بأربعة أيام أو أقل: يُعرض «اسم المناسبة: …» بشفافية نصف. | مضى موعده | has passed |
| `hijriNote` ⚑ | نص واجهة (حاشية) — مُؤلَّف | `all_calculating_events_widget.dart:129` — سطر تفسيري أسفل قائمة المناسبات (14px، مضبوط) | حاشية تفسيرية أسفل قائمة المناسبات الهجرية (14px، مضبوط). | ملاحظة: التواريخ الهجرية تقديرية وقد تختلف بحسب رؤية الهلال في بلدك. | Note: Hijri dates are approximate and may differ depending on the moon sighting in your country. |
| `pleaseActivateLocationFirstToShowAdhan` | نص واجهة (16px) | `active_location_or_prayer_widget.dart:26` — سطر فوق مفتاح «التحديد التلقائي» للموقع | سطر إرشادي فوق مفتاح «التحديد التلقائي» للموقع قبل تفعيله. | يرجى تفعيل تحديد الموقع أولًا لإظهار مواقيت الصلاة والأذان | Please turn on location first to show prayer times and adhan |
| `reminders` ⚠ | عنوان إشعار (وليس اسم قناة) | `notifications_manager.dart:31,83,94,105,114,125` — عنوان إشعارات تذكير القراءة والحديث اليومي | عنوان إشعارات تذكير مواصلة القراءة والحديث اليومي؛ يظهر في لوحة الإشعارات فوق المتن. | التذكيرات | Reminders |
| `arafah` ⚑ | نص واجهة (عنوان مناسبة يحمله ملف بيانات) | قيمة `title` للمناسبة 10 في `assets/json/religious_event.json` (الشهر 12، اليوم 9)؛ يُحمَّله `event_controller.dart:162` ويُترجم بـ`event.title.tr` في `event_controller.dart:200` | عنوانٌ في متن تهنئة المناسبة (`reminder_event_bottom_sheet.dart:95`؛ 20 غامق، وسط) يظهر يومَ عرفة؛ ويظهر أيضًا في العنصر غير المثبَّت `all_calculating_events_widget.dart:115` | يوم عرفة | Day of Arafah |
| `ashura` ⚑ | نص واجهة (عنوان مناسبة يحمله ملف بيانات) | قيمة `title` للمناسبة 4 في `assets/json/religious_event.json` (الشهر 1، اليوم 10)؛ يُحمَّله `event_controller.dart:162` ويُترجم بـ`event.title.tr` في `event_controller.dart:200` | عنوانٌ في متن تهنئة المناسبة (`reminder_event_bottom_sheet.dart:95`؛ 20 غامق، وسط) يظهر يومَ عاشوراء؛ وفي العنصر غير المثبَّت نفسه | يوم عاشوراء | Day of Ashura |

**ب) اللغات التسع:**

| المفتاح | متاح الآن؟ | es | bn | ur | so | id | fil | tr | ku | ms |
|---|---|---|---|---|---|---|---|---|---|---|
| `Day` | غير متاح حاليًا (انظر §2.2) | día ✎ | দিন | دن | maalmood | hari | araw | gün | ڕۆژ | hari |
| `Days` | غير متاح حاليًا (انظر §2.2) | días | দিন | دن | maalmood | hari | araw | gün | ڕۆژ | hari |
| `twoDays` | غير متاح حاليًا (انظر §2.2) | 2 días | ২ দিন | ۲ دن | Laba maalmood | 2 hari | 2 araw | 2 gün | دوو ڕۆژ | 2 hari |
| `delete` | **متاح الآن** | Eliminar | মুছুন | حذف کریں | Tirtir | Hapus | Burahin | Sil | سڕینەوە | Padam |
| `editHijriDay` | غير متاح حاليًا (انظر §2.2) | Ajustar la fecha hijrí ✎ | হিজরি তারিখ ঠিক করুন | ہجری تاریخ درست کریں | Hagaaj taariikhda Hijriga | Sesuaikan tanggal Hijriah | I-adjust ang petsang Hijri | Hicri tarihi ayarla | ڕێکخستنی بەرواری کۆچی | Laraskan tarikh Hijrah |
| `eidGreetingContent` | غير متاح حاليًا (انظر §2.2) | Que Allah acepte de nosotros y de ustedes. ¡Eid Mubarak! | আল্লাহ আমাদের ও আপনাদের সবার থেকে কবুল করুন। ঈদের শুভেচ্ছা নবো! | اللہ تعالیٰ ہم سب سے اور آپ سب سے قبول فرمائے۔ عید مبارک ✎ | Ilaahay ha aqbalo naga iyo idinka. Ciid wanaagsan! | Semoga Allah menerima amal kami dan amal kalian. Selamat Hari Raya! | Nawa'y tanggapin ni Allah ang sa amin at sa inyo. Eid Mubarak! | Allah bizden ve sizden kabul etsin. Bayramınız mübarek olsun. | خودا لە ئێمە و ئێوە قەبوڵ بکات. جەژنتان پیرۆز بێت. | Semoga Allah menerima amalan kami dan amalan anda. Selamat Hari Raya! |
| `eidGreetingContent2` | غير متاح حاليًا (انظر §2.2) | Que Allah acepte de nosotros y de ustedes. ¡Eid al-Adha Mubarak! | আল্লাহ আমাদের ও আপনাদের সবার থেকে কবুল করুন। ঈদুল আয়হার শুভেচ্ছা নবো! | اللہ تعالیٰ ہم سب سے اور آپ سب سے قبول فرمائے۔ عید الاضحیٰ مبارک ✎ | Ilaahay ha aqbalo naga iyo idinka. Ciida Adha wanaagsan! | Semoga Allah menerima amal kami dan amal kalian. Selamat Idul Adha. | Nawa'y tanggapin ni Allah ang sa amin at sa inyo. Eid al-Adha Mubarak! | Allah bizden ve sizden kabul etsin. Kurban Bayramınız mübarek olsun. | خودا لە ئێمە و ئێوە قەبوڵ بکات. جەژنی قوربان پیرۆز بێت. | Semoga Allah menerima amalan kami dan amalan anda. Selamat Hari Raya Aidiladha! |
| `hasPassed` | غير متاح حاليًا (انظر §2.2) | ya ha pasado | চলে গেছে | گزر چکا ہے | waa dhaafay | sudah berlalu | tapos na | geçti | تێپەڕیوە | sudah berlalu |
| `hijriNote` | غير متاح حاليًا (انظر §2.2) | Nota: las fechas hijríes son aproximadas y pueden variar según el avistamiento de la luna en tu país. | নোট: হিজরি তারিখগুলো আনুমানিক; আপনার দেশে চাঁদ দেখা অনুযায়ী এতে ভিন্নতা হতে পারে। | نوٹ: ہجری تاریخیں تخمینی ہوتی ہیں اور آپ کے ملک میں چاند کی رویت کے مطابق فرق ہو سکتا ہے۔ | Fiiro: Taariikhada Hijriga waa ku qiyaas ah, waxayna kala duwanaan karaan iyadoo ku xiran uumidda caanka ee dalkaaga. | Catatan: tanggal Hijriah bersifat perkiraan dan dapat berbeda sesuai rukyatul hilal di negara Anda. | Tala: ang mga petsang Hijri ay tama lamang sa pagkakatanti at maaaring mag-iba ayon sa pagitanaw ng buwan sa inyong bansa. ✎ | Not: Hicri tarihler yaklaşıktır ve bulunduğunuz ülkedeki hilal gözlemine göre farklılık gösterebilir. | تێبینی: بەروارەکانی کۆچی نزیکەیین و بەپێی بینینی مانگی نوێ لە وڵاتەکەتدا دەتوانن جیاواز بن. ✎ | Nota: Tarikh Hijrah adalah anggaran dan mungkin berbeza mengikut rukyah hilal di negara anda. |
| `pleaseActivateLocationFirstToShowAdhan` | غير متاح حاليًا (انظر §2.2) | Activa la ubicación primero para mostrar los horarios de oración y el adhan | নামাজের সময় ও আজান দেখাতে আগে অবস্থান চালু করুন | نماز کے اوقات اور اذان دکھانے کے لیے پہلے مقام کی سروس فعال کریں | Si aad u aragto waqtiyada salaadda iyo adhanka, marka hore fur goobta | Aktifkan lokasi terlebih dahulu untuk menampilkan waktu shalat dan azan | Paganahin muna ang lokasyon upang ipakita ang mga oras ng panalangin at adhan ✎ | Namaz vakitlerini ve ezanı göstermek için önce konumu açın | بۆ پیشاندانی کاتەکانی نوێژ و بانگ، سەرەتا شوێن چالاک بکە | Sila aktifkan lokasi dahulu untuk memaparkan waktu solat dan azan |
| `reminders` | غير متاح حاليًا (انظر §2.2) | Recordatorios | স্মরণিকা | یاد دہانیاں | Xusuusinta | Pengingat | Mga Paalala | Hatırlatmalar | بیرخەرەوەکان ✎ | Peringatan |
| `arafah` | **متاح يوم المناسبة** (انظر §2.2) | Día de Arafah | আরাফাহ দিবস | یوم عرفہ | Maalinta Arafah ✎ | Hari Arafah | Araw ng Arafah | Arefe Günü | ڕۆژی عەرەفە | Hari Arafah |
| `ashura` | **متاح يوم المناسبة** (انظر §2.2) | Día de Ashura | আশুরা দিবস | یوم عاشورہ | Maalinta Ashura ✎ | Hari Asyura | Araw ng Ashura | Aşure Günü | ڕۆژی عاشوورا | Hari Asyura |

### 2.2 ما يصل إليه المستخدم الآن

بقراءة `lib/`: من المفاتيح الـ11 التي في الكود لا يصل إلى المستخدم الآن إلا **`delete`** (زر في حوار حذف مؤذن مخصص)، والباقي معرَّف في الكود لكن وصوله إلى الشاشة مقطوع:

| المفتاح | لماذا لا يظهر الآن |
|---|---|
| `Day` `Days` `twoDays` `hasPassed` | المستدعي الوحيد `CalculatingDateEventsWidget`، ولا يُثبَّت إلا داخل `AllCalculatingEventsWidget`، ولا يستدعي الأخيرَ موضعٌ في `lib/`. |
| `hijriNote` | في `AllCalculatingEventsWidget` نفسه. |
| `editHijriDay` | `CalenderSettings` لا يُثبَّت في أي شاشة. |
| `eidGreetingContent` `eidGreetingContent2` | المُسترجِع `eidGreetingContent` معرَّف ولا يُقرأ في أي موضع. |
| `pleaseActivateLocationFirstToShowAdhan` | `ActiveLocationOrPrayerWidget` لا يُثبَّت. |
| `reminders` | `NotificationManager` لا يُنشَأ في أي موضع في `lib/` أو `test/`. |

ويصل المفتاحان الآتيان من ملف البيانات إلى المستخدم الآن: `arafah` و`ashura` يومَ مناسبتِهما (9 ذو الحجة و10 محرّم) عنوانًا في متن تهنئة المناسبة (`ReminderEventBottomSheet`) التي يعرضها `ramadhanOrEidGreeting()` من `EventController.onInit` (`event_controller.dart:29-32`) ومن وحدة تحكم شريط القوائم (`menu_bar_controller.dart:139`)؛ ويُستدعى العرض بعد 20 ثانية من بدء وحدة المناسبات، مرة واحدة في اليوم (لم يُشاهد على جهاز).

اقترحت ترجمتها كلها مع ذلك، لأن قائمة السماح المؤقتة `_knownUndefined13` تُفرّغ في المرحلة ب-2 فيصبح كل مفتاح مستعمل ساكنًا — أو محمول من ملف بيانات — واجبَ التعريف في `ar` و`en`، ولأن هذه العناصر قد تُعاد إلى الشاشة لاحقًا فيظهر نص خامًا.

### 2.3 ملاحظات على هذه المفاتيح

- **`Day` ⚠ (قيد مزدوج):** المفتاح نفسه يُعرض وحده في حالة «يوم واحد» وبعد الرقم في حالة «11 أو أكثر». لا توجد صيغة واحدة تُجيز الحالين في اللغات التي تفرض جمعًا بعد العدد، فاعتُمدت صيغة الجمع في `en` و`es` («days»/«días») لأن حالة 11+ هي الغالبة على أيام السنة، مع قبول أن تظهر «days» وحدها في اليوم الواحد. البديل (المفرد) يُظهر «15 day» طوال السنة. الحل التام تعديل في الكود (إظهار الرقم 1 مع المفتاح، أو مفتاح مستقل للحالة) — خارج نطاق هذه المرحلة. وتنبيهٌ للمراجع: في `ar` و`en` فقط مفتاحان آخران بحروف صغيرة — `day` («اليوم» / «Day») و`days` («أيام» / «days») — من قائمة الـ54 (جدول §1.2) ولا يستعملهما كود حيّ، والخريطة حساسة لحالة الحرف فلا يقع `'Day'.tr` عليهما؛ فإن شاء المنفّذ وحّد الحرف في الكود بدل إضافة مفتاحين متقاربين — وهو تغيير في الكود خارج النطاق — ولاحظ أنّ «اليوم» عندي لا تصلح وحدها في العدّاد لأنها تفيد الحاضرَ أيضًا.
- **`delete`:** يطابق قيمة المفتاح الموجود `customAdhanDelete` في اللغات الـ11 كلها. بديل دون مفتاح جديد (تغيير في الكود، خارج النطاق): استعمال `customAdhanDelete` في `custom_adhan_section.dart:255`.
- **`reminders`:** عنوان إشعار؛ لا يوجد بين المفاتيح الـ13 اسم قناة (قنوات الإشعارات في `notifications_helper.dart` لا تمرّ بـ`.tr`). وفي `tr` قُدِّمت «Hatırlatmalar» — المتداولة لعنوان «Reminders» في الواجهات التركية بحسب علمي العام — لا جمع «Hatırlatıcı» المستعمل للمفتاح الموجود `reminder`.
- **`editHijriDay`:** المفتاح اسمه «تعديل اليوم» لكن الواجهة تضبط فرقًا بالأيام، فصيغت التسمية «ضبط التاريخ الهجري».
- **`hijriNote` و`eidGreetingContent` و`eidGreetingContent2`:** لا نص مصدر لها إطلاقًا؛ النص العربي والإنجليزي من تأليفي (§3.3).
- **`arafah` و`ashura` (أُضيفا إلى القائمة بتحديث الموجز 2026-12-05):** مصدرهما ملف بيانات — عمود `title` في `assets/json/religious_event.json` — لا نص حرفي في الكود، فلم يلتقطهما العدّ النمطي، وأُضيف إلى الحارس فحصٌ لكل `title` نصي في الملف (`dataEventTitles`). موضعُهما وعرضُهما في صفَّيهما أعلاه وفي §2.2، ومصطلحاهما في §3.3. وأُبقي ترتيبهما بعد المفاتيح الـ11 في الجداول كما في `_knownUndefined13`.

## 3. يحتاج مراجعة اصطلاح ديني

هذا أهم قسم في الملف. لا يُدَّعى فيه قطعية: المصطلحات الشرعية تختلف باختلاف البلد والمذهب، وما هنا اجتهاد مبني على ما أعرفه من اصطلاح متداول في تطبيقات المواقيت والقرآن ومواقع الفتوى بتلك اللغات، مع تدريج صريح لليقين. المصطلح الذي لم أعرفه ترجمته حرفيًا أو اقترضته وعلّمته **ج**.

### 3.1 المفاتيح الـ41 (من الـ54) التي فيها مصطلح شرعي

| المصطلح | المفاتيح | العدد |
|---|---|---|
| قضاء الصيام | `qadaDays`, `tapToSelectMissedDays`, `markAsFasted`, `markDayAsFastedConfirm`, `totalMissedDays`, `fastedDays`, `remainingQada`, `noMissedDays`, `tapCalendarToAddMissedDays`, `qadaSection`, `missedDay`, `fastedDay` | 12 |
| السحور | `suhoorReminder`, `suhoorTime`, `timeForSuhoor` | 3 |
| الإفطار | `iftarReminder`, `iftarTime`, `prepareForIftar` | 3 |
| الفجر والمغرب (في تذكيرَي السحور والإفطار) | `beforeFajr`, `beforeMaghrib` | 2 |
| العشر الأواخر | `lastTenNights` | 1 |
| الليالي الوتر | `lastTenNightsDesc` | 1 |
| ختمة القرآن | `quranSection`, `quranTracker`, `khatmas` | 3 |
| الجزء (الجُزء من القرآن) | `juz`, `completedJuz` | 2 |
| الصدقة | `sadaqahSection`, `sadaqahTracker`, `totalSadaqah`, `sadaqahDays`, `addSadaqah`, `recentSadaqah` | 6 |
| زكاة الفطر | `zakatSection`, `zakatCalculator`, `totalZakat`, `zakatNote` | 4 |
| الصاع | `pricePerPerson` | 1 |
| إمساكية رمضان | `timetableSection`, `ramadanTimetable` | 2 |
| اسم شهر رمضان | `ramadanNotifications` | 1 |
| **المجموع** | | **41** |

المفاتيح الـ13 الأخرى (من أصل 54) عامة لا اصطلاح فيها: `confirm`, `completed`, `notificationsSection`, `day`, `days`, `familyMembers`, `enterAmount`, `amount`, `note`, `optional`, `add`, `hijri`, `download`.

ملاحظة: «فترة النفس» مذكورة في الموجز كمثال، ولا مفتاح من الـ54 أو الـ13 يتعلق بها.

### 3.2 ما اعتُمد لكل مصطلح في كل لغة

الدرجة: **أ** متداول وأنا متيقن منه نسبيًا · **ب** مرجَّح · **ج** اقتراض/حرفي. «ورد» أو «متداول» تعني بحسب علمي العام، و«تحقَّق» وردت في نتائج بحث هذه الجلسة (§3.5).

| المصطلح | es | bn | ur | so | id | fil | tr | ku | ms |
|---|---|---|---|---|---|---|---|---|---|
| قضاء الصيام | **«qada» (días de qada / ayunos de qada)** (ب) — بديل مفهوم لغير المطلع: «ayunos pendientes» | **«কায়া» (কায়া রোজা)** (أ) — يُكتب أيضًا «কাজা»؛ وكلاهما متداول في بنغلاديش | **«قضا» (قضا کے روزے / قضا کے دن)** (أ) | **«Qada»** (ج) — لم أجد استعمالًا صوماليًا مؤكدًا؛ بديل وصفي مرشَّح: «soonkii la dayay» | **«Qadha» (Puasa Qadha / Hari Qadha)** (أ) — يُكتب أيضًا «qada» | **«Qada»** (ج) — اقتراض مباشر؛ بديل وصفي: «naligtaang pag-aayuno» | **«Kaza» (Kaza Oruçları / Kaza Günleri)** (أ) — «kaza orucu» هو المتداول | **«قەزا» (ڕۆژووی قەزا)** (أ) — يُستعمل أيضًا «کارەبار» | **«Qada» (Puasa Qada / Hari Qada)** (أ) — يُكتب أيضًا «qadha» في مصادر ماليزية |
| السحور | **«Suhoor»** (ب) — تُكتب أيضًا «Suhur» | **«সেহরি»** (أ) | **«سحری»** (أ) | **«Suhoor»** (ج) — اقتراض مباشر | **«Sahur»** (أ) | **«Sahur»** (ب) — ورد «Sahur / Suhoor» في مصادر فلبينية | **«Sahur»** (أ) | **«سەحوری»** (ب) — وردت في إعلان سوراني واحد فقط؛ بديل: «سحور» | **«Sahur»** (أ) |
| الإفطار | **«Iftar» (مذكَّر)** (أ) — قيمة المفتاح الموجود `ramadanMaghribName`؛ ويُستعمل مؤنثًا أيضًا | **«ইফতার»** (أ) — قيمة المفتاح الموجود `ramadanMaghribName` | **«افطار»** (أ) — قيمة المفتاح الموجود `ramadanMaghribName` | **«Iftarka»** (ب) — الملف الحالي يترجم الإفطار بـ«Furitaanka»؛ «Iftar» مفهوم لكنه اقتراض. بديل: «Furitaanka» | **«Buka Puasa»** (أ) — قيمة المفتاح الموجود؛ ويُستعمل «Iftar» أيضًا | **«Iftar»** (أ) — قيمة المفتاح الموجود | **«İftar»** (أ) — قيمة المفتاح الموجود | **«ئیفتار»** (أ) — قيمة المفتاح الموجود | **«Berbuka Puasa»** (أ) — قيمة المفتاح الموجود؛ ويُستعمل «Iftar» أيضًا |
| الفجر والمغرب (في تذكيرَي السحور والإفطار) | **«Fajr» / «Maghrib»** (أ) — قيم المفتاحين الموجودَين في الملف | **«ফজর» / «মাগরিব»** (أ) — قيم المفتاحين الموجودَين | **«فجر» / «مغرب»** (أ) — قيم المفتاحين الموجودَين | **«Fajr» / «Maghrib»** (ب) — قيم الملف؛ اقتراض | **«Subuh» / «Maghrib»** (أ) — قيم الملف، وهي المتداولة في تطبيقات المواقيت الإندونيسية | **«Fajr» / «Maghrib»** (ب) — قيم الملف؛ اقتراض | **«Fecr» / «Akşam»** (ب) — قيم الملف. وفي تطبيقات المواقيت التركية يُستعمل لتذكير السحور «İmsak» («İmsak'tan … dakika önce»): مرشَّح للتبديل | **«بەیانی» / «مەغریب»** (ب) — قيم الملف؛ و«بەیانی» تعني الصباح عمومًا | **«Subuh» / «Maghrib»** (أ) — قيم الملف |
| العشر الأواخر | **«Últimas diez noches»** (ب) — ترجمة حرفية مفهومة | **«শেষ দশ রাত»** (ب) — الأكثر تداولًا في بنغلاديش بالأيام: «রমজানের শেষ দশ দিন» | **«آخری عشرہ»** (أ) — التعبير المتداول في باكستان؛ والحرفي «آخری دس راتیں» | **«Toban Habeen ee U Dambeeya»** (ج) — ترجمة حرفية لم أتحقق من صياغتها | **«Sepuluh Malam Terakhir»** (أ) | **«Huling Sampung Gabi»** (ب) — ترجمة حرفية | **«Son On Gece»** (أ) — المتداول («Ramazan'ın son on gecesi») | **«دوا دە شەوی ڕەمەزان»** (ب) — كُتب «دە» بالحروف تجنّبًا لرقم داخل نص عربي | **«Sepuluh Malam Terakhir»** (أ) |
| الليالي الوتر | **«noches impares»** (ب) | **«বেজোড় রাত»** (ب) | **«طاق راتیں»** (أ) — متداول في التذكيرات الباكستانية | **«habeennada kisi ah»** (ج) — «kisi» = فردي في مصطلح الأعداد؛ لم أتحقق | **«malam ganjil»** (أ) — المتداول | **«mga gabi ng odd number»** (ج) — لم أعرف اصطلاحًا فلبينيًا؛ بديل مرشَّح: «gasuklay na gabi» | **«tek geceler»** (أ) — متداول («tek gecelere rastlaması») | **«شەوە تاکەکان»** (ب) — «تاک» = فردي؛ لم أتحقق | **«malam ganjil»** (أ) — المتداول |
| ختمة القرآن | **«Jatm»** (ب) — ورد «Jatm del Corán» و«hátam»؛ ويُكتب «Khatma». لم أجزم بصيغة الجمع فبقيت المفردة بعد العدد | **«খতম»** (أ) — متداول («কুরআন খতম»)، وتستعمله تطبيقات بنغالية («খতম ট্র্যাকার») | **«ختم» (ختم القرآن)** (أ) — متداول في باكستان | **«Khatam»** (ج) — اقتراض مباشر | **«Khatam» (Khatam Quran)** (أ) — متداول («khatam Quran») | **«Khatma»** (ب) — اقتراض شائع؛ لم أتحقق | **«Hatim» (Kur'an Hatmi)** (أ) — متداول («hatim indirmek»)؛ وله معنى آخر في المعاجم (الختان) لكن سياق بطاقة القرآن يحسمه | **«خەتم» (خەتمی قورئان)** (أ) — متداول في مواقع الفتوى الكردية | **«Khatam» (Khatam Quran)** (أ) — متداول («khatam Quran») |
| الجزء (الجُزء من القرآن) | **«Juz»** (ب) — يُكتب أيضًا «Yuz» | **«পারা»** (أ) — التقسيم المتداول («৩০ পারা»)؛ ويُستعمل «জুজ» في واجهات مثل Quran.com | **«پارہ»** (أ) — متداول في باكستان؛ بديل: «سپارہ» (أدبي) أو «جزء» | **«Juz'»** (ج) — اقتراض مباشر | **«Juz»** (أ) | **«Juz»** (ب) — اقتراض | **«Cüz»** (أ) — متداول في تركيا | **«جوز»** (ب) — ورد في موقع «قورئانی کوردی» («پێڕستی جوزئەكان»، «٣٠ جوز») | **«Juz»** (أ) — بديل: «juzuk» (الإملاء المعياري) |
| الصدقة | **«Sadaqa» (جمع «sadaqas»)** (ب) | **«সদকা»** (أ) | **«صدقہ»** (أ) | **«Sadaqo»** (أ) — كلمة صومالية متداولة | **«Sedekah»** (أ) | **«Sadaqah»** (ب) — اقتراض؛ و«kawanggawa» كلمة عامة للبر لا للصدقة الشرعية | **«Sadaka»** (أ) | **«سەدەقە»** (أ) | **«Sedekah»** (أ) |
| زكاة الفطر | **«Zakat al-Fitr» (مذكَّر)** (أ) — ورد في مصادر إسبانية؛ ويُكتب «Zakat ul-Fitr»؛ والجنس يختلف (el/la zakat) واعتُمد المذكَّر | **«ফিতরা»** (أ) — المتداول في بنغلاديش؛ والصيغة الرسمية «যাকাতুল ফিতর» / «সাদাকাতুল ফিতর» | **«فطرانہ»** (أ) — المتداول في باكستان؛ والصيغة الرسمية «زکوٰۃ الفطر» | **«Zakada Fitri»** (ج) — بُنيت على نمط «Ciida Fitri» في الملف؛ مصدر صومالي واحد يذكر «Zakatul Fitri – Zakada Afurka». بديل: «Zakada Afurka» | **«Zakat Fitrah»** (أ) — المتداول رسميًا (BAZNAS/Kemenag) | **«Zakat al-Fitr»** (أ) — ورد في مصدر رسمي فلبيني («Fitrah, or Zakat al-Fitr»)؛ بديل: «Fitrah» | **«Fitre»** (أ) — المتداول في تركيا؛ رسميًا «fıtır sadakası» | **«زەکاتی فیتر»** (أ) — ورد في فتاوى كردية | **«Zakat Fitrah»** (أ) — المتداول |
| الصاع | **«sa'» (Precio de un sa' de comida por persona)** (أ) — ورد «un sa'» في مصادر إسبانية (AboutIslam، دليل المصطلحات، MakkahLive) | **«সা'» (প্রতি ব্যক্তির জন্য এক সা' খাবারের মূল্য)** (أ) — المتداول في المواقع البنغالية («এক সা' খাদ্য»، «আধা সা'») | **«صاع» (فی فرد ایک صاع کی قیمت)** (أ) — متداول في الفقه الأردية («آدھا صاع گندم»، «ایک صاع»)؛ لم أتحقق منه بالبحث هذه المرة | **«sa'» (Qiimaha sa' cunto ah ee qof kasta)** (ج) — وردت «sa'» في ملخص نتيجة بحث صومالية بلا رابط («sa' tamatey ama sa' qamadi»)؛ والصياغة من وضعي | **«sha'» (Harga satu sha' makanan pokok per orang)** (ب) — تُكتب «sa'» أيضًا؛ ورد «1 sha' beras» في مصادر إندونيسية | **«sa'» (Presyo ng isang sa' ng pagkain bawat tao)** (ج) — لم أجد نصًّا فلبينيًا؛ اقتراض مباشر | **«sâ'» (Kişi başı bir sâ' fiyatı)** (أ) — «bir sâ'» في صفحة «Hadislerle İslâm» للديانة (قُرئت الصفحة)؛ وتُكتب «sa'» أيضًا | **«سەعێک» (نرخی سەعێک لە خواردن بۆ هەر کەس)** (ب) — وردت «فترە بە سەعێک» في نص كردي؛ والصياغة من وضعي | **«sa'» (Harga satu sa' makanan seorang)** (ب) — تُكتب «sha'» أيضًا؛ والمعيار المتداول في ماليزيا «satu gantang Baghdad»؛ لم أتحقق من استعمال «sa'» في نص ماليزي |
| إمساكية رمضان | **«Horario de Ramadán»** (ب) — حرفية؛ بديل: «Calendario de Ramadán» | **«রমজান ক্যালেন্ডার»** (ب) | **«رمضان کیلنڈر»** (ب) | **«Jadwalka Ramadaan»** (ب) | **«Jadwal Ramadhan»** (أ) | **«Iskedyul ng Ramadan»** (ب) | **«Ramazan İmsakiyesi»** (أ) — «İmsakiye» هو المصطلح التركي المتداول للمائدة نفسها (مقابل «إمساكية») | **«ڕۆژژمێری ڕەمەزان»** (ب) — «ڕۆژژمێر» = تقويم، كما في الملف؛ بديل: «خشتەی ڕەمەزان» | **«Jadual Ramadan»** (أ) |
| اسم شهر رمضان | **Ramadán** (أ) — يطابق المفتاح `Ramadan` في الملف | **রমজান** (أ) — يطابق المفتاح `Ramadan` في الملف | **رمضان** (أ) — يطابق المفتاح `Ramadan` في الملف | **Ramadaan** (أ) — يطابق المفتاح `Ramadan` في الملف | **Ramadhan** (أ) — يطابق المفتاح `Ramadan` في الملف | **Ramadan** (أ) — يطابق المفتاح `Ramadan` في الملف | **Ramazan** (أ) — يطابق المفتاح `Ramadan` في الملف | **ڕەمەزان** (أ) — يطابق المفتاح `Ramadan` في الملف | **Ramadan** (أ) — يطابق المفتاح `Ramadan` في الملف |

**حصيلة الدرجات** (13 مصطلحًا × 9 لغات = 117 خلية): أ = 74 · ب = 32 · ج = 11. (أُدرج «الصاع» فيها بعد حكم المنسّق.)

لكل لغة: `es` أ 5 / ب 8 / ج 0 · `bn` أ 10 / ب 3 / ج 0 · `ur` أ 12 / ب 1 / ج 0 · `so` أ 2 / ب 3 / ج 8 · `id` أ 12 / ب 1 / ج 0 · `fil` أ 3 / ب 7 / ج 3 · `tr` أ 12 / ب 1 / ج 0 · `ku` أ 6 / ب 7 / ج 0 · `ms` أ 12 / ب 1 / ج 0.

### 3.3 نصوص مؤلَّفة تحتاج اعتمادًا، ومصطلحا المناسبتين (من المفاتيح الـ13)

| المفتاح | ما اقترحتُه بالعربية | لماذا |
|---|---|---|
| `eidGreetingContent` | تقبل الله منا ومنكم، وعيدكم مبارك | صيغة تهنئة عيدة متعارفة لا نصّ شرعي؛ اقتُصرت على المأثور منها دون إطالة. |
| `eidGreetingContent2` | تقبل الله منا ومنكم، وعيد أضحى مبارك | مثلها، وتُختار تلقائيًا في أيام عيد الأضحى (10–13 ذو الحجة). |
| `hijriNote` | ملاحظة: التواريخ الهجرية تقديرية وقد تختلف بحسب رؤية الهلال في بلدك. | لا أثر لنص أصلي في الكود ولا في تاريخ Git. اقتُصرت على التنبيه إلى تقديرية التاريخ، ولم تُذكر طريقة التعديل اليدوي لأن واجهتها (`CalenderSettings`) غير مثبَّتة اليوم. |
| `pleaseActivateLocationFirstToShowAdhan` | يرجى تفعيل تحديد الموقع أولًا لإظهار مواقيت الصلاة والأذان | صيغت على نمط المفتاح الموجود `activeLocationPlease`. المفتاح اسمه «لإظهار الأذان»، وأضيفت المواقيت لأنها المقصود عمليًا. |
| `editHijriDay` | ضبط التاريخ الهجري | انظر §2.3. |
| `reminders` | التذكيرات | عنوان إشعار جمع؛ والمفتاح الموجود `reminder` مفرد. |
| `hasPassed` | مضى موعده | صيغت بصيغة «مضى + موعده» لتصلح مع كل أسماء المناسبات ذكرًا وأنثى. |

والمفاتيح الستة الباقية (`Day`, `Days`, `twoDays`, `delete`, `arafah`, `ashura`) بسيطة، وحاشيتها في §2.3. وفي المفاتيح الـ13 ثلاثة تُعدّ دينية المضمون لا المصطلح: `eidGreetingContent` و`eidGreetingContent2` (صيغة تهنئة) و`hijriNote` (خبر عن التقويم).

**مصطلحا المناسبتين `arafah` و`ashura` في اللغات التسع:** نصُّهما بالعربية والإنجليزية **من تسمية المنسّق** («يوم عرفة» و«يوم عاشوراء»)، فليسا مؤلَّفَين هنا؛ واللغات التسع ترجمت بهما. الدرجات على مقياس §3.2:

| المصطلح | es | bn | ur | so | id | fil | tr | ku | ms |
|---|---|---|---|---|---|---|---|---|---|
| يوم عرفة | **«Día de Arafah»** (ب) — يطابق المفتاح الموجود `arafahReminder` («día de Arafah»)؛ لم أتحقق منه بالبحث، ويُكتب «Arafat» أيضًا | **«আরাফাহ দিবস»** (ب) — يطابق المفتاح الموجود؛ ويُكتب أيضًا «আরাফাত দিবস» | **«یوم عرفہ»** (أ) — يطابق المفتاح الموجود، وهو التعبير المتداول | **«Maalinta Carafa»** (ب) — ورد في مصدرين صوماليين («Soonka Maalinta Carafa»)؛ ويخالف إملاء المفتاح الموجود («Maalinta Arafah») | **«Hari Arafah»** (أ) — يطابق المفتاح الموجود («hari Arafah») | **«Araw ng Arafah»** (ب) — يطابق المفتاح الموجود؛ اقتراض | **«Arefe Günü»** (أ) — «Arefe günü» هو التعبير التركي القياسي لهذا اليوم، ويطابق المفتاح الموجود | **«ڕۆژی عەرەفە»** (ب) — يطابق المفتاح الموجود؛ لم أتحقق منه بالبحث | **«Hari Arafah»** (أ) — يطابق المفتاح الموجود |
| يوم عاشوراء | **«Día de Ashura»** (أ) — يطابق المفتاح الموجود `reminderToFastAshura` («Ashura») | **«আশুরা দিবস»** (أ) — يطابق المفتاح الموجود («আশুরা») | **«یوم عاشورہ»** (أ) — يطابق المفتاح الموجود («عاشورہ») | **«Maalinta Cashuura»** (أ) — ورد في مصادر إسلامية صومالية متعددة («Soonka Maalinta Cashuura» / «Caashuuraa»)؛ ويخالف إملاء المفتاح الموجود («Ashura») | **«Hari Asyura»** (أ) — يطابق المفتاح الموجود («Asyura») | **«Araw ng Ashura»** (ب) — يطابق المفتاح الموجود؛ اقتراض | **«Aşure Günü»** (أ) — «Aşure günü» قياسي في تركيا، ويطابق المفتاح الموجود («Aşure») | **«ڕۆژی عاشوورا»** (ب) — يطابق المفتاح الموجود («عاشوورا»)؛ لم أتحقق منه بالبحث | **«Hari Asyura»** (أ) — يطابق المفتاح الموجود («Asyura») |

درجاتهما (18 خلية): أ = 11 · ب = 7 · ج = 0. ملاحظة للمنسّق: في `so` صار للمفتاحين الجديدين إملاء صومالي («Carafa»، «Cashuura») يخالف إملاء المفتاحين الموجودين في الملف (`arafahReminder`: «Maalinta Arafah»، و`reminderToFastAshura`: «Ashura»)؛ فإن أراد التوحيد فليوحّد أحدهما مع الآخر.

### 3.4 ترتيب المراجعة بحسب اللغة

| اللغة | الثقة العامة | أول ما يُراجع |
|---|---|---|
| `so` | **منخفضة** | المصطلحات الشرعية كلها تقريبًا (ج): القضاء، السحور، الختمة، الجزء، زكاة الفطر، الليالي الوتر، العشر، الصاع؛ وصياغة الجُمل عمومًا. يُستحسن عارض ناطق. واسمَا المناسبتين الجديدان (`Maalinta Carafa` و`Maalinta Cashuura`) تخالف إملاء المفتاحين الموجودين `arafahReminder` و`reminderToFastAshura`، فيُوحَّد بينهما أو يُعدَّل. |
| `ku` | متوسطة | تحقَّق منها: قەزا، خەتم، جوز، زکاتی فیتر. وتبقى مرجَّحة: سەحوری، العشر، الليالي الوتر، الإمساكية، وكلمة «التذكير» (الملف يستعمل ثلاث صيغ: بیرهێنان / بیرخەرەوە / بیرخستنەوە). |
| `fil` | متوسطة | القضاء (ج)، الليالي الوتر (ج)، الصاع (ج)، والاقتراضات عمومًا (Khatma, Juz, Arafah, Ashura). |
| `es` | متوسطة–عالية | القضاء (ب)، jatm (ب)، Juz (ب)، Suhoor (ب)، وجنس «zakat/iftar». |
| `bn` | عالية | إملاء القضاء (কায়া / কাজা)، و«পারা» مقابل «জুজ». |
| `ur` | عالية | «پارہ» مقابل «سپارہ / جزء»، و«آخری عشرہ» مقابل «آخری دس راتیں». |
| `id` `ms` `tr` | عالية | في `tr` فقط: «Fecr» مقابل «İmsak» في تذكير السحور. |

### 3.5 ما ورد في نتائج البحث هذه الجلسة (استئناس لا حجة)

شُغِّل بحثٌ سريع للمصطلحات الأقل يقينًا. هذه روابط ما ورد؛ اقتُصر على ما جاء في ملخصات النتائج، ولم تُقرأ الصفحات كاملة. وأُضيفت في الجولة الثانية (2026-12-05) مصطلحات «الصاع» ويومَي عرفة وعاشوراء.

| اللغة | المصطلح | ما ورد في نتيجة البحث | الرابط |
|---|---|---|---|
| `es` | الختمة | «Jatm del Corán» مقال بهذا العنوان | <https://es.wikishia.net/view/Jatm_del_Cor%C3%A1n> |
| `es` | الختمة | «… completar la lectura del Corán (hátam)» | <https://islamqa.info/es/answers/37683> |
| `es` | زكاة الفطر | «Zakat al-Fitr» / «La Zakat al Fitr» | <https://aboutislam.net/es/zakat-al-fitr-lo-que-necesitas-saber> |
| `es` | زكاة الفطر | «La Zakat al Fitr» (مؤنث) | <https://humanappeal.es/noticias/2026/ramadan-2026-zakat-al-fitr> |
| `es` | السحور والإفطار | «Ayuno, Taraweeh, Suhoor e Iftar» | <https://makkahlive.net/es/ramadan> |
| `bn` | قضاء الصيام | «কায়া রোজার নিয়ত»، و«সেহরির মধ্যে» | <https://www.teachers.gov.bd/blog/details/703528> |
| `bn` | قضاء الصيام | «রোজার কাজা … কাজা মানে একটি রোজার বদলে একটি» | <https://www.prothomalo.com/religion/islam/> |
| `bn` | زكاة الفطر | «রোয়া ও সাদাকাতুল ফিতর» | <https://www.alkawsar.com/bn/article/3737> |
| `bn` | زكاة الفطر | «রোজার ফিতরা» | <https://www.jagonews24.com/religion/news/666950> |
| `bn` | الجزء | «কুরআনের ৩০ পারার নাম» | <https://taqwa.bd/quraner-30-parar-nam-bangla> |
| `bn` | الجزء | الواجهة تعرض «জুজ» و«পারা» معًا | <https://quran.com/bn/al-baqarah/214/translation/bn-taisirul-quran> |
| `bn` | الختمة | تطبيق فيه «কুরআন ৩০ জুজ» و«খতম ট্র্যাকার» | <https://play.google.com/store/apps/details?id=com.muslimora.app&hl=bn> |
| `fil` | السحور والإفطار | «Sahur / Suhoor», «Iftar», «mag-ayuno» | trykaiwa.com — «Eid & Ramadan Phrases in Filipino» (دون رابط كامل) |
| `fil` | زكاة الفطر | «Fitrah, or Zakat al-Fitr» | bangsamoro.gov.ph — «Giving Fitrah: Why it matters in faith and social cohesion» (دون رابط كامل) |
| `id` | قضاء الصيام وزكاة الفطر | «Zakat Fitrah, Qadha, Fidyah dan Kafarat» | <https://kepri.kemenag.go.id/page/det/rapat-penyusunan-juknis-ketentuan-zakat-maal-zakat-fitrah-qadha-fidyah-dan-kafarat-puasa-ramadhan-1443-h-2022-m> |
| `id` | زكاة الفطر | «Zakat Fitrah» | <https://baznas.go.id/zakatfitrah> |
| `ms` | قضاء الصيام | «Puasa Qadha» | <https://shafiqolbu.wordpress.com/2011/09/14/puasa-qadha> |
| `ms` | قضاء الصيام | «… mengganti (qada)» | <https://e-penerbitan.jawhar.gov.my/ManualPengurusan/Sumber-Am/MP-Fidyah-dan-Kaffarah.pdf> |
| `ku` | الجزء | «پێڕستی جوزئەكان» — «٣٠ جوز، ٦٠ حیزب و ٢٤٠ ڕوبع» | <https://qurankurdish.com/juz> |
| `ku` | قضاء الصيام | «قەزا کردنەوە و کەفارەت و فیدیەى ڕۆژوو» | <https://walamakan.com/Besh-70> |
| `ku` | الختمة | «حکمی خەتمی قورئان» | <https://ferdaws.net/prsiyar-single.php?prsid=1199> |
| `ku` | الختمة | «حوكمی خوێندنی دوعای خەتمى قورئان» | <https://walamakan.com/898> |
| `ku` | السحور | «سەحوری تایبەت» (إعلان مطعم — دليل ضعيف) | <https://www.facebook.com/61584088224932/videos/1399788664690894> |
| `so` | زكاة الفطر | «… sakada (Zakatul Fitri) – Zakada Afurka» | صفحة «SiiradaRasuulkaMuhammedScw» على فيسبوك (دون رابط كامل) |
| `en` | القضاء والختمة | تطبيق مواقيت يستعمل «Khatma» و«Qada» بالإنجليزية | <https://apps.apple.com/do/app/edine-quran-prayer/id6761356255> |
| `so` | يوم عرفة | «Fadliga Soonka Maalinta Carafa»، و«Maalinta Carafa» | <https://www.facebook.com/Salaamsomalibank/posts/fadliga-soonka-maalinta-carafa-rasuulka-%EF%B7%BA-waxaa-la-weydiiyay-soonka-maalinta-car/653171593519318> · <https://www.nisafoundation.ca/so/blog/recommended-acts-for-arafah-day> |
| `so` | يوم عاشوراء | «Fadliga Soonka Maalinta Cashuura»، «Soonka Maalinta Caashuuraa»، «Maalinta Caashuura» | <https://wajibad.wordpress.com/2015/10/15/fadliga-soomka-maalinta-cashuura> · <https://d1.islamhouse.com/data/so/ih_articles/single/so_soonka_caashuura_iyo_fadligeeda.pdf> · <https://somalitalk.com/2010/12/14/cashuura-maalin-mudan-in-la-xasuusto> |
| `so` | الصاع | «sa' tamatey ama sa' qamadi»، «qof kasta oo haysata sa'» | دون رابط كامل (ملخص نتيجة بحث فقط) |
| `es` | الصاع | «La cantidad de un Sa'»، «la medida de un sa' … por cada musulmán»، «Un sa' de grano» | <https://aboutislam.net/es/zakat-al-fitr-lo-que-necesitas-saber> · <https://terminologyenc.com/es/browse/term/6420> · <https://makkahlive.net/es/guides/zakat-al-fitr> |
| `tr` | الصاع | «arpadan bir sâ' miktarı»، «bir sa' verirdik» | <https://hadislerleislam.diyanet.gov.tr/sayfa.php?CILT=2&SAYFA=448> (قُرئت الصفحة) |
| `bn` | الصاع | «এক সা' খাদ্য»، «আধা সা'» | <https://jamaat-e-islami.org/news-details.php?category=5&news=7936> · <https://www.teachers.gov.bd/blog/details/703445?page=2109&fitra-dewar-upkarita-oo-karn> · <https://www.banglanews24.com/islam/news/bd/1642615.details> |
| `id` `ms` | الصاع | «satu sa' (sha') makanan pokok»، و«1 sha' beras»؛ وفي ماليزيا «satu gantang Baghdad» | دون رابط كامل (ملخص نتيجة بحث فقط) |
| `ku` | الصاع | «فترە بە سەعێک لە خورما، گەنم…» | <https://www.facebook.com/photo.php?fbid=837111779978600&set=a.249675297383363&id=100070226834027> |

## 4. ملاحظات التنسيق للمرحلة ب-2

التزامات على منفّذ المرحلة ب-2 بعد الاعتماد؛ لم يُنفَّذ منها شيء الآن.

### 4.1 الشكل الحالي (مُقاسًا مباشرةً من الملفات الـ11 عند إعداد هذا الملف)

| الخاصية | القيمة الملتزمة |
|---|---|
| المسافة البادئة | مسافتان للحقول، و`{`/`}` للكائن؛ لا TAB |
| نهاية السطر | `LF` فقط |
| نهاية الملف | سطر جديد واحد بعد `}` بلا سطر فارغ إضافي؛ ولا أسطر فارغة داخل الملف |
| الترميز | UTF-8 خام بلا تهريب `\uXXXX` (أي `ensure_ascii=False`)؛ يبدأ بـ`{` في السطر 1 وينتهي بـ`}` |
| البنية | مسطّحة؛ كل مفتاح حقيقي قيمته نص. المفاتيح الوصفية `@key` قيمتها كائنات (بقايا ARB)؛ المحمِّل يمرّ على كل المفاتيح ويحوّل قيمة كل منها إلى نص بقوة (`value.toString()` — `dependency_inj.dart:19-22`)، فتُخزَّن هذه بتمثيل نصي للكائن ولا يستعملها الكود لأنها ليست مفاتيح ترجمة |

### 4.2 مواضع الإدراج (بترتيب `ar.json` نفسه)

1. **كتلة الـ53 مفتاحًا** (الـ54 ما عدا `download`): في **التسع** لغات فقط (موجودة أصلًا في `ar` و`en`)، بين عنصر `"@skip": { … }` وعنصر `"reset"` — المقابل لموضعها في `ar.json:702-971` (من `"qadaDays"` في السطر 702 إلى نهاية وصف `"@hijri"`؛ وآخر مفتاح حقيقي فيها `"hijri"` في السطر 967). تحقَّق عند التنفيذ أن `reset` لا يزال يلي `@skip` في كل ملف (كذلك هو اليوم).
2. **`download`**: في التسع، بعد عنصر `"@stopAdhan": { … }` وقبل `"feedbackSendNote"` — المقابل لـ`ar.json:1078`.
3. **المفاتيح الـ13 الجديدة** (الـ11 من الكود + `arafah` و`ashura` من `assets/json/religious_event.json`): في **الـ11 كلها** بما فيها `ar` و`en` (غائبة عنهما أيضًا). المقترح: كتلة واحدة في نهاية الملف بعد `"qiblaSemanticsAligned"` (بتغيير فاصلة الأخير)، بالترتيب نفسه في كل الملفات: الـ11 بترتيب جدول §2.1، ثم `arafah`، ثم `ashura` (ترتيب `_knownUndefined13` في الموجز)؛ أو موضع آخر يختاره المنفّذ بشرط توحيد الترتيب في الـ11. ولا تُمسّ قيم `title` في ملف البيانات نفسها، فهي تُستعمل مفاتيحَ للبحث عن القيم.
4. **`@key` الوصفية**: لا تُضاف للتسع؛ فهي ليست مفاتيح ترجمة ولا يستعملها الكود (والمحمِّل يخزّن تمثيلها النصي فقط)، والملفات التسع لا تملك وصفًا لكل مفتاح أصلًا. فإن أُضيفت فبنمط `ar`/`en`: `"@key": {"type": "text", "placeholders": {}}` بعد المفتاح مباشرة.
5. **لا تغيير في قيم `ar` و`en` للـ54**: هما المصدر. وأي تعديل يعتمده المراجع على نصهما يُثبَّت في هذا الملف أولًا ثم يُطبَّق في الملفين.
6. **قيم `ar` و`en` للمفاتيح الـ13**: تُكتب كما هي في عمودَي `ar` و`en` من جدول §2.1 بعد الاعتماد (وهي مؤلَّفة للمفاتيح الـ11، ومن تسمية المنسّق للمفتاحَين).

### 4.3 قواعد كتابة القيم

- لا تهريب ولا علامات اتجاه (RLM/LRM) داخل القيم؛ النصوص العربية والأردية والكردية تُخزَّن بالترتيب المنطقي كما هي.
- علامة الاقتباس في القيم المقترحة هي ASCII `'` كما في الملفات الحالية (`Kur'an`, `Qur'aan`, `Juz'`). ولا قيمة مقترحة تحتوي `"` أو `\` أو `@` أو `|` أو أسطر جديدة (تم التحقق من ذلك آليًا عند إعداد هذا الملف).
- ثلاث نصوص تُعرض مركَّبة من أجزاء (`beforeFajr`، `beforeMaghrib`، `markDayAsFastedConfirm`) ونص بعد عدد (`khatmas`)؛ تُراجع على الجهاز في اللغات التسع، وبخاصة `ur` و`ku` لاتجاهها.
- بعد الإدراج: يُعاد التحقق بأن كل ملف JSON صالح، وبأن ترتيب المفاتيح متطابق في التسع، ثم `flutter test test/locale_keys_parity_test.dart` (ملف حارس المرحلة أ) بعد تفريغ قائمتي السماح.
- تُستعمل سكربت مؤقتة خارج المستودع تكتب إلى ملف مؤقت أولًا، ثم يُتحقق آليًا من أن بقية الملف لم تتغير (كما في الموجز).

### 4.4 اقتراح لآلية الاعتماد

- يعبّر المراجع عن الاعتماد لكل **لغة على حدة** (مثلًا: «أعتمد es، bn، tr…») أو لكل مفتاح؛ ويعدّل الخلية نفسه إن أراد صياغة أخرى.
- لا تُدمج إلا الخلايا المعتمدة. ما بقي بلا اعتماد يبقى في قائمة السماح المؤقتة إلى أن يُحسم.
