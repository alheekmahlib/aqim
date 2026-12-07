import 'dart:io';

import 'package:aqim/core/services/background_services.dart';
import 'package:aqim/core/services/services_locator.dart';
import 'package:aqim/core/utils/constants/shared_preferences_constants.dart';
import 'package:aqim/core/widgets/container_button_widget.dart';
import 'package:aqim/presentation/controllers/general/general_controller.dart';
import 'package:aqim/presentation/prayers/data/country_defaults/country_defaults_repository.dart';
import 'package:aqim/presentation/prayers/prayers.dart';
import 'package:connectivity_kit/connectivity_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// منتقي الدول بالرموز — الإصلاح 04 مرحلة أ: الواجهة.
///
/// كانت القائمة أسماءً إنجليزية تُعرض خامًا (`Text(country)`) ويُبحث فيها
/// بالإنجليزي وحده، ويُحفظ الاختيار بالاسم. الإصلاح: الصفوف من المستودع (صف
/// لكل رمز)، والعرض الترجمةَ إن وُجدت وإلا الاسم الإنجليزي (القرار 5: لا مفتاح
/// خام أبدًا)، والبحث بالاسم المعروض أو الإنجليزي، والحفظ بالرمز (القرار 3).
///
/// تحذيران تحقيقيان سابقان على هذا الإصلاح في بنية الصف القائمة (Flutter 3.50)
/// ضُبطت الاختبارات لتتجنبهما لا لتخفيهما — وشكل المنتقي خارج نطاق المرحلة:
/// (1) الصفُّ المختار يُبنى داخل Container ملوَّن فيُبلّغ ListTile بخطأ «background
/// color or ink splashes may be invisible»؛ فلا تُبنى هنا إلا صفوفٌ غير مختارة
/// (المختار افتراضيًا السعودية، ولا يطابقها أي بحث في هذا الملف). (2) onTap يتخلص
/// من متحكم البحث قبل اكتمال إغلاق المسار، فرسمُ أُطر بعده يرمي «TextEditingController
/// was used after being disposed»؛ فلا تُرسم أُطر بعد النقر في الاختبار 9.

/// ترجمات محقونة: مدخل واحد مترجم (اليمن)، والباقي بلا ترجمة.
const _injectedTranslations = <String, Map<String, String>>{
  'ar': {'country_ye': 'يمن الاختبار'},
};

/// نسخة اختبارية تخطّي دورة حياة GeneralController الثقيلة (خدمات خلفية/ودجت).
class _TestGeneralController extends GeneralController {
  // التجاوز مقصود: onInit الأصلي يسجّل مهام خلفية ويهيّئ الويدجت.
  @override
  // ignore: must_call_super
  void onInit() {}
}

/// نسخة اختبارية تخطّي دورة حياة AdhanController الثقيلة (جدولة إشعارات/مؤقتات).
class _TestAdhanController extends AdhanController {
  @override
  // ignore: must_call_super
  Future<void> onInit() async {}
}

/// نسخة اختبارية من متحكم الإشعارات تخطّي onInit الثقيل (كتالوج الأصوات عن
/// الشبكة). تُسجَّل مكان الحقيقي فيجدها instance.
class _QuietNotificationsCtrl extends PrayersNotificationsCtrl {
  @override
  // ignore: must_call_super
  Future<void> onInit() async {}
}

/// ما يعرضه زر فتح المنتقي: النص وتسمية الوصول.
typedef _ButtonLabel = ({String text, String label});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // مجلد واحد للملف كله: GetStorage يكتب بـflush مؤجَّل قد يقع بعد نهاية الاختبار.
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('aqim_country_picker_ui');
    // محاكاة path_provider على مستوى الملف ولا تُزال في tearDown: التصريف المؤجَّل
    // لـGetStorage قد يقع بعده فيرمي MissingPluginException عشوائيًا.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => tempDir.path,
        );
  });

  tearDownAll(() async {
    await GetStorage().save();
    // save() لا ينتظر الـflush ولا كتابة .bak (get_storage يطلقها بلا انتظار):
    // مهلة سماح قبل الحذف.
    await Future<void>.delayed(const Duration(milliseconds: 500));
    // GetStorage قد يكتب نسخة مؤجلة أثناء الحذف، وفشل حذف مجلد مؤقت ليس فشل
    // اختبار.
    try {
      await tempDir.delete(recursive: true);
    } on FileSystemException {
      // تجاهل
    }
  });

  setUp(() async {
    // ترحيل رمز الدولة غير الحاجب (03أ) يطلق من كل تهيئة مواقيت: يُطفأ هنا.
    AdhanController.enableBackgroundCountryCodeMigration = false;
    // البدء بلا رأس يمنع إطلاق إعادة الجدولة المؤجَّلة بعد السبلاش (زلة التوقيت
    // المعروفة).
    BGServices.isHeadless = true;

    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    // إنترنت متصل (wifi) بلا أحداث لاحقة — الحالة تُضبط يدويًا بعد التسجيل.
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['wifi'],
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
      (call) async => null,
    );

    await GetStorage.init();
    await GetStorage().erase();

    // نفس ترتيب ServicesLocator في التطبيق: الخدمة أولًا ثم المتحكم — منذ
    // connectivity_kit 0.4.1 يرمي ConnectionController() بلا خدمة مسجَّلة.
    await ServicesLocator.registerConnectionService(
      service: ConnectionService(
        options: const ConnectionOptions(enableReachability: false),
      ),
    );
    // تصريف المهام الدقيقة حتى تُحسم حالة الاتصال، ثم الضبط اليدوي.
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    ConnectionController.instance.connectionStatus.value =
        ConnectivityStatus.wifi;

    // الملف الحقيقي محمَّل قبل كل اختبار (idempotent) — كما يضمنه فتح المنتقي
    // من الزر بعد اكتمال getCountryList.
    await CountryDefaultsRepository.load();

    // المتحكمات كما في اختبارات المسار الرئيسي، قبل أي استدعاء لـinstance
    // (يستخدم putOrFind فيبني المتحكم الحقيقي ثقيل onInit إن لم يُجد).
    Get.put<GeneralController>(_TestGeneralController(), permanent: true);
    Get.put<AdhanController>(_TestAdhanController(), permanent: true);
    Get.put<PrayersNotificationsCtrl>(
      _QuietNotificationsCtrl(),
      permanent: true,
    );
    // الشرط نفسه الذي يضمنه زر فتح المنتقي في التطبيق: getCountryList مكتمل قبل
    // فتح الشيت (FutureBuilder).
    await Get.find<AdhanController>().getCountryList();

    // Get.translations وGet.locale حالتان ثابتتان على مستوى العملية: تُضبطان
    // هنا وتُنظّفان في tearDown كي لا تتسربا.
    Get.addTranslations(_injectedTranslations);
    Get.locale = const Locale('ar');
  });

  tearDown(() async {
    Get.clearTranslations();
    Get.locale = null;
    BGServices.isHeadless = false;
    AdhanController.enableBackgroundCountryCodeMigration = true;
    if (Get.isRegistered<ConnectionService>()) {
      await Get.find<ConnectionService>().dispose();
    }
    // Get.reset() لا يستدعي onClose(): بدون هذا يبقى _currentPrayerTimer حيًّا
    // بزمن حقيقي بعد الاختبار.
    await Get.delete<AdhanController>(force: true);
    await GetStorage().save(); // تصريف أي كتابات معلقة قبل إعادة التهيئة
    Get.reset();
  });

  /// عناوين الصفوف المبنية في المنتقي.
  List<String> rowTitles(WidgetTester tester) => tester
      .widgetList<ListTile>(find.byType(ListTile))
      .map((tile) => (tile.title as Text).data!)
      .toList();

  /// يفتح المنتقي كمسار — كما يفتحه الزر في التطبيق — كي يغلقه Get.back عند
  /// الاختيار (والشيت مباشرةً كـhome يُبقيه شجرةً بعد التخلص من متحكمه).
  Future<void> openSheet(WidgetTester tester) async {
    await tester.pumpWidget(
      const GetMaterialApp(home: Scaffold(body: SizedBox.shrink())),
    );
    Get.key.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(body: CountryPickerBottomSheet()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CountryPickerBottomSheet), findsOneWidget);
  }

  /// يكتب في حقل البحث ويعيد الرسم.
  Future<void> search(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
  }

  /// ما يعرضه زر فتح المنتقي (PickCalculationMethod): النص وتسمية الوصول.
  _ButtonLabel buttonLabel(WidgetTester tester) {
    final semantics = tester.widget<Semantics>(
      find
          .ancestor(
            of: find.byType(ContainerButtonWidget),
            matching: find.byType(Semantics),
          )
          .first,
    );
    final text = tester.widget<Text>(
      find.descendant(
        of: find.byType(PickCalculationMethod),
        matching: find.byType(Text),
      ),
    );
    return (text: text.data!, label: semantics.properties.label!);
  }

  testWidgets(
    '7. الشيت يعرض الاسم المترجم لمدخل محقون والاسم الإنجليزي لمدخل لم يُترجم',
    (tester) async {
      await openSheet(tester);

      await search(tester, 'japan');
      expect(rowTitles(tester), [
        'Japan',
      ], reason: 'بلا ترجمة ← الاسم الإنجليزي من الملف، لا مفتاح خام');

      await search(tester, 'يمن الا');
      expect(rowTitles(tester), [
        'يمن الاختبار',
      ], reason: 'بترجمة محقونة (country_ye) ← الاسم المترجم');
    },
  );

  testWidgets(
    '7ب. زر فتح المنتقي وتسمية الوصول: الاسم المترجم، وإلا الإنجليزي، وإلا القيمة كما خُزِّنت',
    (tester) async {
      final selected = Get.find<AdhanController>().state.selectedCountry;
      selected.value = 'YE';
      // FutureBuilder الزر ينتظر مستقبلًا أُنشئ خارج زمن الاختبار الوهمي (getCountryList
      // في setUp): الضخّ داخل runAsync كي يُصرَّف اتصاله بزمن حقيقي.
      await tester.runAsync(() async {
        await tester.pumpWidget(
          GetMaterialApp(home: Scaffold(body: PickCalculationMethod())),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      expect(find.byType(ContainerButtonWidget), findsOneWidget);

      final labels = <_ButtonLabel>[buttonLabel(tester)];
      selected.value = 'SA';
      await tester.pump();
      labels.add(buttonLabel(tester));
      // قيمة لا تحلّ إلى مدخل في الملف (بلغة التطبيق مثلًا) ← كما خُزِّنت.
      selected.value = 'Narnia';
      await tester.pump();
      labels.add(buttonLabel(tester));

      expect(labels, [
        (text: 'يمن الاختبار', label: 'يمن الاختبار'),
        (text: 'Saudi Arabia', label: 'Saudi Arabia'),
        (text: 'Narnia', label: 'Narnia'),
      ]);
    },
  );

  testWidgets(
    '8. البحث بالاسم المعروض (يمن الا) وبالاسم الإنجليزي (yem) يبقيان صف اليمن وحده',
    (tester) async {
      await openSheet(tester);

      await search(tester, 'يمن الا');
      expect(rowTitles(tester), [
        'يمن الاختبار',
      ], reason: 'البحث يطابق الاسم المعروض الصغير');

      await search(tester, 'yem');
      expect(rowTitles(tester), [
        'يمن الاختبار',
      ], reason: 'البحث يطابق الاسم الإنجليزي الصغير والعرض بالاسم المعروض');
      // لا مفتاح خام يظهر في أي صف.
      expect(find.textContaining('country_'), findsNothing);
    },
  );

  testWidgets('9. النقر على صف يحفظ الرمز في التخزين وفي الحالة', (
    tester,
  ) async {
    await openSheet(tester);
    await search(tester, 'yem');
    // صفٌّ واحد بعد البحث؛ يُنقر بالنوع لا بالنص كي يكون محلّ الفحص قيمةَ الحفظ.
    expect(find.byType(ListTile), findsOneWidget);

    // الكتابة في GetStorage ملفٌ حقيقي، والنداءان غير المنتظرين في onTap يمضيان
    // بزمن حقيقي: النقر داخل runAsync كي يُصرَّفا داخل حدود الاختبار. ولا تُرسم
    // أُطر بعده (التحذير السابق الثاني أعلاه)، وقراءة القيم فورية من الذاكرة.
    await tester.runAsync(() async {
      await tester.tap(find.byType(ListTile));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });

    expect(GetStorage().read<String>(PRAYER_CALCULATION_COUNTRY), 'YE');
    expect(Get.find<AdhanController>().state.selectedCountry.value, 'YE');
    // والمتحكم أُزيل من GetX كما في المسار القائم.
    expect(Get.isRegistered<CountryPickerSheetController>(), isFalse);
  });
}
