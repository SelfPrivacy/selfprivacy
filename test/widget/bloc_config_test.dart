import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pub_semver/pub_semver.dart';
import 'package:selfprivacy/config/app_controller/inherited_app_controller.dart';
import 'package:selfprivacy/config/bloc_config.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/config/hive_config.dart';
import 'package:selfprivacy/config/localization.dart';
import 'package:selfprivacy/config/preferences_repository/datasources/preferences_hive_datasource.dart';
import 'package:selfprivacy/config/preferences_repository/inherited_preferences_repository.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/schema/server_api.graphql.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/schema/server_settings.graphql.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/server_api/server_api.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/server_api/server_mutation_result.dart';
import 'package:selfprivacy/logic/bloc/services/services_bloc.dart';
import 'package:selfprivacy/logic/bloc/users/users_bloc.dart';
import 'package:selfprivacy/logic/connection/lifecycle/token_rotation.dart';
import 'package:selfprivacy/logic/connection/server_connection_hub.dart';
import 'package:selfprivacy/logic/cubit/client_jobs/client_jobs_cubit.dart';
import 'package:selfprivacy/logic/cubit/server_installation/server_installation_cubit.dart';
import 'package:selfprivacy/logic/cubit/server_installation/server_installation_repository.dart';
import 'package:selfprivacy/logic/get_it/resources_model.dart';
import 'package:selfprivacy/logic/models/credential_policy.dart';
import 'package:selfprivacy/logic/models/job_draft.dart';
import 'package:selfprivacy/logic/models/json/api_token.dart';
import 'package:selfprivacy/logic/models/json/server_job.dart';
import 'package:selfprivacy/logic/models/provider_credential_reference.dart';
import 'package:selfprivacy/logic/models/system_settings.dart';
import 'package:selfprivacy/logic/models/update_channels.dart';
import 'package:selfprivacy/logic/providers/providers_controller.dart';
import 'package:selfprivacy/ui/forms/legacy_material.dart' as legacy;
import 'package:selfprivacy/ui/molecules/cards/radio_selection_card.dart';
import 'package:selfprivacy/ui/organisms/jobs/jobs_content.dart';
import 'package:selfprivacy/ui/pages/more/about_application.dart';
import 'package:selfprivacy/ui/pages/more/app_settings/app_settings.dart';
import 'package:selfprivacy/ui/pages/more/console/console_page.dart';
import 'package:selfprivacy/ui/pages/more/more.dart';
import 'package:selfprivacy/ui/pages/providers/providers.dart';
import 'package:selfprivacy/ui/pages/server/settings/credential_policy/credential_policy.dart';
import 'package:selfprivacy/ui/pages/server/settings/telemetry/telemetry.dart';
import 'package:selfprivacy/ui/pages/server/settings/update_channel/select_update_channel.dart';
import 'package:selfprivacy/ui/pages/server_storage/binds_migration/services_migration.dart';
import 'package:selfprivacy/ui/pages/services/services.dart';
import 'package:selfprivacy/ui/pages/setup/recovering/recovery_routing.dart';
import 'package:selfprivacy/ui/pages/users/users.dart';
import 'package:selfprivacy/ui/router/router.dart';
import 'package:selfprivacy/utils/show_jobs_modal.dart';
import 'package:timezone/data/latest_all.dart';

import '../fakes/hive/in_memory_hive.dart';
import '../helpers/fixtures/credential_fixtures.dart';
import '../helpers/fixtures/domain_mutation_fixtures.dart';
import '../helpers/fixtures/json_fixture.dart';
import '../helpers/fixtures/server_fixtures.dart';
import '../helpers/fixtures/service_fixtures.dart';
import '../helpers/fixtures/system_settings_fixtures.dart';
import '../helpers/fixtures/telemetry_fixtures.dart';
import '../helpers/fixtures/update_channels_fixtures.dart';
import '../helpers/widget_harness.dart';

class _Api extends Mock implements ServerApi {}

class _Box extends Mock implements Box {}

extension on RootRouter {
  StackRouter? get mainRouter =>
      innerRouterOf<StackRouter>(MainShellRoute.name);
  StackRouter? get serverRouter =>
      mainRouter?.innerRouterOf<StackRouter>(RootRoute.name);
}

void main() {
  setUpAll(setUpWidgetTestHarness);
  setUpAll(initializeTimeZones);
  setUpAll(() => registerFallbackValue(CredentialPolicy.any));
  setUpAll(() => registerFallbackValue(aTelemetryUpdate()));
  late ResourcesModel resources;
  late ServerConnectionHub hub;
  late _Api api;
  setUp(() async {
    PackageInfo.setMockInitialValues(
      appName: 'SelfPrivacy',
      packageName: 'org.selfprivacy.app',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    await setUpInMemoryHive();
    await Hive.openBox(BNames.resourcesBox);
    await Hive.openBox(BNames.serverInstallationBox);
    await Hive.openBox(BNames.wizardDataBox);
    final preferences = await Hive.openBox(BNames.appSettingsBox);
    await preferences.put(BNames.shouldShowOnboarding, false);
    resources = ResourcesModel()..init();
    api = _Api();
    hub = ServerConnectionHub(
      resourcesModel: resources,
      createApi: (_, _, _) => api,
    );
    getIt
      ..registerSingleton<ResourcesModel>(resources)
      ..registerSingleton<ServerConnectionHub>(hub)
      ..registerSingleton<WizardDataModel>(WizardDataModel())
      ..registerSingleton<ApiConfigModel>(ApiConfigModel())
      ..registerSingleton<ConsoleModel>(ConsoleModel())
      ..registerSingleton<DeveloperSettingsModel>(DeveloperSettingsModel())
      ..registerSingleton<NavigationService>(NavigationService());
  });

  Future<void> pumpApp(
    final WidgetTester tester,
    final RootRouter router, {
    final List<Locale> supportedLocales = const [Locale('en')],
    final String? initialPath,
    final VoidCallback? afterFrame,
  }) async {
    final initialPage = switch (initialPath) {
      '/' => ProvidersPage,
      null => UsersPage,
      _ => AppSettingsPage,
    };
    if (initialPath != null) {
      tester.binding.platformDispatcher.defaultRouteNameTestValue = initialPath;
      addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
      );
    }
    await tester.runAsync(() async {
      await tester.pumpWidget(
        EasyLocalization(
          supportedLocales: supportedLocales,
          path: 'assets/translations',
          saveLocale: false,
          child: InheritedPreferencesRepository(
            dataSource: PreferencesHiveDataSource(),
            child: InheritedAppController(
              child: Builder(
                builder: (final context) {
                  final app = InheritedAppController.of(context);
                  if (!app.loaded) {
                    return const SizedBox.shrink();
                  }
                  return BlocAndProviderConfig(
                    child: MaterialApp.router(
                      scaffoldMessengerKey:
                          getIt<NavigationService>().scaffoldMessengerKey,
                      theme: app.lightTheme,
                      darkTheme: app.darkTheme,
                      themeMode: app.themeMode,
                      localizationsDelegates: Localization.delegates(context),
                      supportedLocales: context.supportedLocales,
                      locale: context.locale,
                      routerConfig: router.config(
                        deepLinkBuilder: initialPath != null
                            ? router.buildDeepLink
                            : (_) => const DeepLink([
                                MainShellRoute(
                                  children: [
                                    RootRoute(children: [UsersRoute()]),
                                  ],
                                ),
                              ]),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      afterFrame?.call();
      for (
        var attempt = 0;
        attempt < 100 && find.byType(initialPage).evaluate().isEmpty;
        attempt++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await tester.pump();
        afterFrame?.call();
      }
    });
    expect(
      find.byType(initialPage),
      findsOneWidget,
      reason:
          '${router.currentHierarchy()}\n'
          'Mounted: ${find.byType(initialPage, skipOffstage: false).evaluate().length}, '
          'server navigator: ${router.serverRouter?.hasEntries}',
    );
    await tester.pump(const Duration(milliseconds: 500));
    afterFrame?.call();
  }

  testWidgets('desktop startup shows Providers and Operations together', (
    final tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(ProvidersController.clearProviders);
    await tester.runAsync(() async {
      await resources.addServer(aServer());
      await resources.addDnsProviderToken(aDnsProviderCredential());
    });
    final router = RootRouter(getIt<NavigationService>().navigatorKey);
    final panel = find.byKey(const Key('PrimaryNavigationDrawer'));
    final providersDestination = find.descendant(
      of: panel,
      matching: find.text('Providers'),
    );
    final operations = find.byTooltip('Operations');
    final positions = <Offset>[];
    try {
      await pumpApp(
        tester,
        router,
        initialPath: '/',
        afterFrame: () {
          if (panel.hitTestable().evaluate().isEmpty) {
            return;
          }
          expect(find.byType(ProvidersPage), findsOneWidget);
          expect(operations.hitTestable(), findsOneWidget);
          expect(find.text('SelfPrivacy'), findsNothing);
          positions.add(tester.getTopLeft(providersDestination));
        },
      );
      expect(positions, isNotEmpty);
      expect(positions.toSet(), hasLength(1));
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      router.dispose();
    }
  });

  testWidgets(
    'predictive back restores More navigation after console and settings',
    (final tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final router = RootRouter(getIt<NavigationService>().navigatorKey);

      Future<void> gesture(
        final String method, [
        final double? progress,
      ]) async {
        const channel = SystemChannels.backGesture;
        final event = progress == null
            ? null
            : {
                'touchOffset': [5.0 + 300 * progress, 300.0],
                'progress': progress,
                'swipeEdge': 0,
              };
        await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(MethodCall(method, event)),
          (_) {},
        );
        await tester.pump();
      }

      try {
        await pumpApp(tester, router, initialPath: '/');
        await tester.tap(find.text('More'));
        await tester.pumpAndSettle();
        final bar = find.byType(NavigationBar).hitTestable();
        for (final (title, page) in [
          ('Console', ConsolePage),
          ('Application settings', AppSettingsPage),
        ]) {
          await tester.ensureVisible(find.text(title));
          await tester.tap(find.text(title));
          await tester.pumpAndSettle();
          final navigator = Navigator.of(tester.element(find.byType(page)));
          expect(bar, findsNothing);
          await gesture('startBackGesture', 0);
          expect(navigator.userGestureInProgress, isTrue);
          for (final progress in [0.1, 0.3, 0.5, 0.7, 0.9]) {
            await tester.pump(const Duration(milliseconds: 100));
            await gesture('updateBackGestureProgress', progress);
          }
          await gesture('commitBackGesture');
          await tester.pumpAndSettle();
          expect(find.byType(MorePage), findsOneWidget);
          expect(bar, findsOneWidget, reason: title);
        }
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        router.dispose();
      }
    },
  );

  for (final width in [720.0, 1200.0]) {
    testWidgets(
      'desktop panel stays mounted during More transitions at $width',
      (final tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final router = RootRouter(getIt<NavigationService>().navigatorKey);
        try {
          await pumpApp(tester, router);
          final server = aServer();
          await tester.runAsync(() async {
            await resources.addServer(server);
            await pumpEventQueue();
          });
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          final serverRouter = router.serverRouter!;
          await serverRouter.replaceAll([const MoreRoute()]);
          await tester.pumpAndSettle();
          final panel = width == 720
              ? find.byType(NavigationRail)
              : find.byKey(const Key('PrimaryNavigationDrawer'));
          final originalPanel = tester.element(panel);
          final position = tester.getTopLeft(panel);
          for (final route in [
            const AppSettingsRoute(),
            const AboutApplicationRoute(),
            const DeveloperSettingsRoute(),
            const TokensRoute(),
            AddServerProviderTokenRoute(server: server),
            AddProviderTokenRoute(kind: ProviderCredentialKind.backups),
            UserDetailsRoute(login: 'root'),
            const RecoveryKeyRoute(),
            const DevicesRoute(),
          ]) {
            unawaited(serverRouter.push(route));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 120));
            expect(router.topRoute.name, route.routeName);
            expect(panel, findsOneWidget, reason: route.routeName);
            expect(tester.element(panel), same(originalPanel));
            expect(tester.getTopLeft(panel), position);
            await tester.pump(const Duration(milliseconds: 500));
            await router.maybePopTop();
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 120));
            expect(panel, findsOneWidget, reason: route.routeName);
            expect(tester.element(panel), same(originalPanel));
            expect(tester.getTopLeft(panel), position);
            await tester.pump(const Duration(milliseconds: 500));
            expect(find.byType(MorePage), findsOneWidget);
          }
          unawaited(serverRouter.push(const AppSettingsRoute()));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          await tester.tap(
            find.descendant(of: panel, matching: find.text('Users')),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expect(router.topRoute.name, UsersRoute.name);
          expect(tester.element(panel), same(originalPanel));
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          router.dispose();
        }
      },
    );
  }

  testWidgets(
    'a direct settings link can return to the main section on mobile',
    (final tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final router = RootRouter(getIt<NavigationService>().navigatorKey);
      try {
        await pumpApp(tester, router, initialPath: '/app-settings-route');
        expect(find.byType(AppSettingsPage), findsOneWidget);
        expect(find.byType(NavigationBar).hitTestable(), findsNothing);
        await router.maybePopTop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(ProvidersPage), findsOneWidget);
        expect(find.byType(NavigationBar).hitTestable(), findsOneWidget);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        router.dispose();
      }
    },
  );

  testWidgets('back from the recovery entry returns to the main shell', (
    final tester,
  ) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = RootRouter(getIt<NavigationService>().navigatorKey);
    try {
      await pumpApp(tester, router);
      unawaited(router.push(const RecoveryRoutingRoute()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await waitForContent(
        tester,
        () => find.byType(RecoveryRoutingPage).evaluate().isNotEmpty,
        'The recovery route must open',
      );

      await tester.tap(find.byType(AutoLeadingButton).hitTestable());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(router.current.name, MainShellRoute.name);
      expect(find.byType(UsersPage), findsOneWidget);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      router.dispose();
    }
  });

  testWidgets(
    'channel settings use actual state, queue locally and reset with the server',
    (final tester) async {
      final router = RootRouter(getIt<NavigationService>().navigatorKey);
      await pumpApp(tester, router);
      await tester.runAsync(() async {
        await resources.addServer(aServer());
        await pumpEventQueue();
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final connection = hub.active!;
      final current = anUpdateChannels().currentChannel;
      final channels = UpdateChannels(
        currentChannel: current,
        channels: [current, testUpdateChannel],
      );
      when(api.getUpdateChannels).thenAnswer((_) async => channels);
      final settings = SystemSettings.fromGraphQL(
        Query$SystemSettings.fromJson(
          loadJsonFixture('graphql/domain_reads.json')['SystemSettings']
              as Map<String, dynamic>,
        ).system,
      );
      when(api.getSystemSettings).thenAnswer((_) async => settings);
      connection.cache
        ..setVersion(Version(3, 8, 9))
        ..settings.push(settings);
      final serverRouter = router.serverRouter!;
      unawaited(serverRouter.push(const ServerSettingsRoute()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Update channel'), findsNothing);
      connection.cache
        ..setVersion(Version(3, 9, 0))
        ..updateChannels.push(channels);
      await waitForContent(
        tester,
        () => find.text('Stable channel').evaluate().isNotEmpty,
        'The settings row must display the current channel',
      );
      expect(find.text('Stable channel'), findsOneWidget);
      await tester.tap(find.text('Update channel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SelectUpdateChannelPage), findsOneWidget);
      final jobs = tester
          .element(find.byType(SelectUpdateChannelPage))
          .read<JobsCubit>();
      await tester.tap(find.text('Test channel'));
      await tester.pump();
      await tester.ensureVisible(find.text('Queue change'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Queue change'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        jobs.state.draft.whereType<ChangeUpdateChannelJob>().single.channelId,
        'test-channel',
      );
      expect(find.textContaining('Test channel'), findsOneWidget);
      verifyNever(() => api.setUpdateChannel(any()));
      await tester.tap(find.text('Update channel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        tester
            .widgetList<RadioSelectionCard>(find.byType(RadioSelectionCard))
            .last
            .isSelected,
        isTrue,
      );
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tester.runAsync(() async {
        await resources.addServer(aServer(uuid: 'replacement'));
        await pumpEventQueue();
        await hub.selectServer('replacement');
        await pumpEventQueue();
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SelectUpdateChannelPage), findsNothing);
      expect(
        connection.changeDraft.value.single,
        isA<ChangeUpdateChannelJob>(),
      );
      expect(hub.active!.changeDraft.value, isEmpty);
      verifyNever(() => api.setUpdateChannel(any()));
      await tester.pumpWidget(const SizedBox.shrink());
      hub.dispose();
      await tester.pump();
      router.dispose();
    },
  );

  testWidgets(
    'credential policy stays queued on its server when switching with an open editor',
    (final tester) async {
      final router = RootRouter(getIt<NavigationService>().navigatorKey);
      await pumpApp(tester, router);
      await tester.runAsync(() async {
        await resources.addServer(aServer());
        await pumpEventQueue();
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final connection = hub.active!;
      when(
        api.getCredentialPolicy,
      ).thenAnswer((_) async => CredentialPolicy.any);
      connection.cache
        ..setVersion(Version(3, 9, 0))
        ..credentialPolicy.push(CredentialPolicy.any);
      final serverRouter = router.serverRouter!;
      unawaited(serverRouter.push(const CredentialPolicyRoute()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final jobs = tester
          .element(find.byType(CredentialPolicyPage))
          .read<JobsCubit>();
      await tester.ensureVisible(find.text('Multi-factor authentication'));
      await tester.tap(find.text('Multi-factor authentication'));
      await tester.pump();
      expect(connection.changeDraft.value, isEmpty);
      await tester.ensureVisible(find.text('Queue change'));
      await tester.tap(find.text('Queue change'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(jobs.state.draft.single, isA<ChangeCredentialPolicyJob>());
      expect(connection.credentialPolicy.value.data, CredentialPolicy.any);
      verifyNever(() => api.setCredentialPolicy(any()));
      unawaited(serverRouter.push(const CredentialPolicyRoute()));
      await tester.pumpAndSettle();
      expect(find.text('Not applied'), findsOneWidget);
      expect(
        tester
            .widgetList<RadioSelectionCard>(find.byType(RadioSelectionCard))
            .map((final card) => card.isSelected),
        [false, true, false],
      );
      await tester.ensureVisible(find.text('Passkey'));
      await tester.tap(find.text('Passkey'));
      await tester.pump();
      expect(find.byType(CredentialPolicyPage), findsOneWidget);
      await tester.runAsync(() async {
        await resources.addServer(aServer(uuid: 'replacement'));
        await pumpEventQueue();
        await hub.selectServer('replacement');
        await pumpEventQueue();
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(CredentialPolicyPage), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(hub.active!.changeDraft.value, isEmpty);
      expect(
        (connection.changeDraft.value.single as ChangeCredentialPolicyJob)
            .policy,
        CredentialPolicy.mfa,
      );
      verifyNever(() => api.setCredentialPolicy(any()));
      await tester.pumpWidget(const SizedBox.shrink());
      hub.dispose();
      await tester.pump();
      router.dispose();
    },
  );

  testWidgets(
    'telemetry editor preserves edits and binds queued changes to its server',
    (final tester) async {
      final router = RootRouter(getIt<NavigationService>().navigatorKey);
      await pumpApp(tester, router);
      await tester.runAsync(() async {
        await resources.addServer(aServer());
        await pumpEventQueue();
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final connection = hub.active!;
      when(
        api.getTelemetrySettings,
      ).thenAnswer((_) async => aTelemetrySettings());
      connection.cache
        ..setVersion(Version(3, 9, 0))
        ..telemetry.push(aTelemetrySettings());
      final serverRouter = router.serverRouter!;
      unawaited(serverRouter.push(const TelemetryRoute()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enable telemetry'));
      await tester.pump();
      expect(connection.changeDraft.value, isEmpty);
      await tester.ensureVisible(find.text('Queue change'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Queue change'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        connection.changeDraft.value.single,
        isA<ChangeTelemetrySettingsJob>(),
      );
      expect(connection.telemetry.value.data!.enable, false);
      verifyNever(() => api.setTelemetrySettings(any()));

      unawaited(serverRouter.push(const TelemetryRoute()));
      await tester.pumpAndSettle();
      expect(find.text('Not applied'), findsOneWidget);
      final endpoint = find.widgetWithText(
        legacy.TextField,
        'Collector endpoint',
      );
      await tester.ensureVisible(endpoint);
      await tester.enterText(endpoint, 'https://edited.example.org:443');
      connection.cache.telemetry.push(
        aTelemetrySettings(endpoint: 'https://server.example.org:4317'),
      );
      await tester.pump();
      expect(
        tester.widget<legacy.TextField>(endpoint).controller!.text,
        'https://edited.example.org:443',
      );
      connection.changeDraft.remove(connection.changeDraft.value.single.id);
      await tester.pump();
      expect(find.text('Not applied'), findsNothing);
      expect(
        tester.widget<legacy.TextField>(endpoint).controller!.text,
        'https://edited.example.org:443',
      );

      await tester.runAsync(() async {
        await resources.addServer(aServer(uuid: 'replacement'));
        await pumpEventQueue();
        await hub.selectServer('replacement');
        await pumpEventQueue();
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(TelemetryPage), findsNothing);
      expect(hub.active!.changeDraft.value, isEmpty);
      verifyNever(() => api.setTelemetrySettings(any()));
      await tester.pumpWidget(const SizedBox.shrink());
      hub.dispose();
      await tester.pump();
      router.dispose();
    },
  );

  for (final deviceZone in [null, 'Unknown/Timezone', 'Asia/Kathmandu']) {
    final useDevice = deviceZone == 'Asia/Kathmandu';
    testWidgets(
      'timezone editor queues only after explicit confirmation: device=$deviceZone',
      (final tester) async {
        const timezoneChannel = MethodChannel('flutter_timezone');
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          timezoneChannel,
          (final call) async {
            if (call.method == 'getAvailableTimezones') {
              return <String>[];
            }
            if (deviceZone == null) {
              throw PlatformException(code: 'unavailable');
            }
            return deviceZone;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            timezoneChannel,
            null,
          ),
        );
        final router = RootRouter(getIt<NavigationService>().navigatorKey);
        await pumpApp(tester, router);
        await tester.runAsync(() async {
          await resources.addServer(aServer());
          await pumpEventQueue();
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        final connection = hub.active!;
        connection.cache.setVersion(Version(3, 9, 0));
        connection.cache.settings.push(aSystemSettings());
        final serverRouter = router.serverRouter!;
        unawaited(serverRouter.push(const SelectTimezoneRoute()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Device time zone'), findsOneWidget);
        if (!useDevice) {
          expect(
            find.text('Could not detect the device time zone'),
            findsOneWidget,
          );
        }
        expect(find.byType(TextField), findsNothing);
        final createButton = find.widgetWithText(FilledButton, 'Queue change');
        final initialButtonRect = tester.getRect(createButton);
        final scrollable = find
            .descendant(
              of: find.byType(CustomScrollView).last,
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.drag(scrollable, const Offset(0, -2400));
        await tester.pumpAndSettle();
        expect(tester.getRect(createButton), initialButtonRect);
        expect(find.byIcon(Icons.search).hitTestable(), findsOneWidget);
        await tester.tap(find.byIcon(Icons.search));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byType(TextField),
          useDevice ? 'Kathmandu' : 'UTC',
        );
        await tester.pump();
        final utc = find.widgetWithText(
          RadioListTile<String>,
          useDevice ? 'Device time zone' : 'UTC',
        );
        await tester.scrollUntilVisible(utc, 100, scrollable: scrollable);
        await tester.tap(utc);
        await tester.pump();
        expect(connection.changeDraft.value, isEmpty);
        if (deviceZone == 'Unknown/Timezone') {
          await serverRouter.maybePop();
          await tester.pumpAndSettle();
          expect(find.byType(TextField), findsNothing);
          final lastZone = find.byKey(const ValueKey('Pacific/Kiritimati'));
          await tester.scrollUntilVisible(
            lastZone,
            600,
            maxScrolls: 200,
            scrollable: scrollable,
          );
          await tester.tap(lastZone);
          await tester.pump();
          expect(tester.getRect(createButton), initialButtonRect);
          expect(connection.changeDraft.value, isEmpty);
        }
        if (useDevice) {
          tester.view.viewInsets = FakeViewPadding(
            bottom: 300 * tester.view.devicePixelRatio,
          );
          addTearDown(tester.view.resetViewInsets);
          await tester.pumpAndSettle();
          expect(
            tester.getRect(createButton).bottom,
            lessThan(
              tester.view.physicalSize.height / tester.view.devicePixelRatio -
                  300,
            ),
          );
        }
        expect(createButton.hitTestable(), findsOneWidget);
        await tester.tap(find.text('Queue change'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(
          (connection.changeDraft.value.single as ChangeServerTimezoneJob)
              .timezone,
          useDevice
              ? 'Asia/Kathmandu'
              : deviceZone == 'Unknown/Timezone'
              ? 'Pacific/Kiritimati'
              : 'UTC',
        );
        expect(serverRouter.current.name, isNot(SelectTimezoneRoute.name));
        verifyNever(() => api.setTimezone(any()));
        await tester.pumpWidget(const SizedBox.shrink());
        hub.dispose();
        await tester.pump();
        router.dispose();
      },
    );
  }

  for (final switching in [false, true]) {
    testWidgets(
      'server change preserves global routes and resets details: switching=$switching',
      (final tester) async {
        final router = RootRouter(getIt<NavigationService>().navigatorKey);
        await pumpApp(tester, router);
        await tester.runAsync(() async {
          await resources.addServer(aServer());
          await pumpEventQueue();
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await waitForContent(
          tester,
          () => find.byType(UsersPage).evaluate().isNotEmpty,
          'The users section must survive installation',
        );
        final original = hub.active!;
        final firstUsers = tester
            .element(find.byType(UsersPage))
            .read<UsersBloc>();
        final serverRouter = router.serverRouter!;
        unawaited(serverRouter.push(const DevicesRoute()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        when(api.refreshDeviceApiToken).thenAnswer(
          (_) async => ServerMutationResult(
            outcome: ServerMutationOutcome.confirmed,
            payload: const ServerMutationPayload.available('replacement'),
          ),
        );
        await tester.runAsync(() async {
          expect(await hub.active!.rotateToken(), RotationOutcome.succeeded);
          final app = InheritedAppController.of(
            tester.element(find.byType(UsersPage, skipOffstage: false)),
          );
          await app.setDarkThemeModeFlag(useDark: true);
          await pumpEventQueue();
        });
        await tester.pump();
        expect(router.serverRouter, same(serverRouter));
        expect(serverRouter.current.name, DevicesRoute.name);
        expect(firstUsers.isClosed, isFalse);
        unawaited(serverRouter.push(const ConsoleRoute()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        final console = tester.state(find.byType(ConsolePage));
        expect(
          tester.element(find.byType(ConsolePage)).read<UsersBloc?>(),
          isNull,
        );
        expect(router.current.name, ConsoleRoute.name);

        await tester.runAsync(() async {
          if (switching) {
            await resources.addServer(aServer(uuid: 'other'));
            await pumpEventQueue();
            await hub.selectServer('other');
          } else {
            await resources.updateServerByUuid(
              aServer(
                hostingDetails: aServerHostingDetails(apiToken: 'replaced'),
              ),
            );
          }
          await pumpEventQueue();
        });
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.state(find.byType(ConsolePage)), same(console));
        await waitForContent(
          tester,
          () => firstUsers.isClosed,
          'The replaced server BLoC must close',
        );
        await waitForContent(
          tester,
          () => router.serverRouter?.current.name == UsersRoute.name,
          'The replacement must restore the users section',
        );
        expect(firstUsers.isClosed, isTrue);
        expect(original.isAttached, switching);
        expect(router.serverRouter!.stack.map((final entry) => entry.name), [
          UsersRoute.name,
        ]);

        await router.maybePopTop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(
          tester.element(find.byType(UsersPage)).read<UsersBloc>(),
          isNot(same(firstUsers)),
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        router.dispose();
      },
    );
  }

  testWidgets(
    'confirming user deletion closes the dialog and returns to users',
    (final tester) async {
      final router = RootRouter(getIt<NavigationService>().navigatorKey);
      await pumpApp(tester, router);
      await tester.runAsync(() async {
        await resources.addServer(aServer());
        await pumpEventQueue();
      });
      await waitForContent(
        tester,
        () =>
            find.byType(UsersPage).evaluate().isNotEmpty &&
            tester.element(find.byType(UsersPage)).read<UsersBloc?>() != null,
        'The server branch must be ready',
      );
      final user = aUserWithEmailPasswords().copyWith(login: 'alice');
      await tester.runAsync(() async {
        hub.active!.cache
          ..setVersion(Version(3, 6, 0))
          ..users.push([user]);
      });
      final jobs = tester.element(find.byType(UsersPage)).read<JobsCubit>();
      final serverRouter = router.serverRouter!;
      unawaited(serverRouter.push(UserDetailsRoute(login: user.login)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final deleteTile = find.text('users.delete_user'.tr());
      await tester.scrollUntilVisible(
        deleteTile,
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(deleteTile);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'basis.delete'.tr()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      expect(find.byType(AlertDialog), findsNothing);
      expect(serverRouter.current.name, UsersRoute.name);
      expect(jobs.state.draft, hasLength(1));
      expect((jobs.state.draft.single as DeleteUserJob).user.login, 'alice');
      await tester.pumpWidget(const SizedBox.shrink());
      router.dispose();
    },
  );

  testWidgets('reset removes server UI before persistence completes', (
    final tester,
  ) async {
    final router = RootRouter(getIt<NavigationService>().navigatorKey);
    await pumpApp(tester, router);
    await tester.runAsync(() async {
      await resources.addServer(aServer());
      await pumpEventQueue();
    });
    await waitForContent(
      tester,
      () =>
          find.byType(UsersPage).evaluate().isNotEmpty &&
          tester.element(find.byType(UsersPage)).read<UsersBloc?>() != null,
      'The server branch must be ready',
    );
    final pending = Completer<int>();
    final box = _Box();
    when(box.clear).thenAnswer((_) => pending.future);
    final repository = ServerInstallationRepository()..box = box;
    late Future<void> resetting;
    await tester.runAsync(() async {
      resetting = repository.clearAppConfig();
    });
    try {
      await tester.runAsync(pumpEventQueue);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final serverRouter = router.serverRouter!;
      for (final route in [
        const ServicesRoute(),
        const UsersRoute(),
        const MoreRoute(),
      ]) {
        await serverRouter.replaceAll([route]);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);
      }
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(resources.servers, isNotEmpty);
    } finally {
      pending.complete(0);
      await tester.runAsync(() => resetting);
      await tester.pumpWidget(const SizedBox.shrink());
      router.dispose();
    }
  });

  testWidgets('open application settings follow language changes', (
    final tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = RootRouter(getIt<NavigationService>().navigatorKey);
    try {
      await pumpApp(
        tester,
        router,
        supportedLocales: const [Locale('en'), Locale('ru')],
      );
      await tester.runAsync(() async {
        await resources.addServer(aServer());
        await pumpEventQueue();
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final serverRouter = router.serverRouter!;
      unawaited(serverRouter.push(const AppSettingsRoute()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final page = find.byType(AppSettingsPage);
      await waitForContent(
        tester,
        () => page.evaluate().isNotEmpty,
        'The application settings route must open',
      );
      final app = InheritedAppController.of(tester.element(page));
      const english = [
        'Application settings',
        'System default theme',
        'Dark theme',
        'Language',
        'Tap to choose a language',
        'Dangerous settings',
        'Clear saved app data',
      ];
      const russian = [
        'Настройки приложения',
        'Системная тема',
        'Тёмная тема',
        'Язык',
        'Нажмите, чтобы выбрать язык',
        'Опасные настройки',
        'Очистить сохранённые данные приложения',
      ];
      for (final (locale, currentLabels, previousLabels) in [
        (const Locale('ru'), russian, english),
        (const Locale('en'), english, russian),
      ]) {
        await tester.runAsync(() => app.setLocale(locale));
        await waitForContent(
          tester,
          () => Localizations.localeOf(tester.element(page)) == locale,
          'The settings page must receive the new locale',
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        for (final label in currentLabels) {
          expect(
            find.descendant(of: page, matching: find.text(label)),
            findsOneWidget,
          );
        }
        for (final label in previousLabels) {
          expect(
            find.descendant(of: page, matching: find.text(label)),
            findsNothing,
          );
        }
      }
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      router.dispose();
    }
  });

  testWidgets('all main sections work without server providers', (
    final tester,
  ) async {
    final router = RootRouter(getIt<NavigationService>().navigatorKey);
    await pumpApp(tester, router);
    final serverRouter = router.serverRouter!;
    for (final (route, page) in [
      (const ProvidersRoute(), ProvidersPage),
      (const ServicesRoute(), ServicesPage),
      (const UsersRoute(), UsersPage),
      (const MoreRoute(), MorePage),
    ]) {
      await serverRouter.replaceAll([route]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(page), findsOneWidget);
      expect(tester.element(find.byType(page)).read<UsersBloc?>(), isNull);
      expect(tester.takeException(), isNull);
    }
    unawaited(serverRouter.push(const AppSettingsRoute()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(router.topRoute.name, AppSettingsRoute.name);
    await tester.tap(find.text('Services').hitTestable());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(router.mainRouter!.current.name, RootRoute.name);
    expect(serverRouter.current.name, ServicesRoute.name);
    expect(find.byType(ServicesPage), findsOneWidget);
    expect(tester.takeException(), isNull);
    unawaited(router.mainRouter!.push(const AboutApplicationRoute()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    await router.maybePopTop();
    unawaited(router.mainRouter!.push(const DeveloperSettingsRoute()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    router.dispose();
  });

  testWidgets(
    'global server information follows replacement and migration opens locally',
    (final tester) async {
      final router = RootRouter(getIt<NavigationService>().navigatorKey);
      await pumpApp(tester, router);
      await tester.runAsync(() async {
        await resources.addServer(aServer());
        await pumpEventQueue();
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.runAsync(() async {
        hub.active!.cache.apiVersion.push(Version(3, 8, 3));
      });
      unawaited(router.mainRouter!.push(const AboutApplicationRoute()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final about = tester.element(find.byType(AboutApplicationPage));
      expect(find.text('3.8.3'), findsOneWidget);
      await tester.tap(find.byTooltip('operations.title'.tr()).hitTestable());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(JobsContent), findsOneWidget);
      Navigator.of(tester.element(find.byType(JobsContent))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.runAsync(() async {
        await resources.updateServerByUuid(
          aServer(
            hostingDetails: aServerHostingDetails(apiToken: 'replacement'),
          ),
        );
        await pumpEventQueue();
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.runAsync(() async {
        hub.active!.cache.apiVersion.push(Version(3, 9, 0));
      });
      await tester.pump();
      expect(find.text('3.8.3'), findsNothing);
      expect(find.text('3.9.0'), findsOneWidget);
      expect(tester.element(find.byType(AboutApplicationPage)), same(about));
      await waitForContent(
        tester,
        () => find
            .byTooltip('operations.title'.tr())
            .hitTestable()
            .evaluate()
            .isNotEmpty,
        'Jobs must remain accessible after replacing the server branch',
      );
      await tester.tap(find.byTooltip('operations.title'.tr()).hitTestable());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(JobsContent), findsOneWidget);
      Navigator.of(tester.element(find.byType(JobsContent))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await router.maybePopTop();
      unawaited(router.mainRouter!.push(const DeveloperSettingsRoute()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final migration = find.text('storage.start_migration_button'.tr());
      await tester.scrollUntilVisible(
        migration,
        200,
        scrollable: find.byType(Scrollable).hitTestable().last,
      );
      await tester.tap(migration);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(ServicesMigrationPage), findsOneWidget);
      expect(router.mainRouter!.current.name, RootRoute.name);
      expect(router.serverRouter!.current.name, ServicesMigrationRoute.name);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      router.dispose();
    },
  );

  testWidgets(
    'moving services opens progress once for the submitted selection',
    (final tester) async {
      final router = RootRouter(getIt<NavigationService>().navigatorKey);
      await pumpApp(tester, router);
      await tester.runAsync(() async {
        await resources.addServer(aServer());
        await pumpEventQueue();
      });
      await waitForContent(
        tester,
        () =>
            find.byType(UsersPage).evaluate().isNotEmpty &&
            tester.element(find.byType(UsersPage)).read<UsersBloc?>() != null,
        'The server branch must be ready',
      );
      final connection = hub.active!;
      final service = aService();
      final pending = Completer<ServerMutationResult<ServerJob>>();
      when(
        () => api.moveService(service.id, 'sdb'),
      ).thenAnswer((_) => pending.future);
      connection
        ..cache.setVersion(Version(3, 6, 0))
        ..services.store.push([service]);
      await tester.runAsync(pumpEventQueue);
      final services = tester
          .element(find.byType(UsersPage))
          .read<ServicesBloc>();
      when(() => api.moveService('nextcloud', 'sdb')).thenAnswer(
        (_) async => ServerMutationResult(
          outcome: ServerMutationOutcome.confirmed,
          payload: ServerMutationPayload.available(
            aServiceMoveJob(uid: 'move-nextcloud'),
          ),
        ),
      );
      services.add(ServicesMove({service.id: 'sdb', 'nextcloud': 'sdb'}));
      await tester.runAsync(pumpEventQueue);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(JobsContent), findsOneWidget);
      expect(connection.operations.history.single.jobIds, isEmpty);
      Navigator.of(tester.element(find.byType(JobsContent))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      unawaited(router.push(const ConsoleRoute()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.runAsync(() async {
        pending.complete(
          ServerMutationResult(
            outcome: ServerMutationOutcome.confirmed,
            payload: ServerMutationPayload.available(aServiceMoveJob()),
          ),
        );
        await pumpEventQueue();
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(connection.operations.history.single.jobIds, hasLength(2));
      expect(find.byType(JobsContent, skipOffstage: false), findsNothing);
      expect(router.current.name, ConsoleRoute.name);
      await tester.pumpWidget(const SizedBox.shrink());
      router.dispose();
      hub.dispose();
    },
  );

  testWidgets(
    'removing server closes its root jobs sheet, not a global route',
    (final tester) async {
      final router = RootRouter(getIt<NavigationService>().navigatorKey);
      await pumpApp(tester, router);
      await tester.runAsync(() async {
        await resources.addServer(aServer());
        await pumpEventQueue();
      });
      await waitForContent(
        tester,
        () =>
            find.byType(UsersPage).evaluate().isNotEmpty &&
            tester.element(find.byType(UsersPage)).read<UsersBloc?>() != null,
        'The server branch must be ready',
      );
      unawaited(
        showModalJobsSheet(context: tester.element(find.byType(UsersPage))),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(JobsContent), findsOneWidget);
      final reboot = find.text('jobs.reboot_server'.tr());
      await tester.scrollUntilVisible(
        reboot,
        100,
        scrollable: find
            .descendant(
              of: find.byType(JobsContent),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(reboot);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(AlertDialog), findsOneWidget);
      unawaited(router.push(const ConsoleRoute()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final console = tester.state(find.byType(ConsolePage));
      await tester.runAsync(() async {
        await resources.removeServer(resources.servers.single);
        await pumpEventQueue();
      });
      await tester.pump();
      await tester.runAsync(pumpEventQueue);
      await tester.pump();
      await waitForContent(
        tester,
        () =>
            find.byType(JobsContent, skipOffstage: false).evaluate().isEmpty &&
            find.byType(AlertDialog, skipOffstage: false).evaluate().isEmpty,
        'The old root sheet must be removed',
      );
      expect(tester.state(find.byType(ConsolePage)), same(console));
      expect(find.byType(AlertDialog, skipOffstage: false), findsNothing);
      await router.maybePopTop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      router.dispose();
    },
  );
  tearDown(() async {
    hub.dispose();
    await resources.dispose();
    await getIt.reset();
    await tearDownInMemoryHive();
  });

  testWidgets(
    'server replacement closes a device confirmation without revoking',
    (final tester) async {
      final router = RootRouter(getIt<NavigationService>().navigatorKey);
      await pumpApp(tester, router);
      await tester.runAsync(() async {
        await resources.addServer(aServer());
        await pumpEventQueue();
      });
      await waitForContent(
        tester,
        () =>
            find.byType(UsersPage).evaluate().isNotEmpty &&
            tester.element(find.byType(UsersPage)).read<UsersBloc?>() != null,
        'The server branch must be ready',
      );
      final tokens = Query$GetApiTokens.fromJson(
        loadJsonFixture('graphql/domain_reads.json')['GetApiTokens']
            as Map<String, dynamic>,
      ).api.devices.map(ApiToken.fromGraphQL).toList();
      hub.active!.cache
        ..setVersion(Version(3, 6, 0))
        ..devices.push(tokens);
      final serverRouter = router.serverRouter!;
      unawaited(serverRouter.push(const DevicesRoute()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final device = tokens.firstWhere((final token) => !token.isCaller);
      await tester.tap(find.text(device.name));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.runAsync(() async {
        await resources.updateServerByUuid(
          aServer(hostingDetails: aServerHostingDetails(apiToken: 'replaced')),
        );
        await pumpEventQueue();
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(AlertDialog, skipOffstage: false), findsNothing);
      verifyNever(() => api.deleteApiToken(any()));
      await tester.pumpWidget(const SizedBox.shrink());
      router.dispose();
    },
  );

  testWidgets('server BLoCs follow connection lifetime, not token rotation', (
    final tester,
  ) async {
    UsersBloc? users;
    ServerInstallationCubit? installation;
    await pumpForTest(
      tester,
      BlocAndProviderConfig(
        child: Builder(
          builder: (final context) {
            expect(context.read<UsersBloc?>(), isNull);
            installation = context.read<ServerInstallationCubit>();
            return StreamBuilder<void>(
              stream: hub.changes,
              builder: (final context, _) {
                final connection = hub.active;
                if (connection == null) {
                  users = null;
                  return const SizedBox.shrink();
                }
                return ServerBlocConfig(
                  key: ObjectKey(connection),
                  connection: connection,
                  child: Builder(
                    builder: (final context) {
                      users = context.read<UsersBloc>();
                      return const SizedBox.shrink();
                    },
                  ),
                );
              },
            );
          },
        ),
      ),
    );
    expect(users, isNull);
    final wizard = installation;
    await tester.runAsync(() async {
      await resources.addServer(aServer());
      await pumpEventQueue();
      await tester.pump();
      await pumpEventQueue();
      await tester.pump();
      final first = users!;
      expect(first.isClosed, isFalse);
      expect(installation, same(wizard));

      when(api.refreshDeviceApiToken).thenAnswer(
        (_) async => ServerMutationResult(
          outcome: ServerMutationOutcome.confirmed,
          payload: const ServerMutationPayload.available('replacement'),
        ),
      );
      expect(await hub.active!.rotateToken(), RotationOutcome.succeeded);
      await pumpEventQueue();
      await tester.pump();
      expect(users, same(first));
      expect(first.isClosed, isFalse);

      await resources.updateServerByUuid(
        aServer(hostingDetails: aServerHostingDetails(apiToken: 'recovered')),
      );
      await pumpEventQueue();
      await tester.pump();
      await pumpEventQueue();
      await tester.pump();
      expect(users, isNot(same(first)));
      expect(first.isClosed, isTrue);
      expect(installation, same(wizard));
      final replacement = users!;

      await resources.removeServer(resources.servers.single);
      await pumpEventQueue();
      await tester.pump();
      await pumpEventQueue();
      await tester.pump();
      expect(users, isNull);
      expect(replacement.isClosed, isTrue);
      expect(installation, same(wizard));
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpEventQueue();
      expect(tester.takeException(), isNull);
    });
  });
}
