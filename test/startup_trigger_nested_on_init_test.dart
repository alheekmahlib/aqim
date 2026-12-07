import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

/// وثيقة دائمة لسبب تأجيل مُحفّز الإقلاع في GeneralController.onInit: متحكّمان
/// مصغّران بالشكل الحرفي نفسه لمتحكمي التطبيق.
///
/// في GetX 4.7.3 لا تُضبط أعلام تهيئة المتحكم (isInit في GetInstance،
/// و_initialized في GetLifeCycleBase) إلا بعد عودة onInit المتزامنة. فقراءةُ
/// المتحكم الخارجي من onInit الداخلي — وقد أُنشئ الداخليُ نفسه داخل البادئة
/// المتزامنة للخارجي — تُنفِّذ onInit الخارجي متداخلًا مرةً ثانية (لا
/// لانهائية: putOrFind المسجَّلة تُعيد المثيل مباشرة). وتأجيلُ الإنشاء بمهمة
/// صغرى يجعله يجري بعد ضبط الأعلام، فيُنفَّذ مرةً واحدة.
class Outer extends GetxController {
  Outer({this.readInnerSynchronously = false});

  /// القراءة في البادئة المتزامنة (true) أو بمهمة صغرى (false).
  final bool readInnerSynchronously;

  static int onInitRuns = 0;
  static Inner? innerFromSyncPrefix;
  static Inner? innerFromMicrotask;

  /// بالشكل الحرفي نفسه لـGeneralController.instance.
  static Outer get instance =>
      Get.isRegistered<Outer>() ? Get.find<Outer>() : Get.put<Outer>(Outer());

  @override
  void onInit() {
    onInitRuns++;
    if (readInnerSynchronously) {
      innerFromSyncPrefix = Inner.instance;
    } else {
      scheduleMicrotask(() => innerFromMicrotask = Inner.instance);
    }
    super.onInit();
  }
}

/// بالشكل الحرفي نفسه لـAdhanController.instance، وonInit يقرأ الخارجيَّ في
/// باديته المتزامنة كما يفعل AdhanController.onInit.
class Inner extends GetxController {
  static int onInitRuns = 0;

  static Inner get instance => GetInstance().putOrFind(() => Inner());

  late Outer seenOuter;

  @override
  void onInit() {
    onInitRuns++;
    seenOuter = Outer.instance;
    super.onInit();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Outer.onInitRuns = 0;
    Inner.onInitRuns = 0;
    Outer.innerFromSyncPrefix = null;
    Outer.innerFromMicrotask = null;
  });

  tearDown(Get.reset);

  test('(غ) القراءة المتزامنة للمتحكم الداخلي في بادئة onInit تُنفِّذ onInit '
      'الخارجي مرتين', () {
    final outer = Get.put<Outer>(Outer(readInnerSynchronously: true));
    final inner = Get.find<Inner>();

    expect(
      Outer.onInitRuns,
      2,
      reason: 'قراءةُ الخارجي داخل onInit الداخلي تعيد تشغيل onInit',
    );
    expect(Inner.onInitRuns, 1);
    expect(inner.seenOuter, same(outer));
    expect(Outer.innerFromSyncPrefix, same(inner));
  });

  test(
    '(غ-مؤجل) القراءة المؤجَّلة بمهمة صغرى تُنفِّذ onInit الخارجي مرة واحدة',
    () async {
      final outer = Get.put<Outer>(Outer());

      expect(Outer.onInitRuns, 1);
      expect(
        Get.isRegistered<Inner>(),
        isFalse,
        reason: 'لم يُنشأ الداخلي في البادئة المتزامنة',
      );

      await Future<void>.microtask(() {});

      expect(Outer.onInitRuns, 1);
      expect(Inner.onInitRuns, 1);
      expect(Outer.innerFromMicrotask, same(Get.find<Inner>()));
      expect(Get.find<Inner>().seenOuter, same(outer));
    },
  );
}
