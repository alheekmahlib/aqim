# الإصلاح 04 — المرحلة ب-1: اقتراح أسماء الدول باللغات العشر (للمراجعة فقط)

> **اقتراح غير مُطبَّق.** لم تُمسّ `assets/locales/*.json` ولا أي ملف في `lib/`، ولا تُدمج ترجمة قبل اعتماد صاحب التطبيق صراحةً (المرحلة ب-2، القرار 6).
> **أُعدّ:** 2026-12-05 · **المرجع:** موجز الإصلاح 04 `docs/plans/2026-12-04-fixes-04-country-names-translation.md` (المرحلة ب-1، القرار 7) · **المسودة الآلية:** `~/.cache/aqim-sdd/country_names_translations.json` (البنية `{CODE: {lang: name}}`؛ القيم نفسها وبه الترتيب نفسه، بلا علامات).

## 0. الأرقام

| البند | العدد |
|---|---|
| مداخل `assets/json/madhabV2.json` | 184 |
| أسماء إنجليزية فريدة فيه | 183 |
| رموز فريدة (`US` و`AE` مكرران، وKarachi بلا رمز) | 181 |
| صفوف الجدول بعد الدمج (صف لكل رمز، وأول مدخل يفوز) | 182 (181 رمزًا + Karachi) |
| خلايا اللغات (182 × 10) | 1820 |
| خلايا من CLDR | 1810 |
| خلايا يدوية (صف Karachi) | 10 |

## 1. مصدر كل عمود

| العمود | المصدر |
|---|---|
| `ar` | المصدر: CLDR 49.0.0، النسخة `ar` |
| `bn` | المصدر: CLDR 49.0.0، النسخة `bn` |
| `es` | المصدر: CLDR 49.0.0، النسخة `es` |
| `fil` | المصدر: CLDR 49.0.0، النسخة `fil` (الملاحظة 2) |
| `id` | المصدر: CLDR 49.0.0، النسخة `id` |
| `ku` | المصدر: CLDR 49.0.0، النسخة `ckb` — **الكردية السورانية بحروف عربية** (الملاحظة 1) |
| `ms` | المصدر: CLDR 49.0.0، النسخة `ms` |
| `so` | المصدر: CLDR 49.0.0، النسخة `so` |
| `tr` | المصدر: CLDR 49.0.0، النسخة `tr` |
| `ur` | المصدر: CLDR 49.0.0، النسخة `ur` |
| صف Karachi (الأعمدة العشرة كلها) | **يدوي** — لا يغطيه CLDR (الملاحظة 6) |

- المصدر: حزمة `cldr-localenames-full@49.0.0` (Unicode Consortium، رخصة Unicode-3.0)، الملف `main/<locale>/territories.json`؛ وهي مطابقة بايتًا ببايت لملفات المستودع الرسمي `unicode-org/cldr-json` بالوسم `49.0.0`.
- الاسم المأخوذ هو **الاسم القياسي** في CLDR (المفتاح المجرد، لا صيغة `-alt-short` ولا `-alt-variant`)، عملاً بالقرار 7.
- الخلية المنتهية بـ**«(يدوي)»** ترجمة بشرية لا مصدر لها في CLDR؛ وكل ما عداها مأخوذ حرفيًا من CLDR.

## 2. الجدول (مرتّب أبجديًا بالاسم الإنجليزي كما في الملف)

| الاسم الإنجليزي | الرمز | ar (CLDR 49.0.0) | bn (CLDR 49.0.0) | es (CLDR 49.0.0) | fil (CLDR 49.0.0) | id (CLDR 49.0.0) | ku = ckb (CLDR 49.0.0) | ms (CLDR 49.0.0) | so (CLDR 49.0.0) | tr (CLDR 49.0.0) | ur (CLDR 49.0.0) |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Afghanistan | AF | أفغانستان | আফগানিস্তান | Afganistán | Afghanistan | Afganistan | ئەفغانستان | Afghanistan | Afgaanistaan | Afganistan | افغانستان |
| Albania | AL | ألبانيا | আলবেনিয়া | Albania | Albania | Albania | ئەڵبانیا | Albania | Albaaniya | Arnavutluk | البانیہ |
| Algeria | DZ | الجزائر | আলজেরিয়া | Argelia | Algeria | Aljazair | جەزایر | Algeria | Aljeeriya | Cezayir | الجیریا |
| Angola | AO | أنغولا | অ্যাঙ্গোলা | Angola | Angola | Angola | ئەنگۆلا | Angola | Angoola | Angola | انگولا |
| Anguilla | AI | أنغويلا | অ্যাঙ্গুইলা | Anguila | Anguilla | Anguilla | ئانگویلا | Anguilla | Anguula | Anguilla | انگوئیلا |
| Antigua and Barbuda | AG | أنتيغوا وبربودا | অ্যান্টিগুয়া ও বারবুডা | Antigua y Barbuda | Antigua & Barbuda | Antigua dan Barbuda | ئانتیگوا و باربودا | Antigua dan Barbuda | Antigua & Barbuuda | Antigua ve Barbuda | انٹیگوا اور باربودا |
| Argentina | AR | الأرجنتين | আর্জেন্টিনা | Argentina | Argentina | Argentina | ئەرژەنتین | Argentina | Arjentiina | Arjantin | ارجنٹینا |
| Armenia | AM | أرمينيا | আর্মেনিয়া | Armenia | Armenia | Armenia | ئەرمەنستان | Armenia | Armeeniya | Ermenistan | آرمینیا |
| Aruba | AW | أروبا | আরুবা | Aruba | Aruba | Aruba | ئارووبا | Aruba | Aruba | Aruba | اروبا |
| Australia | AU | أستراليا | অস্ট্রেলিয়া | Australia | Australia | Australia | ئوسترالیا | Australia | Awstaraaliya | Avustralya | آسٹریلیا |
| Austria | AT | النمسا | অস্ট্রিয়া | Austria | Austria | Austria | نەمسا | Austria | Awsteriya | Avusturya | آسٹریا |
| Azerbaijan | AZ | أذربيجان | আজারবাইজান | Azerbaiyán | Azerbaijan | Azerbaijan | ئازەربایجان | Azerbaijan | Asarbajan | Azerbaycan | آذربائیجان |
| Bahamas | BS | جزر البهاما | বাহামা দ্বীপপুঞ্জ | Bahamas | Bahamas | Bahama | بەھاما | Bahamas | Bahaamas | Bahamalar | بہاماس |
| Bahrain | BH | البحرين | বাহারিন | Baréin | Bahrain | Bahrain | بەحرەین | Bahrain | Baxreyn | Bahreyn | بحرین |
| Bangladesh | BD | بنغلاديش | বাংলাদেশ | Bangladés | Bangladesh | Bangladesh | بەنگلادیش | Bangladesh | Bangaladhesh | Bangladeş | بنگلہ دیش |
| Barbados | BB | بربادوس | বার্বাডোজ | Barbados | Barbados | Barbados | باربادۆس | Barbados | Baarbadoos | Barbados | بارباڈوس |
| Belarus | BY | بيلاروس | বেলারুশ | Bielorrusia | Belarus | Belarus | بیلاڕووس | Belarus | Belarus | Belarus | بیلاروس |
| Belgiums | BE | بلجيكا | বেলজিয়াম | Bélgica | Belgium | Belgia | بەلژیک | Belgium | Biljam | Belçika | بیلجیم |
| Belize | BZ | بليز | বেলিজ | Belice | Belize | Belize | بەلیز | Belize | Beliis | Belize | بیلائز |
| Benin | BJ | بنين | বেনিন | Benín | Benin | Benin | بێنین | Benin | Biniin | Benin | بینن |
| Bhutan | BT | بوتان | ভুটান | Bután | Bhutan | Bhutan | بووتان | Bhutan | Buutan | Butan | بھوٹان |
| Bolivia | BO | بوليفيا | বলিভিয়া | Bolivia | Bolivia | Bolivia | بۆلیڤیا | Bolivia | Boliifiya | Bolivya | بولیویا |
| Bosnia-Herzegovina | BA | البوسنة والهرسك | বসনিয়া ও হার্জেগোভিনা | Bosnia y Herzegovina | Bosnia and Herzegovina | Bosnia dan Herzegovina | بۆسنیا و ھەرزەگۆڤینا | Bosnia dan Herzegovina | Boosniya & Harsegofina | Bosna-Hersek | بوسنیا اور ہرزیگووینا |
| Botswana | BW | بوتسوانا | বতসোয়ানা | Botsuana | Botswana | Botswana | بۆتسوانا | Botswana | Botuswaana | Botsvana | بوتسوانا |
| Brazil | BR | البرازيل | ব্রাজিল | Brasil | Brazil | Brasil | برازیل | Brazil | Baraasiil | Brezilya | برازیل |
| British Virgin Islands | VG | جزر فيرجن البريطانية | ব্রিটিশ ভার্জিন দ্বীপপুঞ্জ | Islas Vírgenes Británicas | British Virgin Islands | Kepulauan Virgin Britania Raya | دوورگەکانی ڤیرجنی بەریتانیا | Kepulauan Virgin British | Biritish Farjin Island | Britanya Virjin Adaları | برٹش ورجن آئلینڈز |
| Bulgaria | BG | بلغاريا | বুলগেরিয়া | Bulgaria | Bulgaria | Bulgaria | بولگاریا | Bulgaria | Bulgaariya | Bulgaristan | بلغاریہ |
| Burkina Faso | BF | بوركينا فاسو | বুরকিনা ফাসো | Burkina Faso | Burkina Faso | Burkina Faso | بورکینافاسۆ | Burkina Faso | Burkiina Faaso | Burkina Faso | برکینا فاسو |
| Burundi | BI | بوروندي | বুরুন্ডি | Burundi | Burundi | Burundi | بوروندی | Burundi | Burundi | Burundi | برونڈی |
| Cambodia | KH | كمبوديا | কম্বোডিয়া | Camboya | Cambodia | Kamboja | کەمبۆدیا | Kemboja | Kamboodiya | Kamboçya | کمبوڈیا |
| Cameroon | CM | الكاميرون | ক্যামেরুন | Camerún | Cameroon | Kamerun | کامیرۆن | Cameroon | Kaameruun | Kamerun | کیمرون |
| Canada | CA | كندا | কানাডা | Canadá | Canada | Kanada | کەنەدا | Kanada | Kanada | Kanada | کینیڈا |
| Cayman Islands | KY | جزر كايمان | কেম্যান দ্বীপপুঞ্জ | Islas Caimán | Cayman Islands | Kepulauan Cayman | دوورگەکانی کایمان | Kepulauan Cayman | Cayman Islands | Cayman Adaları | کیمین آئلینڈز |
| Central African Republic | CF | جمهورية أفريقيا الوسطى | মধ্য আফ্রিকান প্রজাতন্ত্র | República Centroafricana | Central African Republic | Republik Afrika Tengah | کۆماری ئەفریقای ناوەڕاست | Republik Afrika Tengah | Jamhuuriyadda Afrikada Dhexe | Orta Afrika Cumhuriyeti | وسط افریقی جمہوریہ |
| Chad | TD | تشاد | চাদ | Chad | Chad | Chad | چاد | Chad | Jaad | Çad | چاڈ |
| Chile | CL | تشيلي | চিলি | Chile | Chile | Cile | چیلی | Chile | Jili | Şili | چلی |
| China | CN | الصين | চীন | China | China | Tiongkok | چین | China | Shiinaha | Çin | چین |
| Colombia | CO | كولومبيا | কলম্বিয়া | Colombia | Colombia | Kolombia | کۆلۆمبیا | Colombia | Koloombiya | Kolombiya | کولمبیا |
| Congo | CG | الكونغو - برازافيل | কঙ্গো - ব্রাজাভিল | Congo | Congo - Brazzaville | Kongo - Brazzaville | کۆنگۆ برازاڤیل | Congo - Brazzaville | Kongo | Kongo - Brazavil | کانگو - برازاویلے |
| Costa Rica | CR | كوستاريكا | কোস্টারিকা | Costa Rica | Costa Rica | Kosta Rika | کۆستاریکا | Costa Rica | Costa Rica | Kosta Rika | کوسٹا ریکا |
| Croatia | HR | كرواتيا | ক্রোয়েশিয়া | Croacia | Croatia | Kroasia | کرۆواتیا | Croatia | Korweeshiya | Hırvatistan | کروشیا |
| Cuba | CU | كوبا | কিউবা | Cuba | Cuba | Kuba | کووبا | Cuba | Kuuba | Küba | کیوبا |
| Cyprus | CY | قبرص | সাইপ্রাস | Chipre | Cyprus | Siprus | قیبرس | Cyprus | Qubrus | Kıbrıs | قبرص |
| Czech Republic | CZ | التشيك | চেকিয়া | Chequia | Czechia | Ceko | کۆماری چیک | Czechia | Jekiya | Çekya | چیکیا |
| Democratic Republic Congo | CD | الكونغو - كينشاسا | কঙ্গো-কিনশাসা | República Democrática del Congo | Congo - Kinshasa | Kongo - Kinshasa | کۆنگۆ کینشاسا | Congo - Kinshasa | Jamhuuriyadda Dimuquraadiga Kongo | Kongo - Kinşasa | کانگو - کنشاسا |
| Denmark | DK | الدانمرك | ডেনমার্ক | Dinamarca | Denmark | Denmark | دانمارک | Denmark | Denmark | Danimarka | ڈنمارک |
| Djibouti | DJ | جيبوتي | জিবুতি | Yibuti | Djibouti | Jibuti | جیبووتی | Djibouti | Jabuuti | Cibuti | جبوتی |
| Dominica | DM | دومينيكا | ডোমিনিকা | Dominica | Dominica | Dominika | دۆمینیکا | Dominica | Dominika | Dominika | ڈومنیکا |
| Dominican Republic | DO | جمهورية الدومينيكان | ডোমেনিকান প্রজাতন্ত্র | República Dominicana | Dominican Republic | Republik Dominika | کۆماری دۆمینیکا | Republik Dominica | Jamhuuriyaddda Dominika | Dominik Cumhuriyeti | جمہوریہ ڈومينيکن |
| Ecuador | EC | الإكوادور | ইকুয়েডর | Ecuador | Ecuador | Ekuador | ئیکوادۆر | Ecuador | Ikuwadoor | Ekvador | ایکواڈور |
| Egypt | EG | مصر | মিশর | Egipto | Egypt | Mesir | میسر | Mesir | Masar | Mısır | مصر |
| El Salvador | SV | السلفادور | এল সালভেদর | El Salvador | El Salvador | El Salvador | ئێلسالڤادۆر | El Salvador | El Salfadoor | El Salvador | ال سلواڈور |
| Equatorial Guinea | GQ | غينيا الاستوائية | নিরক্ষীয় গিনি | Guinea Ecuatorial | Equatorial Guinea | Guinea Ekuatorial | گینێی ئیستوایی | Guinea Khatulistiwa | Ekuwatooriyal Gini | Ekvator Ginesi | استوائی گیانا |
| Eritrea | ER | إريتريا | ইরিত্রিয়া | Eritrea | Eritrea | Eritrea | ئەریتریا | Eritrea | Eritreeya | Eritre | اریٹیریا |
| Estonia | EE | إستونيا | এস্তোনিয়া | Estonia | Estonia | Estonia | ئیستۆنیا | Estonia | Estooniya | Estonya | اسٹونیا |
| Ethiopia | ET | إثيوبيا | ইথিওপিয়া | Etiopía | Ethiopia | Etiopia | ئەتیۆپیا | Ethiopia | Itoobiya | Etiyopya | ایتھوپیا |
| Falkland Islands | FK | جزر فوكلاند | ফকল্যান্ড দ্বীপপুঞ্জ | Islas Malvinas | Falkland Islands | Kepulauan Falkland | دوورگەکانی مالڤیناس (دوورگەکانی فاڵکلاند) | Kepulauan Falkland | Jaziiradaha Fooklaan | Falkland Adaları | فاکلینڈ جزائر |
| Fiji | FJ | فيجي | ফিজি | Fiyi | Fiji | Fiji | فیجی | Fiji | Fiji | Fiji | فجی |
| Finland | FI | فنلندا | ফিনল্যান্ড | Finlandia | Finland | Finlandia | فینلاند | Finland | Finland | Finlandiya | فن لینڈ |
| France | FR | فرنسا | ফ্রান্স | Francia | France | Prancis | فەڕەنسا | Perancis | Faransiis | Fransa | فرانس |
| French Guiana | GF | غويانا الفرنسية | ফরাসি গায়ানা | Guayana Francesa | French Guiana | Guyana Prancis | گیانای فەرەنسا | Guiana Perancis | Faransiis Gini | Fransız Guyanası | فرینچ گیانا |
| Gabon | GA | الغابون | গ্যাবন | Gabón | Gabon | Gabon | گابۆن | Gabon | Gaaboon | Gabon | گیبون |
| Gambia | GM | غامبيا | গাম্বিয়া | Gambia | Gambia | Gambia | گامبیا | Gambia | Gambiya | Gambiya | گیمبیا |
| Georgia | GE | جورجيا | জর্জিয়া | Georgia | Georgia | Georgia | گورجستان | Georgia | Joorjiya | Gürcistan | جارجیا |
| Germany | DE | ألمانيا | জার্মানি | Alemania | Germany | Jerman | ئەڵمانیا | Jerman | Jarmal | Almanya | جرمنی |
| Ghana | GH | غانا | ঘানা | Ghana | Ghana | Ghana | غەنا | Ghana | Gaana | Gana | گھانا |
| Gibraltar | GI | جبل طارق | জিব্রাল্টার | Gibraltar | Gibraltar | Gibraltar | گیبرالتار | Gibraltar | Gibraltar | Cebelitarık | جبل الطارق |
| Greece | GR | اليونان | গ্রিস | Grecia | Greece | Yunani | یۆنان | Greece | Giriig | Yunanistan | یونان |
| Grenada | GD | غرينادا | গ্রেনাডা | Granada | Grenada | Grenada | گرینادا | Grenada | Giriinaada | Grenada | گریناڈا |
| Guatemala | GT | غواتيمالا | গুয়াতেমালা | Guatemala | Guatemala | Guatemala | گواتیمالا | Guatemala | Guwaatamaala | Guatemala | گواٹے مالا |
| Guinea | GN | غينيا | গিনি | Guinea | Guinea | Guinea | گینێ | Guinea | Gini | Gine | گنی |
| Guinea Bissau | GW | غينيا بيساو | গিনি-বিসাউ | Guinea-Bisáu | Guinea-Bissau | Guinea-Bissau | گینێ بیساو | Guinea Bissau | Gini-Bisaaw | Gine-Bissau | گنی بساؤ |
| Guyana | GY | غيانا | গায়ানা | Guyana | Guyana | Guyana | گویانا | Guyana | Guyana | Guyana | گیانا |
| Haiti | HT | هايتي | হাইতি | Haití | Haiti | Haiti | ھایتی | Haiti | Haiti | Haiti | ہیٹی |
| Honduras | HN | هندوراس | হন্ডুরাস | Honduras | Honduras | Honduras | ھۆندووراس | Honduras | Honduras | Honduras | ہونڈوراس |
| Hong Kong | HK | هونغ كونغ الصينية (منطقة إدارية خاصة) | হংকং এসএআর চীন | RAE de Hong Kong (China) | Hong Kong SAR China | Hong Kong DAK Tiongkok | هۆنگ کۆنگ | Hong Kong SAR China | Hong Kong | Çin Hong Kong ÖİB | ہانگ کانگ SAR چین |
| Hungary | HU | هنغاريا | হাঙ্গেরি | Hungría | Hungary | Hungaria | هەنگاریا | Hungary | Hangari | Macaristan | ہنگری |
| India | IN | الهند | ভারত | India | India | India | ھیندستان | India | Hindiya | Hindistan | بھارت |
| Indonesia | ID | إندونيسيا | ইন্দোনেশিয়া | Indonesia | Indonesia | Indonesia | ئیندۆنیزیا | Indonesia | Indoneesiya | Endonezya | انڈونیشیا |
| Iran | IR | إيران | ইরান | Irán | Iran | Iran | ئێران | Iran | Iiraan | İran | ایران |
| Iraq | IQ | العراق | ইরাক | Irak | Iraq | Irak | عێراق | Iraq | Ciraaq | Irak | عراق |
| Ireland | IE | أيرلندا | আয়ারল্যান্ড | Irlanda | Ireland | Irlandia | ئیرلەند | Ireland | Ayrlaand | İrlanda | آئرلینڈ |
| Isle Of Man | IM | جزيرة مان | আইল অফ ম্যান | Isla de Man | Isle of Man | Pulau Man | دوورگەی مان | Isle of Man | Jasiiradda Isle of Man | Man Adası | آئل آف مین |
| Italy | IT | إيطاليا | ইতালি | Italia | Italy | Italia | ئیتالیا | Itali | Talyaani | İtalya | اٹلی |
| Jamaica | JM | جامايكا | জামাইকা | Jamaica | Jamaica | Jamaika | جامایکا | Jamaica | Jamaaika | Jamaika | جمائیکا |
| Japan | JP | اليابان | জাপান | Japón | Japan | Jepang | ژاپۆن | Jepun | Jabaan | Japonya | جاپان |
| Jordan | JO | الأردن | জর্ডন | Jordania | Jordan | Yordania | ئوردن | Jordan | Urdun | Ürdün | اردن |
| Karachi | — | كراتشي (يدوي) | করাচি (يدوي) | Karachi (يدوي) | Karachi (يدوي) | Karachi (يدوي) | کەراچی (يدوي) | Karachi (يدوي) | Karaaji (يدوي) | Karaçi (يدوي) | کراچی (يدوي) |
| Kazakhstan | KZ | كازاخستان | কাজাখস্তান | Kazajistán | Kazakhstan | Kazakhstan | کازاخستان | Kazakhstan | Kasaakhistaan | Kazakistan | قزاخستان |
| Kenya | KE | كينيا | কেনিয়া | Kenia | Kenya | Kenya | کینیا | Kenya | Kenya | Kenya | کینیا |
| Kosovo | XK | كوسوفو | কসোভো | Kosovo | Kosovo | Kosovo | کۆسۆڤۆ | Kosovo | Koosofo | Kosova | کوسووو |
| Kuwait | KW | الكويت | কুয়েত | Kuwait | Kuwait | Kuwait | کوەیت | Kuwait | Kuwayt | Kuveyt | کویت |
| Kyrgyzstan | KG | قيرغيزستان | কিরগিজস্তান | Kirguistán | Kyrgyzstan | Kirgizstan | کرگیزستان | Kyrgyzstan | Kirgistaan | Kırgızistan | کرغزستان |
| Latvia | LV | لاتفيا | লাটভিয়া | Letonia | Latvia | Latvia | لاتڤیا | Latvia | Latfiya | Letonya | لٹویا |
| Lebanon | LB | لبنان | লেবানন | Líbano | Lebanon | Lebanon | لوبنان | Lubnan | Lubnaan | Lübnan | لبنان |
| Liberia | LR | ليبيريا | লাইবেরিয়া | Liberia | Liberia | Liberia | لیبەریا | Liberia | Laybeeriya | Liberya | لائبیریا |
| Libya | LY | ليبيا | লিবিয়া | Libia | Libya | Libya | لیبیا | Libya | Liibya | Libya | لیبیا |
| Lithuania | LT | ليتوانيا | লিথুয়ানিয়া | Lituania | Lithuania | Lituania | لیتوانایا | Lithuania | Lituweeniya | Litvanya | لیتھونیا |
| Luxembourg | LU | لوكسمبورغ | লাক্সেমবার্গ | Luxemburgo | Luxembourg | Luksemburg | لوکسەمبورگ | Luxembourg | Luksemboorg | Lüksemburg | لکسمبرگ |
| Madagascar | MG | مدغشقر | মাদাগাস্কার | Madagascar | Madagascar | Madagaskar | ماداگاسکار | Madagaskar | Madagaskar | Madagaskar | مڈغاسکر |
| Malawi | MW | ملاوي | মালাউই | Malaui | Malawi | Malawi | مالاوی | Malawi | Malaawi | Malavi | ملاوی |
| Malaysia | MY | ماليزيا | মালয়েশিয়া | Malasia | Malaysia | Malaysia | مالیزیا | Malaysia | Malaysiya | Malezya | ملائشیا |
| Maldives | MV | جزر المالديف | মালদ্বীপ | Maldivas | Maldives | Maladewa | مالدیڤ | Maldives | Maaldiifis | Maldivler | مالدیپ |
| Malta | MT | مالطا | মাল্টা | Malta | Malta | Malta | ماڵتا | Malta | Maalta | Malta | مالٹا |
| Martinique | MQ | جزر المارتينيك | মার্টিনিক | Martinica | Martinique | Martinik | مارتینیک | Martinique | Maartinik | Martinik | مارٹینک |
| Mauritania | MR | موريتانيا | মরিতানিয়া | Mauritania | Mauritania | Mauritania | مۆریتانیا | Mauritania | Muritaaniya | Moritanya | موریطانیہ |
| Mauritius | MU | موريشيوس | মরিশাস | Mauricio | Mauritius | Mauritius | مووریتیووس | Mauritius | Mawrishiyaas | Mauritius | ماریشس |
| Mexico | MX | المكسيك | মেক্সিকো | México | Mexico | Meksiko | مەکسیک | Mexico | Meksiko | Meksika | میکسیکو |
| Moldova | MD | مولدوفا | মলডোভা | Moldavia | Moldova | Moldova | مۆلدۆڤا | Moldova | Moldofa | Moldova | مالدووا |
| Monaco | MC | موناكو | মোনাকো | Mónaco | Monaco | Monako | مۆناکۆ | Monaco | Moonako | Monako | موناکو |
| Montserrat | MS | مونتسرات | মন্টসেরাট | Montserrat | Montserrat | Montserrat | مۆنتسێرات | Montserrat | Montserrat | Montserrat | مونٹسیراٹ |
| Morocco | MA | المغرب | মরক্কো | Marruecos | Morocco | Maroko | مەغریب | Maghribi | Morooko | Fas | مراکش |
| Mozambique | MZ | موزمبيق | মোজাম্বিক | Mozambique | Mozambique | Mozambik | مۆزامبیک | Mozambique | Musambiik | Mozambik | موزمبیق |
| Myanmar | MM | ميانمار (بورما) | মায়ানমার (বার্মা) | Myanmar (Birmania) | Myanmar (Burma) | Myanmar (Burma) | میانمار | Myanmar (Burma) | Mayanmar | Myanmar (Burma) | میانمار (برما) |
| Namibia | NA | ناميبيا | নামিবিয়া | Namibia | Namibia | Namibia | نامیبیا | Namibia | Namiibiya | Namibya | نامیبیا |
| Nepal | NP | نيبال | নেপাল | Nepal | Nepal | Nepal | نیپال | Nepal | Nebaal | Nepal | نیپال |
| Netherlands | NL | هولندا | নেদারল্যান্ডস | Países Bajos | Netherlands | Belanda | ھۆڵەندا | Belanda | Nederlaands | Hollanda | نیدر لینڈز |
| New Zealand | NZ | نيوزيلندا | নিউজিল্যান্ড | Nueva Zelanda | New Zealand | Selandia Baru | نیوزیلاند | New Zealand | Niyuusiilaand | Yeni Zelanda | نیوزی لینڈ |
| Nicaragua | NI | نيكاراغوا | নিকারাগুয়া | Nicaragua | Nicaragua | Nikaragua | نیکاراگوا | Nicaragua | Nikaraaguwa | Nikaragua | نکاراگووا |
| Niger | NE | النيجر | নাইজার | Níger | Niger | Niger | نیجەر | Niger | Nayjer | Nijer | نائجر |
| Nigeria | NG | نيجيريا | নাইজেরিয়া | Nigeria | Nigeria | Nigeria | نیجریا | Nigeria | Nayjeeriya | Nijerya | نائجیریا |
| North Korea | KP | كوريا الشمالية | উত্তর কোরিয়া | Corea del Norte | Hilagang Korea | Korea Utara | کۆریای باکوور | Korea Utara | Kuuriyada Waqooyi | Kuzey Kore | شمالی کوریا |
| Norway | NO | النرويج | নরওয়ে | Noruega | Norway | Norwegia | نۆرویژ | Norway | Noorweey | Norveç | ناروے |
| Oman | OM | عُمان | ওমান | Omán | Oman | Oman | عومان | Oman | Cumaan | Umman | عمان |
| Pakistan | PK | باكستان | পাকিস্তান | Pakistán | Pakistan | Pakistan | پاکستان | Pakistan | Bakistaan | Pakistan | پاکستان |
| Panama | PA | بنما | পানামা | Panamá | Panama | Panama | پاناما | Panama | Baanama | Panama | پانامہ |
| Papua New Guinea | PG | بابوا غينيا الجديدة | পাপুয়া নিউ গিনি | Papúa Nueva Guinea | Papua New Guinea | Papua Nugini | پاپوا گینێی نوێ | Papua New Guinea | Babwa Niyuu Gini | Papua Yeni Gine | پاپوآ نیو گنی |
| Paraguay | PY | باراغواي | প্যারাগুয়ে | Paraguay | Paraguay | Paraguay | پاراگوای | Paraguay | Baraguaay | Paraguay | پیراگوئے |
| Peru | PE | بيرو | পেরু | Perú | Peru | Peru | پێروو | Peru | Beeru | Peru | پیرو |
| Philippines | PH | الفلبين | ফিলিপাইন | Filipinas | Pilipinas | Filipina | فلیپین | Filipina | Filibiin | Filipinler | فلپائن |
| Poland | PL | بولندا | পোল্যান্ড | Polonia | Poland | Polandia | پۆڵەندا | Poland | Booland | Polonya | پولینڈ |
| Portugal | PT | البرتغال | পর্তুগাল | Portugal | Portugal | Portugal | پورتوگال | Portugal | Bortugaal | Portekiz | پرتگال |
| Puerto Rico | PR | بورتوريكو | পুয়ের্তো রিকো | Puerto Rico | Puerto Rico | Puerto Riko | پۆرتۆڕیکۆ | Puerto Rico | Bueerto Riiko | Porto Riko | پیورٹو ریکو |
| Qatar | QA | قطر | কাতার | Catar | Qatar | Qatar | قەتەر | Qatar | Qadar | Katar | قطر |
| Romania | RO | رومانيا | রোমানিয়া | Rumanía | Romania | Rumania | ڕۆمانیا | Romania | Rumaaniya | Romanya | رومانیہ |
| Russia | RU | روسيا | রাশিয়া | Rusia | Russia | Rusia | ڕووسیا | Rusia | Ruush | Rusya | روس |
| Rwanda | RW | رواندا | রুয়ান্ডা | Ruanda | Rwanda | Rwanda | ڕواندا | Rwanda | Ruwanda | Ruanda | روانڈا |
| Saint Lucia | LC | سانت لوسيا | সেন্ট লুসিয়া | Santa Lucía | Saint Lucia | Saint Lucia | سەن لووسیا | Saint Lucia | St. Lusia | Saint Lucia | سینٹ لوسیا |
| Saint Vincent and the Grenadines | VC | سانت فنسنت وجزر غرينادين | সেন্ট ভিনসেন্ট ও গ্রেনাডিনস | San Vicente y las Granadinas | St. Vincent & Grenadines | Saint Vincent dan Grenadine | سەینت ڤینسەنت و گرینادینز | Saint Vincent dan Grenadines | St. Finsent & Girenadiins | Saint Vincent ve Grenadinler | سینٹ ونسنٹ اور گرینیڈائنز |
| Saudi Arabia | SA | المملكة العربية السعودية | সৌদি আরব | Arabia Saudí | Saudi Arabia | Arab Saudi | عەرەبستانی سەعوودی | Arab Saudi | Sacuudi Carabiya | Suudi Arabistan | سعودی عرب |
| Senegal | SN | السنغال | সেনেগাল | Senegal | Senegal | Senegal | سێنێگاڵ | Senegal | Sinigaal | Senegal | سینیگل |
| Seychelles | SC | سيشل | সিসিলি | Seychelles | Seychelles | Seychelles | سیشێل | Seychelles | Sishelis | Seyşeller | سشلیز |
| Sierra Leone | SL | سيراليون | সিয়েরা লিওন | Sierra Leona | Sierra Leone | Sierra Leone | سیەرالیۆن | Sierra Leone | Siraaliyoon | Sierra Leone | سیرالیون |
| Singapore | SG | سنغافورة | সিঙ্গাপুর | Singapur | Singapore | Singapura | سینگاپور | Singapura | Singaboor | Singapur | سنگاپور |
| Slovakia | SK | سلوفاكيا | স্লোভাকিয়া | Eslovaquia | Slovakia | Slovakia | سلۆڤاکیا | Slovakia | Islofaakiya | Slovakya | سلوواکیہ |
| Slovenia | SI | سلوفينيا | স্লোভেনিয়া | Eslovenia | Slovenia | Slovenia | سلۆڤێنیا | Slovenia | Islofeeniya | Slovenya | سلووینیا |
| Solomon Islands | SB | جزر سليمان | সলোমন দ্বীপপুঞ্জ | Islas Salomón | Solomon Islands | Kepulauan Solomon | دوورگەکانی سلێمان | Kepulauan Solomon | Jasiiradda Solomon | Solomon Adaları | سولومن آئلینڈز |
| Somalia | SO | الصومال | সোমালিয়া | Somalia | Somalia | Somalia | سۆمالیا | Somalia | Soomaaliya | Somali | صومالیہ |
| South Africa | ZA | جنوب أفريقيا | দক্ষিণ আফ্রিকা | Sudáfrica | South Africa | Afrika Selatan | ئەفریقای باشوور | Afrika Selatan | Koonfur Afrika | Güney Afrika | جنوبی افریقہ |
| South Korea | KR | كوريا الجنوبية | দক্ষিণ কোরিয়া | Corea del Sur | Timog Korea | Korea Selatan | کۆریای باشوور | Korea Selatan | Kuuriyada Koonfureed | Güney Kore | جنوبی کوریا |
| South Sudan | SS | جنوب السودان | দক্ষিণ সুদান | Sudán del Sur | Timog Sudan | Sudan Selatan | سوودانی باشوور | Sudan Selatan | Koonfur Suudaan | Güney Sudan | جنوبی سوڈان |
| Spain | ES | إسبانيا | স্পেন | España | Spain | Spanyol | ئیسپانیا | Sepanyol | Isbeyn | İspanya | ہسپانیہ |
| Sri Lanka | LK | سريلانكا | শ্রীলঙ্কা | Sri Lanka | Sri Lanka | Sri Lanka | سریلانکا | Sri Lanka | Sirilaanka | Sri Lanka | سری لنکا |
| Sudan | SD | السودان | সুদান | Sudán | Sudan | Sudan | سوودان | Sudan | Suudaan | Sudan | سوڈان |
| Suriname | SR | سورينام | সুরিনাম | Surinam | Suriname | Suriname | سورینام | Surinam | Surineym | Surinam | سورینام |
| Swaziland | SZ | إسواتيني | ইসওয়াতিনি | Esuatini | Swaziland | eSwatini | سوازیلاند | Eswatini | Eswaatiini | Esvatini | سواتنی |
| Sweden | SE | السويد | সুইডেন | Suecia | Sweden | Swedia | سوید | Sweden | Iswidhan | İsveç | سویڈن |
| Switzerland | CH | سويسرا | সুইজারল্যান্ড | Suiza | Switzerland | Swiss | سویسڕا | Switzerland | Swiiserlaand | İsviçre | سوئٹزر لینڈ |
| Syria | SY | سوريا | সিরিয়া | Siria | Syria | Suriah | سووریا | Syria | Suuriya | Suriye | شام |
| Taiwan | TW | تايوان | তাইওয়ান | Taiwán | Taiwan | Taiwan | تایوان | Taiwan | Taywaan | Tayvan | تائیوان |
| Tajikistan | TJ | طاجيكستان | তাজিকিস্তান | Tayikistán | Tajikistan | Tajikistan | تاجیکستان | Tajikistan | Tajikistan | Tacikistan | تاجکستان |
| Tanzania | TZ | تنزانيا | তাঞ্জানিয়া | Tanzania | Tanzania | Tanzania | تانزانیا | Tanzania | Tansaaniya | Tanzanya | تنزانیہ |
| Thailand | TH | تايلاند | থাইল্যান্ড | Tailandia | Thailand | Thailand | تایلەند | Thailand | Taylaand | Tayland | تھائی لینڈ |
| Togo | TG | توغو | টোগো | Togo | Togo | Togo | تۆگۆ | Togo | Toogo | Togo | ٹوگو |
| Trinidad And Tobago | TT | ترينيداد وتوباغو | ত্রিনিদাদ ও টোবাগো | Trinidad y Tobago | Trinidad & Tobago | Trinidad dan Tobago | ترینیداد و تۆباگو | Trinidad dan Tobago | Tirinidaad & Tobago | Trinidad ve Tobago | ترینیداد اور ٹوباگو |
| Tunisia | TN | تونس | তিউনিসিয়া | Túnez | Tunisia | Tunisia | توونس | Tunisia | Tuniisiya | Tunus | تونس |
| Turkey | TR | تركيا | তুরস্ক | Turquía | Türkiye | Turki | تورکیا | Turkiye | Turki | Türkiye | ترکیہ |
| Turkmenistan | TM | تركمانستان | তুর্কমেনিস্তান | Turkmenistán | Turkmenistan | Turkmenistan | تورکمانستان | Turkmenistan | Turkmenistan | Türkmenistan | ترکمانستان |
| Turks Caicos Islands | TC | جزر توركس وكايكوس | তুর্কস ও কাইকোস দ্বীপপুঞ্জ | Islas Turcas y Caicos | Turks & Caicos Islands | Kepulauan Turks dan Caicos | دوورگەکانی تورکس و کایکۆس | Kepulauan Turks dan Caicos | Turks & Kaikos Island | Turks ve Caicos Adaları | ٹرکس اور کیکوس جزائر |
| Uganda | UG | أوغندا | উগান্ডা | Uganda | Uganda | Uganda | ئوگاندا | Uganda | Ugaanda | Uganda | یوگنڈا |
| Ukraine | UA | أوكرانيا | ইউক্রেন | Ucrania | Ukraine | Ukraina | ئۆکرانیا | Ukraine | Yukrayn | Ukrayna | یوکرین |
| United Arab Emirates | AE | الإمارات العربية المتحدة | সংযুক্ত আরব আমিরাত | Emiratos Árabes Unidos | United Arab Emirates | Uni Emirat Arab | میرنشینە یەکگرتووە عەرەبییەکان | Emiriah Arab Bersatu | Midawga Imaaraatka Carabta | Birleşik Arap Emirlikleri | متحدہ عرب امارات |
| United Kingdom | GB | المملكة المتحدة | যুক্তরাজ্য | Reino Unido | United Kingdom | Inggris Raya | شانشینی یەکگرتوو | United Kingdom | Boqortooyada Midowday | Birleşik Krallık | برطانیہ |
| United States Virgin Islands | VI | جزر فيرجن الأمريكية | মার্কিন যুক্তরাষ্ট্রীয় ভার্জিন দ্বীপপুঞ্জ | Islas Vírgenes de EE. UU. | U.S. Virgin Islands | Kepulauan Virgin Amerika Serikat | دوورگەکانی ڤیرجنی ئەمەریکا | Kepulauan Virgin A.S. | U.S Fargin Island | ABD Virjin Adaları | امریکی ورجن آئلینڈز |
| Uruguay | UY | أورغواي | উরুগুয়ে | Uruguay | Uruguay | Uruguay | ئوروگوای | Uruguay | Uruguwaay | Uruguay | یوروگوئے |
| USA | US | الولايات المتحدة | মার্কিন যুক্তরাষ্ট্র | Estados Unidos | Estados Unidos | Amerika Serikat | ویلایەتە یەکگرتووەکان | Amerika Syarikat | Maraykanka | Amerika Birleşik Devletleri | ریاست ہائے متحدہ امریکہ |
| Uzbekistan | UZ | أوزبكستان | উজবেকিস্তান | Uzbekistán | Uzbekistan | Uzbekistan | ئوزبەکستان | Uzbekistan | Usbakistan | Özbekistan | ازبکستان |
| Venezuela | VE | فنزويلا | ভেনেজুয়েলা | Venezuela | Venezuela | Venezuela | ڤەنزوێلا | Venezuela | Fenisuweela | Venezuela | وینزوئیلا |
| Vietnam | VN | فيتنام | ভিয়েতনাম | Vietnam | Vietnam | Vietnam | ڤیەتنام | Vietnam | Fiyetnaam | Vietnam | ویتنام |
| Yemen | YE | اليمن | ইয়েমেন | Yemen | Yemen | Yaman | یەمەن | Yaman | Yaman | Yemen | یمن |
| Zambia | ZM | زامبيا | জাম্বিয়া | Zambia | Zambia | Zambia | زامبیا | Zambia | Saambiya | Zambiya | زامبیا |
| Zimbabwe | ZW | زيمبابوي | জিম্বাবোয়ে | Zimbabue | Zimbabwe | Zimbabwe | زیمبابوی | Zimbabwe | Simbaabwe | Zimbabve | زمبابوے |

## 3. ملاحظات للمراجع

1. **الكردية (`ku`) أُخذت من نسخة `ckb`.** `assets/locales/ku.json` مكتوب بالكردية السورانية بحروف عربية: قيمة `lang` فيه «کوردیی سۆرانی»، وحروف قيمه الظاهرة 7396 عربية مقابل 236 لاتينية (أسماء علامات مثل Aqim وHuawei). ونسخة CLDR المسماة `ku` كرمانجية بحروف لاتينية (`Yemen`، `Erebistana Siûdî`) فلا تطابق نظام كتابة التطبيق؛ أما `ckb` فهي السورانية بحروف عربية (`یەمەن`، `عەرەبستانی سەعوودی`). ولا توجد بيانات في CLDR 49 لنسخة بحروف عربية تحت `ku-Arab`.
2. **عمود `fil` يطابق الإنجليزية في 173 من 181 اسمًا.** هذا ما يحويه CLDR 49.0.0 للنسخة `fil` نفسها (لم تُترجم معظم أسماء الأقاليم إليها)، وليس خللًا في السحب؛ والمخالفة ثمانية: `BA` Bosnia and Herzegovina، `KP` Hilagang Korea، `KR` Timog Korea، `LC` Saint Lucia، `PH` Pilipinas، `SS` Timog Sudan، `SZ` Swaziland، `US` Estados Unidos.
3. **صيغ أقصر متاحة في CLDR ولم تُستعمل.** التزمت الصيغة القياسية عملاً بالقرار 7؛ فمثلًا `HK` قياسيها في `ar` «هونغ كونغ الصينية (منطقة إدارية خاصة)»، ولها صيغة قصيرة «هونغ كونغ» في `ar` `bn` `es` `fil` `id` `ms` `tr` `ur`؛ ولأسماء أخرى صيغ `-alt-variant` أو `-alt-short` (`CD`، `CG`، `CZ`، `SZ`، `FK`، `GB`، `US`، `NZ`، `TR` بحسب اللغة). اعتماد صيغة قصيرة قرار للمراجع، ويُسحب حينها من CLDR نفسه.
4. **أسماء إنجليزية في الملف تخالف CLDR الإنجليزية في 17 رمزًا** (منها خطأ إملائي وأسماء قديمة: `BE` «Belgiums»، `SZ` «Swaziland»، `TR` «Turkey»، `US` «USA»، `CZ` «Czech Republic»، `CG` «Congo»، `CD` «Democratic Republic Congo»). المطابقة تمت **بالرمز** لا بالاسم، فلم يتأثر الاقتراح بشيء منها. وعمود الإنجليزية ليس من هذا الاقتراح: يبقى على الاسم الإنجليزي من الملف (القرار 5).
5. **صيغتان مختلطتان هما من CLDR نفسه ولم تُبدَّلان:** `IM` في `so` «Jasiiradda Isle of Man»، و`HK` في `ur` «ہانگ کانگ SAR چین» (`SAR` بحروف لاتينية).
6. **Karachi يدوي.** CLDR لا يحوي اسمًا لها لأنها مدينة لا إقليم. أُخذت أسماؤها من عناوين مقالات ويكيبيديا بلغاتها كما يسجّلها ويكي بيانات (Q8660): `ar` كراتشي · `bn` করাচি · `es` Karachi · `fil` Karachi · `id` Karachi · `ku` کەراچی · `ms` Karachi · `so` Karaaji · `tr` Karaçi · `ur` کراچی. وفيها نقطتان للمراجعة: `ar` اختير فيه عنوان مقالة ويكيبيديا العربية، وخالفه وسم ويكي بيانات «كراجي»؛ و`fil` لا وسم ولا مقالة لها فأُبقيت «Karachi» كالإنجليزية.
7. **أسماء متعارف عليها سياسيًا تُركت كما في CLDR** بلا ترجيح طرف، مثل `HK` (الملاحظة 3)، و`TW` «Taiwan»، و`FK` (في `es`: Islas Malvinas)، و`TR` «Türkiye»، و`XK` «Kosovo» (رمز ليس من ISO 3166-1 لكن CLDR يغطيه).
8. **عدد الصفوف 182 لا 183.** موجز المرحلة أ يذكر «183 صفًا (182 رمزًا + Karachi)»؛ والقياس من الملف يعطي 181 رمزًا فريدًا (184 مدخلًا − Karachi − تكرارا `US` و`AE`)، فالصفوف 182. يُصحَّح الرقم في موجز المرحلة أ واختبارها (الاختبار 2).
