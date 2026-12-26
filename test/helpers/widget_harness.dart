import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/config/localization.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> setUpWidgetTestHarness() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await EasyLocalization.ensureInitialized();
}

Widget wrapForTest({required Widget child}) => EasyLocalization(
  supportedLocales: const [Locale('en')],
  path: 'assets/translations',
  fallbackLocale: const Locale('en'),
  useFallbackTranslations: true,
  saveLocale: false,
  child: Builder(
    builder: (context) => MaterialApp(
      localizationsDelegates: Localization.delegates(context),
      supportedLocales: context.supportedLocales,
      locale: context.locale,
      home: Scaffold(body: child),
    ),
  ),
);

Future<void> pumpForTest(WidgetTester tester, Widget child) async {
  await tester.runAsync(() async {
    await tester.pumpWidget(wrapForTest(child: child));
    await Future<void>.delayed(Duration.zero);
  });
  await tester.pumpAndSettle();
}

Future<void> waitForContent(
  WidgetTester tester,
  bool Function() ready,
  String reason,
) async {
  for (var attempt = 0; attempt < 100 && !ready(); attempt++) {
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await tester.pump();
  }
  expect(ready(), isTrue, reason: reason);
}
