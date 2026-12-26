import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:selfprivacy/illustrations/stray_deer.dart';
import 'package:selfprivacy/logic/cubit/server_installation/server_installation_cubit.dart';
import 'package:selfprivacy/logic/models/server_provider_location.dart';
import 'package:selfprivacy/ui/pages/setup/initializing/server_type_picker.dart';

import '../../../helpers/widget_harness.dart';

class _MockServerInstallationCubit extends Mock
    implements ServerInstallationCubit {}

void main() {
  setUpAll(setUpWidgetTestHarness);

  testWidgets('empty server region keeps the illustration and action visible', (
    final tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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
      SingleChildScrollView(
        child: SelectTypePage(
          location: location,
          serverInstallationCubit: cubit,
          backToLocationPickingCallback: () {
            returnedToLocations = true;
          },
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
