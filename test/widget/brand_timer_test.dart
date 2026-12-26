import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/config/localization.dart';
import 'package:selfprivacy/ui/atoms/timer/brand_timer.dart';

import '../helpers/widget_harness.dart';

void main() {
  setUpAll(setUpWidgetTestHarness);

  testWidgets('translates the countdown as soon as the locale changes', (
    final tester,
  ) async {
    final start = DateTime.utc(2026);
    final timer = BrandTimer(
      startDateTime: start,
      duration: const Duration(seconds: 30),
      now: () => start,
    );

    await tester.runAsync(() async {
      await tester.pumpWidget(
        EasyLocalization(
          supportedLocales: const [Locale('en'), Locale('ru')],
          path: 'assets/translations',
          startLocale: const Locale('en'),
          fallbackLocale: const Locale('en'),
          saveLocale: false,
          child: Builder(
            builder: (final context) => MaterialApp(
              localizationsDelegates: Localization.delegates(context),
              supportedLocales: context.supportedLocales,
              locale: context.locale,
              home: Scaffold(body: timer),
            ),
          ),
        ),
      );
    });
    try {
      final english = find.text('30 sec');
      await waitForContent(
        tester,
        () => english.evaluate().isNotEmpty,
        'English countdown',
      );

      final timerElement = tester.element(find.byType(BrandTimer));
      await tester.runAsync(() => timerElement.setLocale(const Locale('ru')));
      await waitForContent(
        tester,
        () => Localizations.localeOf(timerElement) == const Locale('ru'),
        'The timer must receive the new locale',
      );
      await tester.pump();

      expect(find.text('30 сек'), findsOneWidget);
      expect(english, findsNothing);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
