import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reactive_forms/reactive_forms.dart';
import 'package:selfprivacy/logic/bloc/server_settings/server_settings_bloc.dart';
import 'package:selfprivacy/logic/connection/cache/cached_value.dart';
import 'package:selfprivacy/logic/models/job_draft.dart';
import 'package:selfprivacy/logic/models/telemetry_settings.dart';
import 'package:selfprivacy/ui/atoms/not_applied_label.dart';
import 'package:selfprivacy/ui/forms/legacy_material.dart' as legacy;
import 'package:selfprivacy/ui/molecules/cards/status_card.dart';
import 'package:selfprivacy/ui/pages/server/settings/telemetry/telemetry.dart';

import '../../../helpers/fixtures/telemetry_fixtures.dart';
import '../../../helpers/settings_page_scope.dart';
import '../../../helpers/widget_harness.dart';

void main() {
  setUpAll(setUpWidgetTestHarness);
  final enableTelemetry = find.byKey(const ValueKey('telemetry_enable'));
  final queueChange = find.byType(FilledButton);
  final headerValue = find.descendant(
    of: find
        .byWidgetPredicate(
          (final widget) =>
              widget is ReactiveTextField<String> &&
              widget.formControlName == 'value',
        )
        .first,
    matching: find.byType(legacy.TextField),
  );
  final removeHeader = find
      .widgetWithIcon(IconButton, Icons.delete_outline)
      .first;
  late List<TelemetryUpdate> submitted;
  var refreshes = 0;
  setUp(() {
    submitted = [];
    refreshes = 0;
  });

  Future<void> show(
    final WidgetTester tester, {
    final TextScaler? textScaler,
    final bool pending = false,
    final bool applying = false,
    final bool loaded = true,
    final bool telemetryEnabled = false,
    final bool memoryTracingEnabled = false,
    final Object? error,
    final Freshness freshness = Freshness.fresh,
  }) async {
    final settings = aTelemetrySettings(
      enable: telemetryEnabled,
      memoryTracingEnabled: memoryTracingEnabled,
    );
    final snapshot = CachedValue(
      data: loaded ? settings : null,
      support: DomainSupport.supported,
      freshness: freshness,
      lastError: error,
    );
    final state = applying
        ? ServerSettingsApplying(
            settings: const CachedValue(),
            channels: const CachedValue(),
            telemetry: snapshot,
          )
        : ServerSettingsReady(
            settings: const CachedValue(),
            channels: const CachedValue(),
            telemetry: snapshot,
            draft: [
              if (pending)
                ChangeTelemetrySettingsJob(settings: aTelemetryUpdate()),
            ],
          );
    await pumpForTest(
      tester,
      SettingsPageScope(
        state: state,
        onEvent: (final event) {
          if (event is TelemetrySettingsSelected) {
            submitted.add(event.settings);
          }
        },
        onRefresh: () => refreshes++,
        child: textScaler == null
            ? const TelemetryPage()
            : Builder(
                builder: (final context) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(textScaler: textScaler),
                  child: const TelemetryPage(),
                ),
              ),
      ),
    );
  }

  testWidgets(
    'master switch preserves disabled values and queues only on confirmation',
    (final tester) async {
      await show(tester);
      expect(find.text('Telemetry'), findsOneWidget);
      expect(find.byIcon(Icons.monitor_heart_outlined), findsOneWidget);
      final switches = tester
          .widgetList<legacy.SwitchListTile>(find.byType(legacy.SwitchListTile))
          .toList();
      expect(switches.first.onChanged, isNotNull);
      expect(
        switches.skip(1).every((final tile) => tile.onChanged == null),
        true,
      );
      expect(
        tester
            .widget<legacy.TextField>(find.byType(legacy.TextField).first)
            .enabled,
        false,
      );
      expect(
        tester
            .widgetList<IconButton>(
              find.widgetWithIcon(IconButton, Icons.delete_outline),
            )
            .every((final button) => button.onPressed == null),
        true,
      );
      await tester.tap(enableTelemetry);
      await tester.pump();
      expect(submitted, isEmpty);
      await tester.ensureVisible(queueChange);
      await tester.pumpAndSettle();
      await tester.tap(queueChange);
      await tester.pump();
      expect(submitted.single.enable, true);
      expect(submitted.single.uploadSystemLogs, true);
      expect(submitted.single.headers, isEmpty);
      expect(find.byType(AlertDialog), findsNothing);
      final warning = find.byKey(const ValueKey('telemetry_privacy_warning'));
      expect(warning, findsOneWidget);
      expect(
        tester.getTopLeft(warning).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(enableTelemetry).dy),
      );
      expect(
        tester.getBottomLeft(warning).dy,
        lessThan(
          tester
              .getTopLeft(find.byKey(const ValueKey('telemetry_api_traces')))
              .dy,
        ),
      );
      expect(find.byIcon(Icons.warning_amber_outlined), findsOneWidget);
    },
  );

  testWidgets(
    'header replacement stays obscured and reaches the queued input',
    (final tester) async {
      await show(tester);
      await tester.tap(enableTelemetry);
      await tester.pump();
      final secret = headerValue;
      await tester.ensureVisible(secret);
      await tester.enterText(secret, ' header-secret ');
      await tester.pump();
      expect(tester.widget<legacy.TextField>(secret).obscureText, true);
      await tester.ensureVisible(queueChange);
      await tester.tap(queueChange);
      await tester.pump();
      expect(submitted.single.headers, {'authorization': ' header-secret '});
    },
  );

  testWidgets('removing a saved header can be undone before queueing', (
    final tester,
  ) async {
    await show(tester, telemetryEnabled: true);
    final secret = headerValue;
    await tester.ensureVisible(secret);
    await tester.enterText(secret, 'replacement');
    await tester.pump();
    final remove = removeHeader;
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pump();
    final undo = find.widgetWithIcon(IconButton, Icons.undo);
    expect(undo, findsOneWidget);
    await tester.ensureVisible(undo);
    await tester.tap(undo);
    await tester.pump();
    expect(undo, findsNothing);
    expect(
      tester.widget<legacy.TextField>(secret).controller!.text,
      'replacement',
    );
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pump();
    await tester.ensureVisible(queueChange);
    await tester.tap(queueChange);
    await tester.pump();
    expect(submitted.single.headers, {'authorization': null});
  });

  for (final tracing in [false, true]) {
    testWidgets('both API rows explain their read-only state: $tracing', (
      final tester,
    ) async {
      await show(tester, memoryTracingEnabled: tracing);
      final apiRow = find.byKey(const ValueKey('telemetry_api_traces'));
      final memoryRow = find.byKey(const ValueKey('telemetry_memory_tracing'));
      expect(tester.widget<ListTile>(memoryRow).enabled, false);
      final api = tester.widget<Switch>(
        find.descendant(of: apiRow, matching: find.byType(Switch)),
      );
      final memory = tester.widget<Switch>(
        find.descendant(of: memoryRow, matching: find.byType(Switch)),
      );
      expect(api.onChanged, isNull);
      expect(api.value, false);
      expect(memory.onChanged, isNull);
      expect(memory.value, tracing);
      await tester.tap(enableTelemetry);
      await tester.pump();
      final enabledApi = tester.widget<Switch>(
        find.descendant(of: apiRow, matching: find.byType(Switch)),
      );
      expect(enabledApi.value, true);
      expect(enabledApi.onChanged, isNull);
      expect(tester.widget<ListTile>(memoryRow).enabled, true);
    });
  }

  testWidgets('queued status clears when the draft is removed', (
    final tester,
  ) async {
    await show(tester, pending: true);
    expect(find.byType(NotAppliedLabel), findsOneWidget);
    await show(tester);
    expect(find.byType(NotAppliedLabel), findsNothing);
  });

  testWidgets('stale telemetry can be refreshed without a gesture', (
    final tester,
  ) async {
    await show(tester, freshness: Freshness.stale);
    final initial = refreshes;
    await tester.tap(find.byType(StatusCard));
    expect(refreshes, initial + 1);
  });

  testWidgets('failed telemetry can be retried without exposing errors', (
    final tester,
  ) async {
    await show(tester, loaded: false, error: StateError('secret-sentinel'));
    final initial = refreshes;
    await tester.tap(find.byType(StatusCard));
    expect(refreshes, initial + 1);
    expect(find.textContaining('secret-sentinel'), findsNothing);
    expect(find.byType(ReactiveForm), findsNothing);
  });

  testWidgets('applying shows its operation card and disables editing', (
    final tester,
  ) async {
    await show(tester, applying: true);
    expect(find.byType(StatusCard), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('telemetry remains usable with large text in a narrow window', (
    final tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await show(
      tester,
      telemetryEnabled: true,
      textScaler: const TextScaler.linear(2),
    );
    expect(tester.takeException(), isNull);
    final secret = headerValue;
    await tester.ensureVisible(secret);
    await tester.enterText(secret, 'replacement');
    await tester.pump();
    final remove = removeHeader;
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
