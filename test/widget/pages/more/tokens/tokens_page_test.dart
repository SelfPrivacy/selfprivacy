import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/config/hive_config.dart';
import 'package:selfprivacy/logic/bloc/add_provider_token/add_provider_token_bloc.dart';
import 'package:selfprivacy/logic/bloc/add_provider_token/add_provider_token_event.dart';
import 'package:selfprivacy/logic/bloc/add_provider_token/add_provider_token_state.dart';
import 'package:selfprivacy/logic/bloc/token_details/token_details_bloc.dart';
import 'package:selfprivacy/logic/bloc/tokens/tokens_bloc.dart';
import 'package:selfprivacy/logic/cubit/support_system/support_system_cubit.dart';
import 'package:selfprivacy/logic/forms/checks/credential_validation_result.dart';
import 'package:selfprivacy/logic/get_it/resources_model.dart';
import 'package:selfprivacy/logic/models/hive/backups_credential.dart';
import 'package:selfprivacy/logic/models/hive/provider_credentials.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/hive/server_provider_credential.dart';
import 'package:selfprivacy/logic/models/provider_credential_details.dart';
import 'package:selfprivacy/logic/models/provider_credential_reference.dart';
import 'package:selfprivacy/logic/models/server_basic_info.dart';
import 'package:selfprivacy/logic/providers/server_providers/server_provider.dart';
import 'package:selfprivacy/ui/atoms/icons/provider_logo.dart';
import 'package:selfprivacy/ui/forms/backblaze_form_view.dart';
import 'package:selfprivacy/ui/forms/legacy_material.dart' as legacy;
import 'package:selfprivacy/ui/molecules/cards/provider_selection_card.dart';
import 'package:selfprivacy/ui/pages/more/tokens/add_provider_token.dart';
import 'package:selfprivacy/ui/pages/more/tokens/add_server_provider_token.dart';
import 'package:selfprivacy/ui/pages/more/tokens/provider_token_details.dart';
import 'package:selfprivacy/ui/pages/more/tokens/tokens_page.dart';
import 'package:selfprivacy/ui/router/router.dart';

import '../../../../fakes/hive/in_memory_hive.dart';
import '../../../../helpers/fixtures/credential_fixtures.dart';
import '../../../../helpers/fixtures/server_fixtures.dart';
import '../../../../helpers/preview_router.dart';
import '../../../../helpers/widget_harness.dart';

class _MockTokensBloc extends Mock implements TokensBloc {}

class _Box extends Mock implements Box {}

class _MockServerProvider extends Mock implements ServerProvider {}

void main() {
  setUpAll(() async {
    await setUpWidgetTestHarness();
    await setUpInMemoryHive();
    registerFallbackValue(const RevalidateTokens());
    registerFallbackValue(const PageRouteInfo('TestRoute'));
  });
  tearDownAll(tearDownInMemoryHive);

  late ResourcesModel resourcesModel;
  late _MockTokensBloc tokensBloc;

  setUp(() async {
    await Hive.openBox(BNames.resourcesBox);
    await Hive.openBox(BNames.wizardDataBox);
    resourcesModel = ResourcesModel(wizardData: WizardDataModel()..init())
      ..init();
    tokensBloc = _MockTokensBloc();
    when(
      () => tokensBloc.stream,
    ).thenAnswer((_) => const Stream<TokensState>.empty());
    when(() => tokensBloc.add(any())).thenReturn(null);
    getIt
      ..registerSingleton<ResourcesModel>(resourcesModel)
      ..registerSingleton<ConsoleModel>(ConsoleModel());
  });

  tearDown(() async {
    await resourcesModel.dispose();
    await getIt.reset();
    final box = Hive.box(BNames.resourcesBox);
    await box.clear();
    await box.close();
    await Hive.box(BNames.wizardDataBox).close();
  });

  Future<void> pumpPage(final WidgetTester tester, final Widget child) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        wrapForTest(
          child: MultiBlocProvider(
            providers: [
              BlocProvider<TokensBloc>.value(value: tokensBloc),
              BlocProvider<SupportSystemCubit>(
                create: (final _) => SupportSystemCubit(),
              ),
            ],
            child: PreviewRouter().wrap(child),
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<Widget> tokenDetailsPage(
    final WidgetTester tester, {
    required final ProviderCredentialRef reference,
    required final ProviderCredentialDetails Function(ProviderCredentialRef)
    loadDetails,
  }) async {
    final bloc = await tester.runAsync(
      () async => TokenDetailsBloc(
        reference: reference,
        resources: resourcesModel,
        tokens: tokensBloc,
        loadDetails: loadDetails,
      ),
    );
    addTearDown(bloc!.close);
    return BlocProvider.value(
      value: bloc,
      child: ProviderTokenDetailsPage(reference: reference),
    );
  }

  testWidgets('shows token identifiers, masked tokens, and server usage', (
    final tester,
  ) async {
    final server = aServer(uuid: 'server-a');
    await tester.runAsync(() => resourcesModel.addServer(server));
    final credentials = [
      aServerProviderCredential(
        uuid: 'token-id-credential',
        token: 'unused-provider-token',
        tokenId: 'visible-id',
      ),
      aServerProviderCredential(
        uuid: 'long-token-credential',
        token: '123456789abcdef',
        associatedServerUuids: ['server-a'],
      ),
      aServerProviderCredential(uuid: 'short-token-credential', token: 'short'),
      ServerProviderCredential(
        uuid: 'legacy-token-credential',
        tokenId: null,
        credentials: null,
        legacyToken: 'legacy-token-value',
        provider: ServerProviderType.hetzner,
        associatedServerUuids: const [],
      ),
    ];
    final state = TokensChecked(
      serverProviderCredentials: credentials
          .map(
            (final credential) =>
                TokenStatusWrapper(data: credential, status: TokenStatus.valid),
          )
          .toList(),
      dnsProviderCredentials: const [],
      backupsCredentials: const [],
      servers: [server],
    );
    when(() => tokensBloc.state).thenReturn(state);

    await pumpPage(tester, const TokensPage());

    expect(find.textContaining('visible-id...'), findsOneWidget);
    expect(find.textContaining('12345678...'), findsOneWidget);
    expect(find.textContaining('********...'), findsOneWidget);
    expect(find.textContaining('legacy-t...'), findsOneWidget);
    expect(find.textContaining(server.domain.domainName), findsOneWidget);
  });

  testWidgets(
    'does not offer to attach a third key to a server with conflicting links',
    (final tester) async {
      final server = aServer();
      when(() => tokensBloc.state).thenReturn(
        TokensChecked(
          servers: [server],
          serverProviderCredentials: [
            for (final id in ['first', 'second'])
              TokenStatusWrapper(
                data: aServerProviderCredential(
                  uuid: id,
                  token: id,
                  associatedServerUuids: [server.uuid],
                ),
                status: TokenStatus.valid,
              ),
          ],
          dnsProviderCredentials: const [],
          backupsCredentials: const [],
        ),
      );
      await pumpPage(tester, const TokensPage());
      expect(find.text('Tap here to add a token'), findsNothing);
      expect(find.textContaining('Hetzner Cloud ('), findsNWidgets(2));
    },
  );

  testWidgets('waits for the saved key and then for the saved server link', (
    final tester,
  ) async {
    final server = aServer();
    final created = DateTime.utc(2025);
    final listedServer = ServerBasicInfo(
      providerId: server.hostingDetails.providerId!,
      name: 'Server on selected account',
      reverseDns: server.domain.domainName,
      ip: server.hostingDetails.ip4,
      created: created,
      location: 'test',
    );
    final provider = _MockServerProvider();
    when(
      () => provider.tryInitApiByToken('entered-key'),
    ).thenAnswer((final _) async => GenericResult(success: true, data: true));
    when(provider.getServers).thenAnswer(
      (final _) async => GenericResult(success: true, data: [listedServer]),
    );
    final box = _Box();
    when(
      () => box.get(any(), defaultValue: any(named: 'defaultValue')),
    ).thenAnswer((final call) => call.namedArguments[#defaultValue]);
    when(() => box.put(any(), any())).thenAnswer((final _) => Future.value());
    when(() => box.putAll(any())).thenAnswer((final _) => Future.value());
    when(box.flush).thenAnswer((final _) => Future.value());
    final resources = (await tester.runAsync(() async {
      final model = ResourcesModel(box: box)..init();
      await model.addServer(server);
      return model;
    }))!;
    addTearDown(resources.dispose);
    final (save, saving, link, linking) = (await tester.runAsync(
      () async => (
        Completer<void>(),
        Completer<void>(),
        Completer<void>(),
        Completer<void>(),
      ),
    ))!;
    when(box.flush).thenAnswer((final _) {
      saving.complete();
      return save.future;
    });
    String? requestedToken;
    ServerProviderType? requestedProvider;
    final bloc = (await tester.runAsync(
      () async => AddProviderTokenBloc.forServer(
        resources,
        server: server,
        createProvider: (final settings) {
          requestedProvider = settings.provider;
          requestedToken =
              (settings.credentials as BearerTokenCredential?)?.token;
          return provider;
        },
      ),
    ))!;
    final submissions = bloc.stream.map(
      (final state) => (state as HostingTokenFormState).submission,
    );
    addTearDown(() async {
      if (!save.isCompleted) {
        save.complete();
      }
      if (!link.isCompleted) {
        link.complete();
      }
      await bloc.close();
    });
    await pumpPage(
      tester,
      BlocProvider.value(
        value: bloc,
        child: AddServerProviderTokenPage(server: server),
      ),
    );

    await tester.enterText(find.byType(legacy.TextField), 'entered-key');
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final button = find.widgetWithText(FilledButton, 'Continue');
      expect(tester.widget<FilledButton>(button).enabled, isTrue);
      await tester.tap(button);
      await Future<void>.delayed(Duration.zero);
      expect(requestedProvider, ServerProviderType.hetzner);
      expect(requestedToken, 'entered-key');
      verify(() => provider.tryInitApiByToken('entered-key')).called(1);
      verify(provider.getServers).called(1);
      await saving.future.timeout(const Duration(seconds: 5));
    });
    await tester.pump();
    expect(
      (bloc.state as HostingTokenFormState).submission,
      isA<AddProviderTokenSaving>(),
    );
    expect(find.text(listedServer.name), findsNothing);
    expect(resources.serverProviderCredentials, isEmpty);
    await tester.runAsync(() async {
      final chosen = submissions.firstWhere(
        (final submission) => submission is HostingServerChoosing,
      );
      save.complete();
      await chosen.timeout(const Duration(seconds: 5));
    });
    await tester.pumpAndSettle();

    expect(
      (bloc.state as HostingTokenFormState).submission,
      isA<HostingServerChoosing>(),
    );
    expect(find.text(listedServer.name), findsOneWidget);
    final saved = resources.serverProviderCredentials.single;
    expect(saved.bearerToken, 'entered-key');
    expect(saved.associatedServerUuids, isEmpty);
    final reference = (kind: ProviderCredentialKind.hosting, uuid: saved.uuid);
    expect(resources.providerCredentialUsage(reference).canRemove, isFalse);
    when(box.flush).thenAnswer((final _) {
      linking.complete();
      return link.future;
    });
    await tester.tap(find.widgetWithText(FilledButton, "Yes! That's it"));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Yes'));
      await linking.future.timeout(const Duration(seconds: 5));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(listedServer.name), findsOneWidget);
    expect(
      resources.serverProviderCredentials.single.associatedServerUuids,
      isEmpty,
    );
    expect(resources.providerCredentialUsage(reference).canRemove, isFalse);
    await tester.runAsync(() async {
      final linked = submissions.firstWhere(
        (final submission) => submission is AddProviderTokenSaved,
      );
      link.complete();
      await linked.timeout(const Duration(seconds: 5));
    });
    await tester.pumpAndSettle();

    expect(resources.serverProviderCredentials.single.associatedServerUuids, [
      server.uuid,
    ]);
    expect(
      resources.servers.single.hostingDetails.providerId,
      listedServer.providerId,
    );
    verifyNever(() => tokensBloc.add(any()));
  });

  test(
    'reports insufficient permissions when listing servers is denied',
    () async {
      final provider = _MockServerProvider();
      when(
        () => provider.tryInitApiByToken('synthetic-key'),
      ).thenAnswer((final _) async => GenericResult(success: true, data: true));
      when(provider.getServers).thenAnswer(
        (final _) async => GenericResult(
          success: false,
          code: 403,
          data: [],
          message: 'Missing server read permission',
        ),
      );
      final bloc = AddProviderTokenBloc.forServer(
        resourcesModel,
        server: aServer(),
        createProvider: (final _) => provider,
      );
      addTearDown(bloc.close);
      final outcome = bloc.stream
          .map((final state) => (state as HostingTokenFormState).submission)
          .firstWhere(
            (final submission) => submission is! AddProviderTokenSaving,
          );
      bloc.add(const HostingTokenSubmitted('synthetic-key'));
      expect(
        (await outcome as AddProviderTokenRejected).failure,
        isA<CredentialValidationNoAccess>().having(
          (final error) => error.providerMessage,
          'providerMessage',
          'Missing server read permission',
        ),
      );
      expect(resourcesModel.serverProviderCredentials, isEmpty);
    },
  );

  test('links an existing copy when an older app saved a key twice', () async {
    final server = aServer();
    final initial = aServerProviderCredential(uuid: 'initial');
    final duplicate = aServerProviderCredential(uuid: 'duplicate');
    final provider = _MockServerProvider();
    when(
      () => provider.tryInitApiByToken(initial.bearerToken!),
    ).thenAnswer((final _) async => GenericResult(success: true, data: true));
    final selected = ServerBasicInfo(
      providerId: server.hostingDetails.providerId!,
      name: 'Existing server',
      reverseDns: server.domain.domainName,
      ip: server.hostingDetails.ip4,
      created: DateTime.utc(2025),
      location: 'test',
    );
    when(provider.getServers).thenAnswer(
      (final _) async => GenericResult(success: true, data: [selected]),
    );
    await resourcesModel.addServer(server);
    await resourcesModel.addServerProviderToken(initial);
    await resourcesModel.addServerProviderToken(duplicate);
    final bloc = AddProviderTokenBloc.forServer(
      resourcesModel,
      server: server,
      createProvider: (final _) => provider,
    );
    addTearDown(bloc.close);

    final submissions = bloc.stream.map(
      (final state) => (state as HostingTokenFormState).submission,
    );
    final choice = submissions.firstWhere(
      (final submission) => submission is! AddProviderTokenSaving,
    );
    bloc.add(HostingTokenSubmitted(initial.bearerToken!));
    expect(await choice, isA<HostingServerChoosing>());
    final outcome = submissions.firstWhere(
      (final submission) => submission is! HostingServerLinking,
    );
    bloc.add(HostingServerConfirmed(selected.providerId));
    expect(await outcome, isA<AddProviderTokenSaved>());
    expect(
      resourcesModel.serverProviderCredentials.map(
        (final credential) => credential.associatedServerUuids,
      ),
      [
        [server.uuid],
        <String>[],
      ],
    );
  });

  testWidgets('each token row opens details using its type and UUID', (
    final tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final hosting = aServerProviderCredential();
    final dns = aDnsProviderCredential();
    final backups = aBackupsCredential();
    when(() => tokensBloc.state).thenReturn(
      TokensChecked(
        serverProviderCredentials: [
          TokenStatusWrapper(data: hosting, status: TokenStatus.valid),
        ],
        dnsProviderCredentials: [
          TokenStatusWrapper(data: dns, status: TokenStatus.valid),
        ],
        backupsCredentials: [
          TokenStatusWrapper(data: backups, status: TokenStatus.valid),
        ],
      ),
    );
    final router = PreviewRouter();
    when(() => router.push<void>(any())).thenAnswer((_) async {});
    await pumpPage(tester, router.wrap(const TokensPage()));

    await tester.tap(find.textContaining('Hetzner Cloud ('));
    await tester.tap(find.textContaining('Cloudflare ('));
    await tester.tap(find.textContaining('backblaze ('));

    final routes = verify(() => router.push<void>(captureAny())).captured;
    expect(
      routes.map(
        (final route) => (route as ProviderTokenDetailsRoute).args!.reference,
      ),
      [
        (kind: ProviderCredentialKind.hosting, uuid: hosting.uuid),
        (kind: ProviderCredentialKind.dns, uuid: dns.uuid),
        (kind: ProviderCredentialKind.backups, uuid: backups.uuid),
      ],
    );
  });

  testWidgets('only removes the selected backup credential on confirmation', (
    final tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final credential = aBackupsCredential(keyId: '01234-synthetic-12abcdef');
    final other = aBackupsCredential(uuid: 'other', keyId: 'other-id');
    await tester.runAsync(() async {
      await resourcesModel.saveProviderCredential(credential);
      await resourcesModel.saveProviderCredential(other);
    });
    when(() => tokensBloc.state).thenReturn(const TokensInitial());
    await pumpPage(
      tester,
      await tokenDetailsPage(
        tester,
        reference: (
          kind: ProviderCredentialKind.backups,
          uuid: credential.uuid,
        ),
        loadDetails: (final _) => ProviderCredentialDetails(
          resources: Future.value(
            GenericResult(success: true, data: ['my-backup-bucket']),
          ),
        ),
      ),
    );

    final logo = tester.widget<ProviderLogo>(find.byType(ProviderLogo));
    expect(logo.provider, BackupsProviderType.backblaze);
    final logoBottom = tester.getRect(find.byType(ProviderLogo)).bottom;
    final titleTop = tester.getRect(find.text('Provider token details')).top;
    expect(titleTop - logoBottom, greaterThanOrEqualTo(8));
    expect(find.text('backblaze (0123…cdef)'), findsOneWidget);
    expect(find.text(credential.keyId), findsNothing);
    expect(find.text(credential.applicationKey), findsNothing);
    final remove = find.widgetWithText(ListTile, 'Remove token');
    await tester.tap(remove);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    expect(resourcesModel.backupsCredentials, [credential, other]);
    await tester.runAsync(() => tester.tap(remove));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Remove'));
    await waitForContent(
      tester,
      () => resourcesModel.backupsCredentials.length == 1,
      'Removal must persist before returning to the token list',
    );
    expect(resourcesModel.backupsCredentials, [other]);
  });

  testWidgets('confirming deletion rechecks a newly added server link', (
    final tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final server = aServer();
    final credential = aServerProviderCredential();
    await tester.runAsync(() async {
      await resourcesModel.addServer(server);
      await resourcesModel.addServerProviderToken(credential);
    });
    when(() => tokensBloc.state).thenReturn(const TokensInitial());
    await pumpPage(
      tester,
      await tokenDetailsPage(
        tester,
        reference: (
          kind: ProviderCredentialKind.hosting,
          uuid: credential.uuid,
        ),
        loadDetails: (final _) => ProviderCredentialDetails(
          resources: Future.value(GenericResult(success: true, data: [])),
        ),
      ),
    );

    final removeTile = find.widgetWithText(ListTile, 'Remove token');
    await tester.runAsync(() => tester.tap(removeTile));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.runAsync(
      () => resourcesModel.associateServerWithCredential(
        server.uuid,
        credential.uuid,
      ),
    );
    await tester.tap(find.widgetWithText(TextButton, 'Remove'));
    final blocked = find.widgetWithText(
      SnackBar,
      'Used for ${server.domain.domainName}.',
    );
    await waitForContent(
      tester,
      () => blocked.evaluate().isNotEmpty,
      'Confirmation must show the newly added link',
    );

    expect(
      resourcesModel.serverProviderCredentials.single.uuid,
      credential.uuid,
    );
    await tester.pumpAndSettle();
    expect(tester.widget<ListTile>(removeTile).enabled, isFalse);
  });

  testWidgets('linked servers remain visible when provider data fails', (
    final tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 420));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final server = aServer(uuid: 'another-server');
    final credential = aServerProviderCredential(
      associatedServerUuids: [server.uuid],
    );
    await tester.runAsync(() async {
      await resourcesModel.addServer(server);
      await resourcesModel.addServerProviderToken(credential);
    });
    when(() => tokensBloc.state).thenReturn(const TokensInitial());
    await pumpPage(
      tester,
      await tokenDetailsPage(
        tester,
        reference: (
          kind: ProviderCredentialKind.hosting,
          uuid: credential.uuid,
        ),
        loadDetails: (final _) => ProviderCredentialDetails(
          accounts: Future.value(
            GenericResult(success: false, code: 403, data: []),
          ),
          resources: Future.value(
            GenericResult(success: true, data: ['remote-server']),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    final removeTile = find.widgetWithText(ListTile, 'Remove token');
    await tester.scrollUntilVisible(removeTile, 100);
    final remove = tester.widget<ListTile>(removeTile);
    expect(remove.enabled, isFalse);
    expect(remove.onTap, isNull);
    expect(find.text(server.domain.domainName), findsOneWidget);
    final accountDenied = find.text('This token does not have access.');
    await tester.scrollUntilVisible(accountDenied, 100);
    expect(accountDenied, findsOneWidget);
    final remoteServer = find.text('remote-server');
    await tester.scrollUntilVisible(remoteServer, 100);
    expect(remoteServer, findsOneWidget);
  });

  testWidgets('retry keeps the successful provider section visible', (
    final tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final credential = aServerProviderCredential();
    await tester.runAsync(
      () => resourcesModel.addServerProviderToken(credential),
    );
    when(() => tokensBloc.state).thenReturn(const TokensInitial());

    var requests = 0;
    final accounts = Completer<GenericResult<List<String>>>();
    final resources = Completer<GenericResult<List<String>>>();
    await pumpPage(
      tester,
      await tokenDetailsPage(
        tester,
        reference: (
          kind: ProviderCredentialKind.hosting,
          uuid: credential.uuid,
        ),
        loadDetails: (final _) => ++requests == 1
            ? ProviderCredentialDetails(
                accounts: Future.value(
                  GenericResult(success: false, code: 403, data: []),
                ),
                resources: Future.value(
                  GenericResult(success: true, data: ['remote-server']),
                ),
              )
            : ProviderCredentialDetails(
                accounts: accounts.future,
                resources: resources.future,
              ),
      ),
    );

    final server = find.text('remote-server');
    final denied = find.text('This token does not have access.');
    expect(server, findsOneWidget);
    await tester.tap(denied);
    await waitForContent(
      tester,
      () => denied.evaluate().isEmpty,
      'Retry must replace the error with a loading state',
    );
    expect(requests, 2);
    expect(server, findsOneWidget);

    accounts.complete(GenericResult(success: true, data: ['Example account']));
    resources.complete(GenericResult(success: false, code: 503, data: []));
    final account = find.text('Example account');
    await waitForContent(
      tester,
      () => account.evaluate().isNotEmpty,
      'Retry must publish the loaded account',
    );
    expect(server, findsOneWidget);
  });

  test('a stalled provider section becomes retryable', () async {
    final credential = aServerProviderCredential();
    await resourcesModel.addServerProviderToken(credential);
    when(() => tokensBloc.state).thenReturn(const TokensInitial());
    final pending = Completer<GenericResult<List<String>>>();
    var requests = 0;

    await runZoned(
      () async {
        final bloc = TokenDetailsBloc(
          resources: resourcesModel,
          tokens: tokensBloc,
          reference: (
            kind: ProviderCredentialKind.hosting,
            uuid: credential.uuid,
          ),
          loadDetails: (final _) => ProviderCredentialDetails(
            accounts: Future.value(
              GenericResult(success: true, data: ['Example account']),
            ),
            resources: ++requests == 1
                ? pending.future
                : Future.value(GenericResult(success: true, data: ['server'])),
          ),
        );
        addTearDown(bloc.close);
        final failed =
            await bloc.stream
                    .firstWhere(
                      (final state) =>
                          state is TokenDetailsAvailable &&
                          state.resources is TokenSectionFailed,
                    )
                    .timeout(const Duration(seconds: 1))
                as TokenDetailsAvailable;
        expect(failed.accounts, isA<TokenSectionLoaded>());
        expect(
          failed.resources,
          isA<TokenSectionFailed>().having(
            (final failure) => failure.failure,
            'failure',
            TokenReadFailure.unavailable,
          ),
        );

        final retry = bloc.stream
            .firstWhere(
              (final state) =>
                  state is TokenDetailsAvailable &&
                  state.resources is TokenSectionLoaded,
            )
            .timeout(const Duration(seconds: 1));
        bloc.add(const TokenDetailsRequested());
        expect(
          (await retry as TokenDetailsAvailable).accounts,
          isA<TokenSectionLoaded>(),
        );
      },
      zoneSpecification: ZoneSpecification(
        createTimer:
            (
              final self,
              final parent,
              final zone,
              final duration,
              final callback,
            ) => parent.createTimer(
              zone,
              duration == const Duration(seconds: 30)
                  ? Duration.zero
                  : duration,
              callback,
            ),
      ),
    );
  });

  testWidgets('each section can add a token from an empty list', (
    final tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    when(() => tokensBloc.state).thenReturn(const TokensInitial());
    await pumpPage(tester, const TokensPage());

    expect(find.widgetWithText(ListTile, 'Add token'), findsNWidgets(3));
  });

  testWidgets(
    'editing a rejected backup key clears the error without a request',
    (final tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var requests = 0;
      final bloc = AddProviderTokenBloc(
        resourcesModel,
        clientFactory: (final options) => Dio(options)
          ..interceptors.add(
            InterceptorsWrapper(
              onRequest: (final request, final handler) {
                requests++;
                handler.resolve(
                  Response<void>(requestOptions: request, statusCode: 401),
                );
              },
            ),
          ),
      );
      await pumpPage(
        tester,
        BlocProvider(
          create: (final _) => bloc,
          child: const AddProviderTokenPage(
            kind: ProviderCredentialKind.backups,
          ),
        ),
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Select'));
      await tester.pumpAndSettle();
      final fields = find.byType(legacy.TextField);
      await tester.enterText(fields.first, 'synthetic-key-id');
      await tester.enterText(fields.last, 'synthetic-key-a');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save token'));
      await tester.pumpAndSettle();
      final message = find.text('Backblaze storage information is invalid');
      expect(message, findsOneWidget);
      await tester.enterText(fields.last, 'synthetic-key-b');
      await tester.pumpAndSettle();
      expect(message, findsNothing);
      expect(
        (bloc.state as BackupsTokenFormState).submission,
        isA<AddProviderTokenEditing>(),
      );
      expect(requests, 1);
      expect(resourcesModel.backupsCredentials, isEmpty);
    },
  );

  testWidgets('shows provider details when adding a backup token', (
    final tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpPage(
      tester,
      BlocProvider(
        create: (final _) => AddProviderTokenBloc(
          resourcesModel,
          clientFactory: (final options) => Dio(options)
            ..interceptors.add(
              InterceptorsWrapper(
                onRequest: (final request, final handler) {
                  handler.reject(
                    DioException(
                      requestOptions: request,
                      response: Response<void>(
                        requestOptions: request,
                        statusCode: 403,
                      ),
                      message: 'Account access suspended',
                    ),
                  );
                },
              ),
            ),
        ),
        child: const AddProviderTokenPage(kind: ProviderCredentialKind.backups),
      ),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Select'));
    await tester.pumpAndSettle();
    final fields = find.byType(legacy.TextField);
    await tester.enterText(fields.first, 'synthetic-key-id');
    await tester.enterText(fields.last, 'synthetic-key');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save token'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Account access suspended'), findsOneWidget);
    expect(resourcesModel.backupsCredentials, isEmpty);
  });

  testWidgets('offer to open an already saved backup token', (
    final tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final credential = aBackupsCredential();
    await tester.runAsync(
      () => resourcesModel.saveProviderCredential(credential),
    );
    await pumpPage(
      tester,
      Builder(
        builder: (final context) => const AddProviderTokenPage(
          kind: ProviderCredentialKind.backups,
        ).wrappedRoute(context),
      ),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Select'));
    await tester.pumpAndSettle();
    final inputs = find.byType(legacy.TextField);
    await tester.enterText(inputs.first, credential.keyId);
    await tester.enterText(inputs.last, credential.applicationKey);
    await tester.pumpAndSettle();
    final submit = find.widgetWithText(FilledButton, 'Save token');
    expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(find.text('This token is already saved.'), findsOneWidget);
    expect(find.text('Open saved token'), findsOneWidget);
    expect(resourcesModel.backupsCredentials, [credential]);
  });

  for (final kind in ProviderCredentialKind.values) {
    testWidgets('save a submitted ${kind.name} token without linking it', (
      final tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      when(() => tokensBloc.state).thenReturn(const TokensInitial());
      final paths = <String>[];
      final bloc = (await tester.runAsync(
        () async => AddProviderTokenBloc(
          resourcesModel,
          clientFactory: (final options) => Dio(options)
            ..interceptors.add(
              InterceptorsWrapper(
                onRequest: (final request, final handler) {
                  paths.add(request.uri.path);
                  final response = Response<Map<String, dynamic>>(
                    requestOptions: request,
                    statusCode: 200,
                    data: {
                      'droplets': [],
                      'domains': [],
                      'allowed': {
                        'capabilities': [
                          'listBuckets',
                          'writeBuckets',
                          'writeKeys',
                        ],
                      },
                    },
                  );
                  handler.resolve(response);
                },
              ),
            ),
        ),
      ))!;
      addTearDown(bloc.close);
      await pumpPage(
        tester,
        BlocProvider.value(
          value: bloc,
          child: AddProviderTokenPage(kind: kind),
        ),
      );

      Finder selectProvider(final String name) {
        final card = find.ancestor(
          of: find.text(name),
          matching: find.byType(ProviderSelectionCard),
        );
        expect(
          find.descendant(of: card, matching: find.text('Visit site')),
          findsOneWidget,
        );
        return find.descendant(
          of: card,
          matching: find.widgetWithText(FilledButton, 'Select'),
        );
      }

      Future<void> select(final String name) async {
        await tester.runAsync(() async {
          final edited = bloc.stream.firstWhere(
            (final state) =>
                state is AddProviderTokenFormState &&
                state.submission is AddProviderTokenEditing,
          );
          await tester.tap(selectProvider(name));
          await edited.timeout(const Duration(seconds: 5));
        });
        await tester.pumpAndSettle();
      }

      switch (kind) {
        case ProviderCredentialKind.hosting:
          await select('Digital Ocean');
          await tester.enterText(
            find.byType(legacy.TextField),
            'synthetic-hosting-token',
          );
        case ProviderCredentialKind.dns:
          await select('Digital Ocean');
          await tester.enterText(
            find.byType(legacy.TextField),
            'synthetic-dns-token',
          );
        case ProviderCredentialKind.backups:
          expect(find.byType(ProviderSelectionCard), findsOneWidget);
          expect(find.byType(BackblazeFormView), findsNothing);
          await select('Backblaze');
          final inputs = find.byType(legacy.TextField);
          await tester.enterText(inputs.first, 'synthetic-key-id');
          await tester.enterText(inputs.last, 'synthetic-backup-token');
      }
      await tester.pumpAndSettle();
      final submit = find.widgetWithText(FilledButton, 'Save token');
      await tester.ensureVisible(submit);
      await tester.runAsync(() async {
        final outcome = bloc.stream.firstWhere(
          (final state) =>
              state is! AddProviderTokenFormState ||
              state.submission is! AddProviderTokenSaving,
        );
        await tester.tap(submit);
        expect(
          await outcome.timeout(const Duration(seconds: 5)),
          isA<AddProviderTokenFormState>().having(
            (final state) => state.submission,
            'submission',
            isA<AddProviderTokenSaved>(),
          ),
        );
      });
      switch (kind) {
        case ProviderCredentialKind.hosting:
          expect(paths, ['/v2/droplets']);
          expect(
            resourcesModel
                .serverProviderCredentials
                .single
                .associatedServerUuids,
            isEmpty,
          );
        case ProviderCredentialKind.dns:
          expect(paths, ['/v2/domains']);
          expect(
            resourcesModel.dnsProviderCredentials.single.associatedDomainNames,
            isEmpty,
          );
        case ProviderCredentialKind.backups:
          expect(
            resourcesModel.backupsCredentials.single.provider,
            BackupsProviderType.backblaze,
          );
      }
      verifyNever(() => tokensBloc.add(any()));
    });
  }

  testWidgets(
    'shortens a long Porkbun public ID and leaves a short ID intact',
    (final tester) async {
      const longId = 'pk1_demo-public-identifier-00000000-wxyz';
      const shortId = 'demo-id';
      when(() => tokensBloc.state).thenReturn(
        TokensChecked(
          serverProviderCredentials: const [],
          dnsProviderCredentials: [
            for (final id in [longId, shortId])
              TokenStatusWrapper(
                data: aDnsProviderCredential(
                  uuid: id,
                  tokenId: id,
                  provider: DnsProviderType.porkbun,
                ),
                status: TokenStatus.valid,
              ),
          ],
          backupsCredentials: const [],
        ),
      );

      await pumpPage(tester, const TokensPage());

      expect(find.text('Porkbun (pk1_…wxyz)'), findsOneWidget);
      expect(find.text('Porkbun (demo-id)'), findsOneWidget);
      expect(find.textContaining(longId), findsNothing);
    },
  );

  for (final scenario in const [
    (name: 'empty token', token: '', tokenId: null, prefix: '********'),
    (name: 'short token', token: '1234567', tokenId: null, prefix: '********'),
    (
      name: 'eight-character token',
      token: '12345678',
      tokenId: null,
      prefix: '********',
    ),
    (name: 'long token', token: '123456789', tokenId: null, prefix: '12345678'),
    (name: 'token identifier', token: 'secret', tokenId: 'id', prefix: 'id'),
  ]) {
    testWidgets('shows a safe DNS credential prefix for ${scenario.name}', (
      final tester,
    ) async {
      when(() => tokensBloc.state).thenReturn(
        TokensChecked(
          serverProviderCredentials: const [],
          dnsProviderCredentials: [
            TokenStatusWrapper(
              data: aDnsProviderCredential(
                token: scenario.token,
                tokenId: scenario.tokenId,
              ),
              status: TokenStatus.valid,
            ),
          ],
          backupsCredentials: const [],
        ),
      );

      await pumpPage(tester, const TokensPage());

      expect(tester.takeException(), isNull);
      expect(find.textContaining('(${scenario.prefix}...)'), findsOneWidget);
    });
  }
}
