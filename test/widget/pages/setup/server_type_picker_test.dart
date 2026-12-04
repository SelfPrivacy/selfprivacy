import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:selfprivacy/config/app_controller/inherited_app_controller.dart';
import 'package:selfprivacy/config/preferences_repository/datasources/preferences_datasource.dart';
import 'package:selfprivacy/config/preferences_repository/inherited_preferences_repository.dart';
import 'package:selfprivacy/illustrations/stray_deer.dart';
import 'package:selfprivacy/logic/cubit/server_installation/server_installation_cubit.dart';
import 'package:selfprivacy/logic/models/server_provider_location.dart';
import 'package:selfprivacy/ui/pages/setup/initializing/server_type_picker.dart';

import '../../../helpers/widget_harness.dart';

class _MockServerInstallationCubit extends Mock
    implements ServerInstallationCubit {}

class _MockPreferencesDataSource extends Mock
    implements PreferencesDataSource {}

void main() {
  setUpAll(setUpWidgetTestHarness);

  testWidgets('empty server region keeps the illustration and action visible', (
    final tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final preferences = _MockPreferencesDataSource();
    when(preferences.getLocale).thenAnswer((_) async => null);
    when(preferences.getDarkThemeModeFlag).thenAnswer((_) async => null);
    when(preferences.getSystemThemeModeFlag).thenAnswer((_) async => null);
    when(preferences.getOnboardingFlag).thenAnswer((_) async => false);

    final location = ServerProviderLocation(
      title: 'Falkenstein',
      identifier: 'fsn1',
      countryDisplayKey: 'countries.fsn1',
    );
    final cubit = _MockServerInstallationCubit();
    when(
      () => cubit.fetchAvailableTypesByLocation(location),
    ).thenAnswer((_) async => []);
    when(
      () => cubit.fetchAvailableAdditionalPricing(location),
    ).thenAnswer((_) async => null);

    var returnedToLocations = false;
    await pumpForTest(
      tester,
      InheritedPreferencesRepository(
        dataSource: preferences,
        child: InheritedAppController(
          child: Builder(
            builder: (final context) =>
                InheritedAppController.of(context).loaded
                ? SingleChildScrollView(
                    child: SelectTypePage(
                      location: location,
                      serverInstallationCubit: cubit,
                      backToLocationPickingCallback: () {
                        returnedToLocations = true;
                      },
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ),
    );

    final deer = find.byWidgetPredicate(
      (final widget) =>
          widget is CustomPaint && widget.painter is StrayDeerPainter,
    );
    await waitForContent(
      tester,
      () => deer.evaluate().isNotEmpty,
      'The region has no server options',
    );

    final action = find.text('Select something else');
    for (final viewport in [
      const Size(1600, 600),
      const Size(1600, 1000),
      const Size(280, 700),
    ]) {
      tester.view.physicalSize = viewport;
      await tester.pumpAndSettle();
      final size = tester.getSize(deer);
      expect(size.width, size.height);
      expect(size.width, lessThanOrEqualTo(viewport.width));
      expect(size.width, lessThanOrEqualTo(320));
      expect(size.height, lessThanOrEqualTo(viewport.height / 2));
      expect(action.hitTestable(), findsOneWidget);
    }

    await tester.tap(action);
    expect(returnedToLocations, isTrue);
  });
}
