import 'dart:convert';
import 'dart:io';

import 'package:aqim/core/utils/helpers/app_themes.dart';
import 'package:aqim/presentation/qibla/domain/qibla_reading.dart';
import 'package:aqim/presentation/qibla/domain/qibla_style.dart';
import 'package:aqim/presentation/qibla/qibla.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _Translations extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {
    for (final lang in ['ar', 'en'])
      lang:
          (jsonDecode(File('assets/locales/$lang.json').readAsStringSync())
                  as Map<String, dynamic>)
              .map((key, value) => MapEntry(key, value.toString())),
  };
}

Widget host(
  Widget child, {
  String locale = 'ar',
  ThemeData? theme,
  double scale = 1,
}) => GetMaterialApp(
  locale: Locale(locale),
  supportedLocales: const [Locale('ar'), Locale('en')],
  translations: _Translations(),
  theme: theme ?? darkTheme,
  localizationsDelegates: const [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: true),
    child: child!,
  ),
  home: Scaffold(
    backgroundColor: (theme ?? darkTheme).colorScheme.primaryContainer,
    body: Center(child: child),
  ),
);

/// Compass canvases as the Qibla screen hands them to a style.
const _scenarios = [
  (name: 'small phone with large text', size: Size(320, 374), scale: 1.8),
  (name: 'regular phone', size: Size(390, 538), scale: 1.0),
  (name: 'landscape', size: Size(406, 308), scale: 1.0),
  (name: 'tablet', size: Size(700, 900), scale: 1.0),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final fonts = FontLoader('cairo')
      ..addFont(rootBundle.load('assets/fonts/Cairo-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Cairo-Bold.ttf'));
    await fonts.load();
    final materialFonts = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await materialFonts.load();
  });
  tearDown(() => Get.reset());

  final styles = <QiblaStyle, Widget Function(QiblaReading)>{
    QiblaStyle.arc: (reading) => QiblaArcStyle(reading: reading),
    QiblaStyle.orbit: (reading) => QiblaOrbitStyle(reading: reading),
    QiblaStyle.horizon: (reading) => QiblaHorizonStyle(reading: reading),
    QiblaStyle.digital: (reading) => QiblaDigitalStyle(reading: reading),
    QiblaStyle.star: (reading) => QiblaStarStyle(reading: reading),
  };
  const right = QiblaReading(bearing: 299.3, heading: 272);
  const left = QiblaReading(bearing: 272, heading: 299.3);
  const aligned = QiblaReading(bearing: 299.3, heading: 299.3);

  Future<void> pumpStyle(
    WidgetTester tester,
    Widget Function(QiblaReading) build,
    QiblaReading reading, {
    Size size = const Size(390, 538),
    double scale = 1,
    String locale = 'ar',
    ThemeData? theme,
  }) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Get.locale = Locale(locale);
    Get.addTranslations(_Translations().keys);
    await tester.pumpWidget(
      host(
        SizedBox.fromSize(size: size, child: build(reading)),
        locale: locale,
        theme: theme,
        scale: scale,
      ),
    );
    // Let implicit animations reach the values of this reading.
    await tester.pumpAndSettle();
  }

  test('the registry covers exactly the reading-driven styles', () {
    expect(qiblaStyleRegistry.keys, unorderedEquals(styles.keys));
  });

  test('every reading-driven style is a StatelessWidget', () {
    for (final build in styles.values) {
      expect(build(right), isNot(isA<StatefulWidget>()));
    }
  });

  group('Qibla styles', () {
    for (final entry in styles.entries) {
      final style = entry.key;
      final build = entry.value;

      for (final scenario in _scenarios) {
        testWidgets(
          '${style.id} lays out on a ${scenario.name} without overflowing',
          (tester) async {
            final themes = [darkTheme, blueTheme];
            for (final reading in [right, left, aligned]) {
              for (final theme in themes) {
                await pumpStyle(
                  tester,
                  build,
                  reading,
                  size: scenario.size,
                  scale: scenario.scale,
                  locale: theme == blueTheme ? 'en' : 'ar',
                  theme: theme,
                );
                expect(
                  tester.takeException(),
                  isNull,
                  reason: '${style.id} ${scenario.name} ${reading.offset}',
                );
              }
            }
          },
        );
      }

      testWidgets('${style.id} tells the user to turn right', (tester) async {
        await pumpStyle(tester, build, right);

        expect(find.textContaining('أدر يمينًا'), findsOneWidget);
        expect(find.textContaining('أنت على القبلة'), findsNothing);
      });

      testWidgets('${style.id} tells the user to turn left', (tester) async {
        await pumpStyle(tester, build, left);

        expect(find.textContaining('أدر يسارًا'), findsOneWidget);
      });

      testWidgets('${style.id} confirms alignment with text', (tester) async {
        await pumpStyle(tester, build, aligned);

        expect(find.text('أنت على القبلة'), findsOneWidget);
        expect(find.textContaining('أدر'), findsNothing);
      });

      testWidgets('${style.id} announces the turn for screen readers', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        try {
          // Screen-reader wording belongs to the registry, which the host renders.
          await pumpStyle(
            tester,
            (reading) => Builder(
              builder: (context) =>
                  qiblaStyleRegistry[style]!.present(context, reading),
            ),
            right,
          );

          expect(find.bySemanticsLabel(RegExp('يمينك')), findsOneWidget);
        } finally {
          handle.dispose();
        }
      });
    }
  });

  testWidgets('orbit explains where the user should end up', (tester) async {
    await pumpStyle(tester, styles[QiblaStyle.orbit]!, right);

    expect(find.textContaining('أسفل الكعبة'), findsOneWidget);
  });

  testWidgets('digital reports a reliable compass', (tester) async {
    await pumpStyle(
      tester,
      styles[QiblaStyle.digital]!,
      const QiblaReading(bearing: 299.3, heading: 272, accuracy: 5),
    );

    expect(find.textContaining('عالية'), findsOneWidget);
    expect(find.textContaining('منخفضة'), findsNothing);
  });

  testWidgets('digital warns about a disturbed compass', (tester) async {
    await pumpStyle(
      tester,
      styles[QiblaStyle.digital]!,
      const QiblaReading(bearing: 299.3, heading: 272, shouldCalibrate: true),
    );

    expect(find.textContaining('منخفضة'), findsOneWidget);
    expect(find.textContaining('عالية'), findsNothing);
  });

  testWidgets('every style warns when the compass is disturbed', (
    tester,
  ) async {
    for (final build in styles.values.where(
      (build) => build != styles[QiblaStyle.digital],
    )) {
      await pumpStyle(
        tester,
        build,
        const QiblaReading(bearing: 299.3, heading: 272, accuracy: 40),
      );

      expect(find.textContaining('منخفضة'), findsOneWidget);
    }
  });
}
