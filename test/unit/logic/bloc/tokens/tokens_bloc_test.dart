import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:mocktail/mocktail.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/config/hive_config.dart';
import 'package:selfprivacy/logic/bloc/tokens/tokens_bloc.dart';
import 'package:selfprivacy/logic/get_it/resources_model.dart';
import 'package:selfprivacy/logic/models/hive/provider_credentials.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/hive/server_provider_credential.dart';
import 'package:selfprivacy/logic/models/server_basic_info.dart';
import 'package:selfprivacy/logic/providers/dns_providers/dns_provider_factory.dart';
import 'package:selfprivacy/logic/providers/provider_settings.dart';
import 'package:selfprivacy/logic/providers/server_providers/server_provider.dart';

import '../../../../fakes/hive/in_memory_hive.dart';
import '../../../../helpers/fixtures/credential_fixtures.dart';
import '../../../../helpers/fixtures/server_fixtures.dart';

class _MockServerProvider extends Mock implements ServerProvider {}

ServerBasicInfo _providerServer(final String providerId) => ServerBasicInfo(
  providerId: providerId,
  name: 'server',
  reverseDns: 'server.example.org',
  ip: '135.181.45.111',
  created: DateTime.utc(2026, 1, 1),
  location: 'fsn1',
);

void main() {
  setUpAll(setUpInMemoryHive);
  tearDownAll(tearDownInMemoryHive);

  late ResourcesModel resourcesModel;
  late _MockServerProvider provider;
  TokensBloc? bloc;

  setUp(() async {
    await Hive.openBox(BNames.resourcesBox);
    resourcesModel = ResourcesModel()..init();
    provider = _MockServerProvider();
    when(
      () => provider.tryInitApiByToken(any()),
    ).thenAnswer((_) async => GenericResult(success: true, data: true));
    when(() => provider.getServers()).thenAnswer(
      (_) async => GenericResult(
        success: true,
        data: [_providerServer('provider-7'), _providerServer('provider-99')],
      ),
    );
    getIt
      ..registerSingleton<ResourcesModel>(resourcesModel)
      ..registerSingleton<ConsoleModel>(ConsoleModel());
  });

  tearDown(() async {
    await bloc?.close();
    await resourcesModel.dispose();
    await getIt.reset();
    final box = Hive.box(BNames.resourcesBox);
    await box.clear();
    await box.close();
  });

  TokensBloc createBloc() => bloc = TokensBloc(
    createServerProvider: (final ServerProviderSettings settings) {
      expect(
        settings.credentials,
        isA<BearerTokenCredential>().having(
          (final credentials) => credentials.token,
          'token',
          'provider-token',
        ),
      );
      return provider;
    },
  );

  Future<TokensChecked> waitForChecked(final TokensBloc tokensBloc) =>
      tokensBloc.stream
          .where((final state) => state is TokensChecked)
          .cast<TokensChecked>()
          .first;

  test(
    'publishes the new key while an earlier provider check is pending',
    () async {
      final providerResponse = Completer<GenericResult<bool>>();
      when(
        () => provider.tryInitApiByToken(any()),
      ).thenAnswer((_) => providerResponse.future);
      await resourcesModel.addServerProviderToken(
        aServerProviderCredential(uuid: 'first', token: 'first-fixture'),
      );
      final tokensBloc = bloc = TokensBloc(
        createServerProvider: (_) => provider,
      );
      await tokensBloc.stream.firstWhere(
        (final state) => state is TokensInitial,
      );
      final refreshed = tokensBloc.stream.firstWhere(
        (final state) => state is TokensInitial,
      );
      try {
        await resourcesModel.saveProviderCredential(
          aServerProviderCredential(uuid: 'second', token: 'second-fixture'),
        );
        final state = await refreshed.timeout(const Duration(seconds: 2));
        expect(
          state.serverProviderCredentials.map((final key) => key.data.uuid),
          ['first', 'second'],
        );
      } finally {
        providerResponse.complete(GenericResult(success: true, data: true));
      }
    },
  );

  test('checks access to the server identified by a legacy binding', () async {
    await resourcesModel.addServer(aServer());
    await resourcesModel.addServerProviderToken(
      aServerProviderCredential(
        token: 'provider-token',
        legacyAssociatedServerIds: [1],
      ),
    );

    final state = await waitForChecked(createBloc());

    final entry = state.serverProviderCredentials.single;
    expect(entry.status, TokenStatus.noAccess);
    expect(entry.data.associatedServerUuids, ['server-uuid']);
    expect(state.serversWithoutProviderCredentials, isEmpty);
    verify(provider.getServers).called(1);
  });

  test('validates an associated server through its provider ID', () async {
    await resourcesModel.addServer(
      aServer(
        uuid: 'server-a',
        hostingDetails: aServerHostingDetails(providerId: 'provider-7'),
      ),
    );
    await resourcesModel.addServerProviderToken(
      aServerProviderCredential(
        token: 'provider-token',
        associatedServerUuids: ['server-a'],
      ),
    );

    final state = await waitForChecked(createBloc());

    expect(state.serverProviderCredentials.single.status, TokenStatus.valid);
    verify(() => provider.tryInitApiByToken('provider-token')).called(1);
    verify(() => provider.getServers()).called(1);
  });

  test('reports no access when the provider server is absent', () async {
    await resourcesModel.addServer(
      aServer(
        uuid: 'server-a',
        hostingDetails: aServerHostingDetails(providerId: 'provider-7'),
      ),
    );
    await resourcesModel.addServerProviderToken(
      aServerProviderCredential(
        token: 'provider-token',
        associatedServerUuids: ['server-a'],
      ),
    );
    when(() => provider.getServers()).thenAnswer(
      (_) async => GenericResult(
        success: true,
        data: [_providerServer('different-provider-id')],
      ),
    );

    final state = await waitForChecked(createBloc());

    expect(state.serverProviderCredentials.single.status, TokenStatus.noAccess);
  });

  test(
    'keeps emitted server and credential associations as snapshots',
    () async {
      final credential = aServerProviderCredential(token: 'provider-token');
      await resourcesModel.addServerProviderToken(credential);
      final snapshot = await waitForChecked(createBloc());

      await resourcesModel.addServer(aServer(uuid: 'server-b'));
      credential.associatedServerUuids.add('server-b');

      expect(snapshot.servers, isEmpty);
      expect(
        snapshot.serverProviderCredentials.single.data.associatedServerUuids,
        isEmpty,
      );
      expect(snapshot.serverProviderCredentials.clear, throwsUnsupportedError);
    },
  );

  test(
    'publishes a completed check while another provider is pending',
    () async {
      final slowResponse = Completer<GenericResult<bool>>();
      when(
        () => provider.tryInitApiByToken('slow-fixture'),
      ).thenAnswer((_) => slowResponse.future);
      for (final (uuid, token) in [
        ('slow', 'slow-fixture'),
        ('fast', 'fast-fixture'),
      ]) {
        await resourcesModel.addServerProviderToken(
          aServerProviderCredential(uuid: uuid, token: token),
        );
      }

      final tokensBloc = bloc = TokensBloc(
        createServerProvider: (_) => provider,
      );
      try {
        final progress = await tokensBloc.stream
            .firstWhere(
              (final state) =>
                  state.serverProviderCredentials.lastOrNull?.status ==
                  TokenStatus.valid,
            )
            .timeout(const Duration(seconds: 2));
        expect(
          progress.serverProviderCredentials.first.status,
          TokenStatus.loading,
        );
      } finally {
        slowResponse.complete(GenericResult(success: true, data: true));
      }
    },
  );

  testWidgets('a stalled token check becomes unavailable after 30 seconds', (
    final tester,
  ) async {
    final response = Completer<GenericResult<bool>>();
    when(
      () => provider.tryInitApiByToken('provider-token'),
    ).thenAnswer((_) => response.future);
    await tester.runAsync(
      () => resourcesModel.addServerProviderToken(
        aServerProviderCredential(token: 'provider-token'),
      ),
    );
    final tokensBloc = bloc = TokensBloc(createServerProvider: (_) => provider);

    try {
      await tester.pump();
      await tester.pump(const Duration(seconds: 29));
      expect(tokensBloc.state, isA<TokensInitial>());
      expect(
        tokensBloc.state.serverProviderCredentials.single.status,
        TokenStatus.loading,
      );

      await tester.pump(const Duration(seconds: 1));
      expect(tokensBloc.state, isA<TokensChecked>());
      expect(
        tokensBloc.state.serverProviderCredentials.single.status,
        TokenStatus.unavailable,
      );
    } finally {
      response.complete(GenericResult(success: true, data: true));
      await tester.pump();
    }
  });

  test(
    'retains the last result during a refresh and ignores an older response',
    () async {
      await resourcesModel.addServerProviderToken(
        aServerProviderCredential(token: 'provider-token'),
      );
      final tokensBloc = createBloc();
      await waitForChecked(tokensBloc);
      final olderStarted = Completer<void>();
      final olderResponse = Completer<GenericResult<bool>>();
      when(() => provider.tryInitApiByToken('provider-token')).thenAnswer((_) {
        olderStarted.complete();
        return olderResponse.future;
      });

      final refreshing = tokensBloc.stream.firstWhere(
        (final state) => state is TokensInitial,
      );
      tokensBloc.add(const RevalidateTokens());
      await olderStarted.future;
      try {
        expect(
          (await refreshing).serverProviderCredentials.single.status,
          TokenStatus.valid,
        );

        when(
          () => provider.tryInitApiByToken('provider-token'),
        ).thenAnswer((_) async => GenericResult(success: true, data: false));
        final current = waitForChecked(tokensBloc);
        tokensBloc.add(const RevalidateTokens());
        expect(
          (await current).serverProviderCredentials.single.status,
          TokenStatus.invalid,
        );
      } finally {
        olderResponse.complete(GenericResult(success: true, data: true));
      }
      await Future<void>.delayed(Duration.zero);
      expect(
        tokensBloc.state.serverProviderCredentials.single.status,
        TokenStatus.invalid,
      );
    },
  );

  for (final (code, expected) in [
    (401, TokenStatus.invalid),
    (403, TokenStatus.noAccess),
    (503, TokenStatus.unavailable),
  ]) {
    test('classifies HTTP $code for an unlinked hosting token', () async {
      await resourcesModel.addServerProviderToken(
        aServerProviderCredential(token: 'provider-token'),
      );
      when(() => provider.tryInitApiByToken('provider-token')).thenAnswer(
        (_) async => GenericResult(success: false, code: code, data: false),
      );
      final state = await waitForChecked(createBloc());

      expect(state.serverProviderCredentials.single.status, expected);
    });
  }

  for (final duringResourceCheck in [false, true]) {
    test(
      'reports provider unavailability during ${duringResourceCheck ? 'resource' : 'credential'} check',
      () async {
        await resourcesModel.addServer(
          aServer(
            uuid: 'server-a',
            hostingDetails: aServerHostingDetails(providerId: 'provider-7'),
          ),
        );
        await resourcesModel.addServerProviderToken(
          aServerProviderCredential(
            token: 'provider-token',
            associatedServerUuids: ['server-a'],
          ),
        );
        if (duringResourceCheck) {
          when(() => provider.getServers()).thenAnswer(
            (_) async => GenericResult(success: false, code: 503, data: []),
          );
        } else {
          when(() => provider.tryInitApiByToken('provider-token')).thenAnswer(
            (_) async => GenericResult(success: false, code: 503, data: false),
          );
        }

        final state = await waitForChecked(createBloc());

        expect(
          state.serverProviderCredentials.single.status,
          TokenStatus.unavailable,
        );
      },
    );
  }

  test('uses the legacy bearer token to check linked servers', () async {
    await resourcesModel.addServer(
      aServer(
        uuid: 'server-a',
        hostingDetails: aServerHostingDetails(providerId: 'provider-7'),
      ),
    );
    await resourcesModel.addServerProviderToken(
      ServerProviderCredential(
        uuid: 'legacy-key',
        tokenId: null,
        credentials: null,
        legacyToken: 'provider-token',
        provider: ServerProviderType.hetzner,
        associatedServerUuids: ['server-a'],
      ),
    );

    final state = await waitForChecked(createBloc());

    expect(state.serverProviderCredentials.single.status, TokenStatus.valid);
  });

  test('checks Porkbun permissions for each associated domain', () async {
    await resourcesModel.addDnsProviderToken(
      aDnsProviderCredential(
        provider: DnsProviderType.porkbun,
        tokenId: 'fixture-key-id',
        associatedDomainNames: ['enabled.example', 'disabled.example'],
      ),
    );
    final tokensBloc = bloc = TokensBloc(
      createDnsProvider: (final settings) =>
          DnsProviderFactory.createDnsProviderInterface(
            settings,
            clientFactory: (final options) => Dio(options)
              ..interceptors.add(
                InterceptorsWrapper(
                  onRequest: (final request, final handler) {
                    final data = switch (request.path) {
                      '/ping' => {
                        'status': 'SUCCESS',
                        'credentialsValid': true,
                      },
                      '/domain/listAll' => {
                        'status': 'SUCCESS',
                        'domains': [
                          for (final (domain, access) in [
                            ('enabled.example', 1),
                            ('disabled.example', 0),
                          ])
                            {
                              'domain': domain,
                              'createDate': '',
                              'expireDate': '',
                              'status': 'ACTIVE',
                              'tld': 'example',
                              'apiAccess': access,
                            },
                        ],
                      },
                      _ => throw StateError('Unexpected path ${request.path}'),
                    };
                    handler.resolve(
                      Response<dynamic>(
                        requestOptions: request,
                        statusCode: 200,
                        data: data,
                      ),
                    );
                  },
                ),
              ),
          ),
    );

    final state = await waitForChecked(tokensBloc);

    expect(state.dnsProviderCredentials.single.status, TokenStatus.noAccess);
  });

  test('one attachment starts one round of token checks', () async {
    final server = aServer();
    final credential = aServerProviderCredential(
      token: 'provider-token',
      associatedServerUuids: [],
    );
    await resourcesModel.addServer(server);
    await resourcesModel.saveProviderCredential(credential);
    final tokens = createBloc();
    await waitForChecked(tokens);
    clearInteractions(provider);
    final checked = waitForChecked(tokens);
    await resourcesModel.attachServerProviderCredential(
      server: server,
      credential: credential,
      selectedServer: _providerServer('provider-7'),
    );
    await checked;
    await pumpEventQueue();
    verify(() => provider.tryInitApiByToken('provider-token')).called(1);
    verify(provider.getServers).called(1);
  });

  test('filters associated servers', () async {
    final associatedServer = aServer(uuid: 'associated-server');
    final unassociatedServer = aServer(uuid: 'unassociated-server');
    final manualServer = aServer(
      uuid: 'manual-server',
      hostingDetails: aServerHostingDetails(
        provider: ServerProviderType.unknown,
      ),
    );
    await resourcesModel.addServer(associatedServer);
    await resourcesModel.addServer(unassociatedServer);
    await resourcesModel.addServer(manualServer);
    final credential = aServerProviderCredential(
      associatedServerUuids: ['associated-server'],
    );
    final state = TokensChecked(
      servers: resourcesModel.servers,
      serverProviderCredentials: [
        TokenStatusWrapper(data: credential, status: TokenStatus.valid),
      ],
      dnsProviderCredentials: const [],
      backupsCredentials: const [],
    );

    expect(state.serversWithoutProviderCredentials, [unassociatedServer]);
  });
}
