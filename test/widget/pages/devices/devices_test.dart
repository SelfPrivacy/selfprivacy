import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:selfprivacy/config/connection_blocs.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/schema/server_api.graphql.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/server_api/server_api.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/server_api/server_mutation_result.dart';
import 'package:selfprivacy/logic/bloc/devices/devices_bloc.dart';
import 'package:selfprivacy/logic/connection/lifecycle/token_rotation.dart';
import 'package:selfprivacy/logic/connection/server_connection.dart';
import 'package:selfprivacy/logic/connection/server_connection_hub.dart';
import 'package:selfprivacy/logic/get_it/resources_model.dart';
import 'package:selfprivacy/logic/models/hive/server.dart';
import 'package:selfprivacy/logic/models/json/api_token.dart';
import 'package:selfprivacy/ui/molecules/list_items/device_item.dart';
import 'package:selfprivacy/ui/organisms/displays/key_display.dart';
import 'package:selfprivacy/ui/pages/devices/devices.dart';
import 'package:selfprivacy/ui/pages/devices/new_device.dart';

import '../../../helpers/fixtures/json_fixture.dart';
import '../../../helpers/fixtures/server_fixtures.dart';
import '../../../helpers/widget_harness.dart';

class _Api extends Mock implements ServerApi {}

class _Navigation extends Mock implements NavigationService {}

class _Resources extends Mock implements ResourcesModel {}

void main() {
  late _Api api;
  late ServerConnection connection;
  late DevicesBloc bloc;
  late List<ApiToken> tokens;
  late Server selected;
  late ServerConnectionHub hub;
  late StreamController<ResourcesModelEvent> changes;
  setUpAll(() async {
    await setUpWidgetTestHarness();
    registerFallbackValue(aServer());
  });
  setUp(() async {
    await getIt.reset();
    api = _Api();
    tokens = Query$GetApiTokens.fromJson(
      loadJsonFixture('graphql/domain_reads.json')['GetApiTokens']
          as Map<String, dynamic>,
    ).api.devices.map(ApiToken.fromGraphQL).toList();
    when(api.fetchApiVersion).thenAnswer((_) async => '3.6.0');
    when(api.getApiTokens).thenAnswer((_) async => tokens);
    selected = aServer();
    changes = StreamController<ResourcesModelEvent>.broadcast();
    final resources = _Resources();
    when(() => resources.servers).thenAnswer((_) => [selected]);
    when(() => resources.statusStream).thenAnswer((_) => changes.stream);
    when(() => resources.updateServerByUuid(any())).thenAnswer((
      final call,
    ) async {
      selected = call.positionalArguments.single as Server;
      changes.add(const ChangedServers());
    });
    hub = ServerConnectionHub(
      resourcesModel: resources,
      createApi: (_, _, _) => api,
    );
    connection = hub.active!;
    getIt.registerSingleton<NavigationService>(_Navigation());
    bloc = createDevicesBloc(
      hub.active!,
      showMessage: getIt<NavigationService>().showSnackBar,
    );
  });
  tearDown(() async {
    await bloc.close();
    connection.dispose();
    hub.dispose();
    await changes.close();
    await getIt.reset();
  });

  Future<void> showPage(
    final WidgetTester tester, {
    final Widget page = const DevicesPage(),
  }) async {
    tester.view.physicalSize = const Size(900, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await pumpForTest(tester, BlocProvider.value(value: bloc, child: page));
  }

  for (final outcome in ServerMutationOutcome.values) {
    testWidgets(
      'new device ${outcome.name} without a key does not claim unsent',
      (final tester) async {
        when(api.createDeviceToken).thenAnswer(
          (_) async => ServerMutationResult<String>(
            outcome: outcome,
            payload: const ServerMutationPayload.missing(),
            message: 'secret-sentinel',
          ),
        );
        await tester.runAsync(bloc.refresh);
        await showPage(tester, page: const NewDevicePage());
        await tester.runAsync(pumpEventQueue);
        await tester.pumpAndSettle();

        verify(api.createDeviceToken).called(1);
        expect(
          find.text('Operation was not sent to the server.'),
          findsNothing,
        );
        expect(find.text('No data'), findsOneWidget);
        expect(find.textContaining('secret-sentinel'), findsNothing);
        expect(find.byType(KeyDisplay), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsNothing);
      },
    );
  }

  testWidgets('new device displays a confirmed key', (final tester) async {
    when(api.createDeviceToken).thenAnswer(
      (_) async => ServerMutationResult<String>(
        outcome: ServerMutationOutcome.confirmed,
        payload: const ServerMutationPayload.available('fixture-device-key'),
      ),
    );
    await tester.runAsync(bloc.refresh);
    await showPage(tester, page: const NewDevicePage());
    await tester.runAsync(pumpEventQueue);
    await tester.pumpAndSettle();

    expect(
      tester.widget<KeyDisplay>(find.byType(KeyDisplay)).keyToDisplay,
      'fixture-device-key',
    );
    expect(find.text('No data'), findsNothing);
  });

  testWidgets('closing new device discards a late secret', (
    final tester,
  ) async {
    final pending = Completer<ServerMutationResult<String>>();
    when(api.createDeviceToken).thenAnswer((_) => pending.future);
    await tester.runAsync(bloc.refresh);
    await showPage(tester, page: const SizedBox.shrink());
    await tester.pumpWidget(
      wrapForTest(
        child: BlocProvider.value(value: bloc, child: const NewDevicePage()),
      ),
    );
    await tester.runAsync(pumpEventQueue);
    verify(api.createDeviceToken).called(1);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      pending.complete(
        ServerMutationResult<String>(
          outcome: ServerMutationOutcome.confirmed,
          payload: const ServerMutationPayload.available('late-secret'),
        ),
      );
      await pumpEventQueue();
    });
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(KeyDisplay), findsNothing);
    verifyNever(() => getIt<NavigationService>().showSnackBar(any()));
  });

  testWidgets(
    'the current device rotates its token without provider credential state',
    (final tester) async {
      when(api.refreshDeviceApiToken).thenAnswer(
        (_) async => ServerMutationResult(
          outcome: ServerMutationOutcome.confirmed,
          payload: const ServerMutationPayload.available('rotated-token'),
        ),
      );
      await tester.runAsync(bloc.refresh);
      await showPage(tester);
      await tester.tap(
        find.text(tokens.firstWhere((final token) => token.isCaller).name),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(
          find
              .descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(TextButton),
              )
              .last,
        );
        await pumpEventQueue();
      });
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(selected.hostingDetails.apiToken, 'rotated-token');
      expect(hub.active, same(connection));
    },
  );

  testWidgets(
    'confirming a device row dispatches once and retains it until confirmation',
    (final tester) async {
      final device = tokens.firstWhere((final token) => !token.isCaller);
      final pending = Completer<ServerMutationResult<void>>();
      when(
        () => api.deleteApiToken(device.name),
      ).thenAnswer((_) => pending.future);
      await tester.runAsync(bloc.refresh);
      await showPage(tester);
      await tester.tap(find.text(device.name));
      await tester.pumpAndSettle();
      final confirm = find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextButton),
          )
          .last;
      await tester.runAsync(() async {
        await tester.tap(confirm);
        await pumpEventQueue();
      });
      await tester.pump();
      expect(tester.takeException(), isNull);
      verify(() => api.deleteApiToken(device.name)).called(1);
      expect(bloc.state.pendingDeviceName, device.name);
      expect(find.text(device.name), findsOneWidget);
      await tester.runAsync(() async {
        pending.complete(
          ServerMutationResult(
            outcome: ServerMutationOutcome.confirmed,
            payload: const ServerMutationPayload.notExpected(),
          ),
        );
        await pumpEventQueue();
      });
      await tester.pumpAndSettle();
      expect(find.text(device.name), findsNothing);
      verifyNever(() => api.deleteApiToken(device.name));
    },
  );

  for (final replacement in [true, false]) {
    testWidgets(
      'an open revoke dialog ${replacement ? 'rejects replacement' : 'survives confirmed rotation'}',
      (final tester) async {
        final device = tokens.firstWhere((final token) => !token.isCaller);
        when(() => api.deleteApiToken(device.name)).thenAnswer(
          (_) async => ServerMutationResult(
            outcome: ServerMutationOutcome.confirmed,
            payload: const ServerMutationPayload.notExpected(),
          ),
        );
        await tester.runAsync(bloc.refresh);
        await showPage(tester);
        await tester.tap(find.text(device.name));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          if (replacement) {
            selected = aServer(uuid: 'replacement');
            changes.add(const ChangedServers());
            await pumpEventQueue();
            await bloc.refresh();
          } else {
            when(api.refreshDeviceApiToken).thenAnswer(
              (_) async => ServerMutationResult(
                outcome: ServerMutationOutcome.confirmed,
                payload: const ServerMutationPayload.available('rotated-token'),
              ),
            );
            expect(await hub.active!.rotateToken(), RotationOutcome.succeeded);
          }
          await pumpEventQueue();
        });
        await tester.pump();
        await tester.runAsync(() async {
          await tester.tap(find.widgetWithText(TextButton, 'Revoke'));
          await pumpEventQueue();
        });
        await tester.pump();
        if (replacement) {
          verifyNever(() => api.deleteApiToken(device.name));
          expect(bloc.state, isA<DevicesInitial>());
        } else {
          await tester.pumpAndSettle();
          verify(() => api.deleteApiToken(device.name)).called(1);
          expect(find.text(device.name), findsNothing);
        }
      },
    );
  }

  for (final outcome in ServerMutationOutcome.values) {
    testWidgets('visible list follows ${outcome.name} before polling', (
      final tester,
    ) async {
      await tester.runAsync(() async {
        await bloc.refresh();
      });
      await showPage(tester);
      final device = tokens.firstWhere((final token) => !token.isCaller);
      final pending = Completer<ServerMutationResult<void>>();
      when(
        () => api.deleteApiToken(device.name),
      ).thenAnswer((_) => pending.future);
      await tester.runAsync(() async {
        final deleting = bloc.stream.firstWhere(
          (final state) => state is DevicesDeleting,
        );
        bloc.add(DeleteDevice(device));
        await deleting;
      });
      await tester.pump();
      expect(find.text(device.name), findsOneWidget);
      final item = tester.widget<DeviceItem>(find.byKey(ValueKey(device.name)));
      expect(item.pending, isTrue);
      expect(item.enabled, isFalse);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.runAsync(() async {
        final loaded = bloc.stream.firstWhere(
          (final state) => state is DevicesLoaded,
        );
        pending.complete(
          ServerMutationResult(
            outcome: outcome,
            payload: const ServerMutationPayload.notExpected(),
          ),
        );
        await loaded;
      });
      await tester.pumpAndSettle();
      expect(
        find.text(device.name),
        outcome == ServerMutationOutcome.confirmed
            ? findsNothing
            : findsOneWidget,
      );
      expect(
        find.text('No other devices'),
        outcome == ServerMutationOutcome.confirmed
            ? findsOneWidget
            : findsNothing,
      );
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(
        find.text(tokens.firstWhere((final token) => token.isCaller).name),
        findsOneWidget,
      );
      verify(api.getApiTokens).called(1);
    });
  }

  testWidgets('missing current device shows Retry without fabricated rows', (
    final tester,
  ) async {
    when(api.getApiTokens).thenAnswer((_) async => []);
    await tester.runAsync(() async {
      await bloc.refresh();
    });
    await showPage(tester);
    expect(find.text('Could not load the device list.'), findsOneWidget);
    expect(find.byType(DeviceItem), findsNothing);
    expect(find.text('No other devices'), findsNothing);
    when(api.getApiTokens).thenAnswer((_) async => tokens);
    await tester.runAsync(() async {
      final loaded = bloc.stream.firstWhere((final state) => state.isLoaded);
      await tester.tap(find.text('Retry'));
      await loaded;
    });
    await tester.pumpAndSettle();
    expect(find.byType(DeviceItem), findsNWidgets(tokens.length));
    expect(find.text('Could not load the device list.'), findsNothing);
  });

  testWidgets('refresh failure retains rows with Retry', (final tester) async {
    await tester.runAsync(() async {
      await bloc.refresh();
    });
    await showPage(tester);
    when(api.getApiTokens).thenThrow(StateError('unavailable'));
    await tester.runAsync(() async {
      final failed = bloc.stream.firstWhere((final state) => state.hasError);
      await bloc.refresh();
      await failed;
    });
    await tester.pumpAndSettle();
    expect(find.byType(DeviceItem), findsNWidgets(tokens.length));
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Could not load the device list.'), findsOneWidget);
  });

  testWidgets('disabled and pending rows cannot open a dialog', (
    final tester,
  ) async {
    final device = tokens.firstWhere((final token) => !token.isCaller);
    var calls = 0;
    await pumpForTest(
      tester,
      DeviceItem(device: device, enabled: false, onRevoke: () => calls++),
    );
    await tester.tap(find.text(device.name));
    await tester.pump();
    expect(find.byType(AlertDialog), findsNothing);
    expect(calls, 0);
    await tester.pumpWidget(
      wrapForTest(
        child: DeviceItem(
          device: device,
          pending: true,
          onRevoke: () => calls++,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text(device.name));
    await tester.pump();
    expect(find.byType(AlertDialog), findsNothing);
    expect(calls, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('revoke confirmation supports intercepted actions', (
    final tester,
  ) async {
    final device = tokens.firstWhere((final token) => !token.isCaller);
    var calls = 0;
    await pumpForTest(
      tester,
      DeviceItem(device: device, onRevoke: () => calls++),
    );
    await tester.tap(find.text(device.name));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Revoke'));
    await tester.pumpAndSettle();
    expect(calls, 1);
  });
}
