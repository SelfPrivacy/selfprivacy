import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:mocktail/mocktail.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/config/hive_config.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/graphql_transport.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/server_api/server_api.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/server_api/server_mutation_result.dart';
import 'package:selfprivacy/logic/bloc/tokens/tokens_bloc.dart';
import 'package:selfprivacy/logic/cubit/server_installation/server_installation_cubit.dart';
import 'package:selfprivacy/logic/cubit/server_installation/server_installation_repository.dart';
import 'package:selfprivacy/logic/get_it/resources_model.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/hive/wizards_data/server_installation_wizard_data.dart';
import 'package:selfprivacy/logic/models/json/device_token.dart';
import 'package:selfprivacy/logic/models/json/dns_records.dart';
import 'package:selfprivacy/logic/providers/dns_providers/dns_provider.dart';
import 'package:selfprivacy/logic/providers/dns_providers/dns_provider_factory.dart';
import 'package:selfprivacy/logic/providers/provider_settings.dart';
import 'package:selfprivacy/logic/providers/resolve_provider.dart';

import '../../../../fakes/hive/in_memory_hive.dart';
import '../../../../helpers/dns/scripted_dns_transport.dart';
import '../../../../helpers/fixtures/credential_fixtures.dart';
import '../../../../helpers/fixtures/dns_record_fixtures.dart';
import '../../../../helpers/fixtures/dns_txt_values.dart';
import '../../../../helpers/fixtures/json_fixture.dart';
import '../../../../helpers/fixtures/server_fixtures.dart';

class _MockServerApi extends Mock implements ServerApi {}

class _MockDnsProvider extends Mock implements DnsProvider {}

class _FixedIpRepository extends ServerInstallationRepository {
  _FixedIpRepository({
    required super.serverApi,
    required super.deviceName,
    super.dnsProvider,
  });

  @override
  Future<String> getServerIpFromDomain(final ServerDomain serverDomain) async =>
      '203.0.113.10';
}

void main() {
  setUpAll(() async {
    registerFallbackValue(DeviceToken(device: 'device', token: 'token'));
    registerFallbackValue(aDnsRecord());
    registerFallbackValue(aServerDomain());
    await setUpInMemoryHive();
  });
  tearDownAll(tearDownInMemoryHive);

  late _MockServerApi api;
  late _MockDnsProvider dns;
  late ResourcesModel resources;
  late ServerInstallationRepository repository;
  late Map<String, Object?> lastFactoryCall;

  setUp(() async {
    await Hive.openBox(BNames.serverInstallationBox);
    await Hive.openBox(BNames.wizardDataBox);
    await Hive.openBox(BNames.resourcesBox);

    final wizard = WizardDataModel()..init();
    await wizard.setServerDomain(aServerDomain());
    await wizard.setServerDetails(aServerHostingDetails());
    getIt.registerSingleton<WizardDataModel>(wizard);
    resources = ResourcesModel(wizardData: wizard)..init();
    getIt.registerSingleton<ResourcesModel>(resources);

    api = _MockServerApi();
    dns = _MockDnsProvider();
    lastFactoryCall = {};
    repository = _FixedIpRepository(
      dnsProvider: dns,
      deviceName: () async => 'Test device',
      serverApi:
          ({
            required final GraphQLDomainProvider domainProvider,
            final GraphQLTokenProvider? tokenProvider,
          }) {
            lastFactoryCall = {
              'isWithToken': tokenProvider != null,
              'token': tokenProvider?.call(),
              'domain': domainProvider(),
            };
            return api;
          },
    );
  });

  tearDown(() async {
    await resources.dispose();
    await getIt.reset();
    for (final String name in [
      BNames.serverInstallationBox,
      BNames.wizardDataBox,
      BNames.resourcesBox,
    ]) {
      final Box box = Hive.box(name);
      await box.clear();
      await box.close();
    }
  });

  group('load', () {
    TokensState tokensState() => TokensChecked(
      servers: resources.servers,
      serverProviderCredentials: [
        for (final credential in resources.serverProviderCredentials)
          TokenStatusWrapper(data: credential, status: TokenStatus.loading),
      ],
      dnsProviderCredentials: const [],
      backupsCredentials: const [],
    );

    setUp(() async {
      await getIt<WizardDataModel>().clearServerInstallation();
      await resources.addServer(aServer());
    });

    test('loads the credentials linked to the saved server', () async {
      await resources.addServerProviderToken(
        aServerProviderCredential(uuid: 'hosting-a', token: 'hosting-a'),
      );
      await resources.addServerProviderToken(
        aServerProviderCredential(
          uuid: 'hosting-b',
          token: 'hosting-b',
          associatedServerUuids: ['server-uuid'],
        ),
      );
      await resources.addDnsProviderToken(
        aDnsProviderCredential(uuid: 'dns-a', token: 'dns-a'),
      );
      await resources.addDnsProviderToken(
        aDnsProviderCredential(
          uuid: 'dns-b',
          token: 'dns-b',
          associatedDomainNames: ['example.org'],
        ),
      );
      await resources.dispose();
      await Hive.box(BNames.resourcesBox).close();
      await Hive.openBox(BNames.resourcesBox);
      await getIt.unregister<ResourcesModel>();
      resources = ResourcesModel()..init();
      getIt.registerSingleton<ResourcesModel>(resources);

      final state = await repository.load();

      expect(state, isA<ServerInstallationFinished>());
      expect(state.providerApiToken, 'hosting-b');
      expect(state.dnsApiCredential?.uuid, 'dns-b');
    });

    test('loads the saved server without provider credentials', () async {
      final state = await repository.load();

      expect(state, isA<ServerInstallationFinished>());
      expect(state.providerApiToken, isNull);
      expect(state.dnsApiCredential, isNull);
    });

    test(
      'loads a legacy hosting key linked by the provider server ID',
      () async {
        await resources.addServerProviderToken(
          aServerProviderCredential(uuid: 'hosting-a', token: 'hosting-a'),
        );
        await resources.addServerProviderToken(
          aServerProviderCredential(
            uuid: 'legacy-hosting',
            token: 'legacy-hosting',
            legacyAssociatedServerIds: [1],
          ),
        );

        final state = await repository.load();

        expect(state.providerApiToken, 'legacy-hosting');
        expect(resolveServerProvider(resources, 'server-uuid'), isNotNull);
        expect(tokensState().serversWithoutProviderCredentials, isEmpty);
      },
    );

    for (final invalid in ['wrong provider', 'blank token']) {
      test('ignores a hosting binding with a $invalid everywhere', () async {
        await resources.addServerProviderToken(
          aServerProviderCredential(
            provider: invalid == 'wrong provider'
                ? ServerProviderType.digitalOcean
                : ServerProviderType.hetzner,
            token: invalid == 'blank token' ? ' ' : 'other',
            associatedServerUuids: ['server-uuid'],
          ),
        );
        expect((await repository.load()).providerApiToken, isNull);
        expect(resolveServerProvider(resources, 'server-uuid'), isNull);
        expect(
          tokensState().serversWithoutProviderCredentials,
          resources.servers,
        );
      });
    }

    test(
      'does not choose between multiple keys linked to the server',
      () async {
        for (final suffix in ['a', 'b']) {
          await resources.addServerProviderToken(
            aServerProviderCredential(
              uuid: 'hosting-$suffix',
              token: 'hosting-$suffix',
              associatedServerUuids: ['server-uuid'],
            ),
          );
          await resources.addDnsProviderToken(
            aDnsProviderCredential(
              uuid: 'dns-$suffix',
              token: 'dns-$suffix',
              associatedDomainNames: ['example.org'],
            ),
          );
        }

        final state = await repository.load();

        expect(state, isA<ServerInstallationFinished>());
        expect(state.providerApiToken, isNull);
        expect(state.dnsApiCredential, isNull);
        expect(resolveServerProvider(resources, 'server-uuid'), isNull);
        expect(resolveDnsProvider(resources, 'server-uuid'), isNull);
        expect(
          tokensState().serversWithoutProviderCredentials,
          resources.servers,
        );
      },
    );
  });

  test('the cubit builds its own repository when none is injected', () {
    final cubit = ServerInstallationCubit();
    addTearDown(cubit.close);

    expect(cubit.repository, isNotNull);
  });

  group('probeServer', () {
    test('builds an anonymous client, so no token can leak', () async {
      when(
        () => api.probe(),
      ).thenAnswer((_) async => ServerProbeResult.reachable);

      await repository.probeServer();

      expect(lastFactoryCall['isWithToken'], isFalse);
      expect(lastFactoryCall['token'], isNull);
      expect(lastFactoryCall['domain'], 'example.org');
    });

    test('passes the probe result through', () async {
      when(
        () => api.probe(),
      ).thenAnswer((_) async => ServerProbeResult.untrustedCertificate);

      expect(
        await repository.probeServer(),
        ServerProbeResult.untrustedCertificate,
      );
    });
  });

  for (final (token, zoneName, expected) in [
    ('other-zone-token', 'other.example', false),
    ('server-zone-token', 'example.org', true),
  ]) {
    test('validates access with a Cloudflare token for $zoneName', () async {
      getIt.registerSingleton<ConsoleModel>(ConsoleModel());
      final transport = ScriptedDnsTransport((final request) async {
        expect(request.headers['Authorization'], 'Bearer $token');
        if (request.uri.path.endsWith('/user/tokens/verify')) {
          return const DnsReply({
            'success': true,
            'result': {'status': 'active'},
          });
        }
        expect(request.uri.path, endsWith('/zones'));
        final zones = loadJsonFixture('dns_providers/cloudflare/zones.json');
        ((zones['result'] as List).single as Map)['name'] = zoneName;
        return DnsReply(zones);
      });
      final provider = DnsProviderFactory.createDnsProviderInterface(
        DnsProviderSettings(
          provider: DnsProviderType.cloudflare,
          token: token,
          isAuthorized: true,
        ),
        clientFactory: transport.call,
      );
      final subject = ServerInstallationRepository(dnsProvider: provider);

      final result = await subject.validateDnsToken(
        aDnsProviderCredential(token: token),
        'example.org',
      );

      expect(result.success, isTrue);
      expect(result.data, expected);
      expect(
        getIt<WizardDataModel>().serverInstallation!.dnsProviderCredential,
        isNull,
      );
    });
  }

  test('createDkimRecord uses the wizard server connection', () async {
    when(api.getDnsRecords).thenAnswer((_) async => []);

    await expectLater(
      repository.createDkimRecord(aServerDomain()),
      throwsA(anything),
    );

    expect(lastFactoryCall['isWithToken'], isTrue);
    expect(lastFactoryCall['token'], 'api-token');
    expect(lastFactoryCall['domain'], 'example.org');
  });

  for (final type in [
    DnsProviderType.cloudflare,
    DnsProviderType.digitalOcean,
    DnsProviderType.porkbun,
    DnsProviderType.desec,
  ]) {
    test(
      'a rejected ${type.name} DKIM write cannot look successful to the installer',
      () async {
        getIt.registerSingleton<ConsoleModel>(ConsoleModel());
        when(api.getDnsRecords).thenAnswer(
          (_) async => [
            aDnsRecord(
              name: 'selector._domainkey',
              type: 'TXT',
              content: 'test-public-key',
            ),
          ],
        );
        final transport = ScriptedDnsTransport((final request) async {
          if (request.uri.path.endsWith('/zones')) {
            final zones = loadJsonFixture(
              'dns_providers/cloudflare/zones.json',
            );
            ((zones['result'] as List).single as Map)['name'] = 'example.org';
            return DnsReply(zones);
          }
          return const DnsReply({}, status: 503);
        });
        final provider = DnsProviderFactory.createDnsProviderInterface(
          DnsProviderSettings(
            provider: type,
            token: 'synthetic-token',
            tokenId: 'synthetic-id',
            isAuthorized: true,
          ),
          clientFactory: transport.call,
        );
        final subject = _FixedIpRepository(
          deviceName: () async => 'test',
          dnsProvider: provider,
          serverApi: ({required final domainProvider, final tokenProvider}) =>
              api,
        );
        await expectLater(
          subject.createDkimRecord(aServerDomain()),
          throwsA(
            type == DnsProviderType.desec
                ? isA<StateError>()
                : isA<DioException>(),
          ),
        );
      },
    );
  }

  test(
    'createDkimRecord submits the server DKIM value and selected domain',
    () async {
      when(api.getDnsRecords).thenAnswer(
        (_) async => [
          aDnsRecord(name: 'api'),
          aDnsRecord(
            name: 'selector._domainkey',
            type: 'TXT',
            content: dnsTestDkim,
          ),
        ],
      );
      when(
        () => dns.setDnsRecord(any(), any()),
      ).thenAnswer((_) async => GenericResult(success: true, data: null));
      await repository.createDkimRecord(aServerDomain());
      final captured = verify(
        () => dns.setDnsRecord(captureAny(), captureAny()),
      ).captured;
      expect((captured.first as DnsRecord).name, 'selector._domainkey');
      expect((captured.first as DnsRecord).content, dnsTestDkim);
      expect((captured.last as ServerDomain).domainName, 'example.org');
    },
  );

  group('restart', () {
    test(
      'succeeds on an accepted reboot, over an authenticated client',
      () async {
        when(() => api.reboot()).thenAnswer(
          (_) async => ServerMutationResult<void>(
            outcome: ServerMutationOutcome.confirmed,
            payload: const ServerMutationPayload.notExpected(),
          ),
        );

        expect(
          (await repository.restart()).outcome,
          ServerMutationOutcome.confirmed,
        );
        expect(lastFactoryCall['isWithToken'], isTrue);
        expect(lastFactoryCall['token'], 'api-token');
      },
    );

    test('fails when the server refuses the reboot', () async {
      when(() => api.reboot()).thenAnswer(
        (_) async => ServerMutationResult<void>(
          outcome: ServerMutationOutcome.rejected,
          payload: const ServerMutationPayload.notExpected(),
        ),
      );

      expect(
        (await repository.restart()).outcome,
        ServerMutationOutcome.rejected,
      );
    });
  });

  group(
    'the certificate and reboot gates round-trip through the wizard box',
    () {
      // Reopening the box forces the generated adapter to deserialize rather
      // than hand back the cached instance. Both fields reuse the Hive ids of
      // the old reset flags, so this is what proves the reuse is safe.
      Future<ServerInstallationWizardData> reload() async {
        await Hive.box(BNames.wizardDataBox).close();
        await Hive.openBox(BNames.wizardDataBox);
        return (WizardDataModel()..init()).serverInstallation!;
      }

      test('saveIsCertificateVerified', () async {
        await repository.saveIsCertificateVerified(certificateVerified: true);

        expect((await reload()).isCertificateVerified, isTrue);
      });

      test('saveIsServerRebooted', () async {
        await repository.saveIsServerRebooted(serverRebooted: true);

        expect((await reload()).isServerRebooted, isTrue);
      });
    },
  );

  group('getRecoveryCapabilities', () {
    Future<ServerRecoveryCapabilities> capabilitiesFor(final String? version) {
      when(() => api.getApiVersion()).thenAnswer((_) async => version);
      return repository.getRecoveryCapabilities(aServerDomain());
    }

    test('a server that does not answer offers nothing', () async {
      expect(await capabilitiesFor(null), ServerRecoveryCapabilities.none);
      expect(lastFactoryCall['isWithToken'], isFalse);
    });

    test('a pre-1.2 server only offers the legacy path', () async {
      expect(await capabilitiesFor('1.1.9'), ServerRecoveryCapabilities.legacy);
    });

    test('1.2.0 and later offer login tokens', () async {
      expect(
        await capabilitiesFor('1.2.0'),
        ServerRecoveryCapabilities.loginTokens,
      );
    });

    test('an unparseable version offers nothing', () async {
      expect(
        await capabilitiesFor('not-a-version'),
        ServerRecoveryCapabilities.none,
      );
    });
  });

  group('unusable authorization results', () {
    final results = [
      ServerMutationResult<String>(
        outcome: ServerMutationOutcome.rejected,
        payload: const ServerMutationPayload.available('secret-sentinel'),
        message: 'secret-sentinel',
      ),
      ServerMutationResult<String>(
        outcome: ServerMutationOutcome.indeterminate,
        payload: const ServerMutationPayload.unreadable(),
        message: 'secret-sentinel',
      ),
      ServerMutationResult<String>(
        outcome: ServerMutationOutcome.confirmed,
        payload: const ServerMutationPayload.missing(),
        message: 'secret-sentinel',
      ),
      ServerMutationResult<String>(
        outcome: ServerMutationOutcome.confirmed,
        payload: const ServerMutationPayload.available(''),
      ),
    ];

    for (final result in results) {
      test(
        'device-key chain stops at ${result.outcome.name}/${result.payload.status.name}',
        () async {
          when(api.createDeviceToken).thenAnswer((_) async => result);
          await expectLater(
            repository.authorizeByApiToken(
              aServerDomain(),
              'existing-token',
              ServerRecoveryCapabilities.loginTokens,
            ),
            throwsA(
              isA<ServerAuthorizationException>().having(
                (final error) => error.message,
                'message',
                isNot(contains('secret-sentinel')),
              ),
            ),
          );
          verifyNever(() => api.authorizeDevice(any()));
        },
      );

      test(
        'API-token chain stops if authorization returns ${result.outcome.name}/${result.payload.status.name}',
        () async {
          when(api.createDeviceToken).thenAnswer(
            (_) async => ServerMutationResult<String>(
              outcome: ServerMutationOutcome.confirmed,
              payload: const ServerMutationPayload.available('device-key'),
            ),
          );
          when(
            () => api.authorizeDevice(any()),
          ).thenAnswer((_) async => result);
          await expectLater(
            repository.authorizeByApiToken(
              aServerDomain(),
              'existing-token',
              ServerRecoveryCapabilities.loginTokens,
            ),
            throwsA(
              isA<ServerAuthorizationException>().having(
                (final error) => error.message,
                'message',
                isNot(contains('secret-sentinel')),
              ),
            ),
          );
          final token =
              verify(() => api.authorizeDevice(captureAny())).captured.single
                  as DeviceToken;
          expect(token.token, 'device-key');
        },
      );

      for (final recovery in [true, false]) {
        test(
          'authorization recovery=$recovery rejects ${result.outcome.name}/${result.payload.status.name}',
          () async {
            when(
              () => api.useRecoveryToken(any()),
            ).thenAnswer((_) async => result);
            when(
              () => api.authorizeDevice(any()),
            ).thenAnswer((_) async => result);
            await expectLater(
              recovery
                  ? repository.authorizeByRecoveryKey(
                      aServerDomain(),
                      'key',
                      ServerRecoveryCapabilities.loginTokens,
                    )
                  : repository.authorizeByNewDeviceKey(
                      aServerDomain(),
                      'key',
                      ServerRecoveryCapabilities.loginTokens,
                    ),
              throwsA(
                isA<ServerAuthorizationException>().having(
                  (final error) => error.message,
                  'message',
                  isNot(contains('secret-sentinel')),
                ),
              ),
            );
          },
        );
      }
    }
  });

  group('recovery token age', () {
    Future<void> expectFresh(
      final Future<ServerHostingDetails> Function() authorize,
    ) async {
      final before = DateTime.now();
      final details = await authorize();
      final after = DateTime.now();

      expect(details.apiToken, 'fresh-token');
      expect(details.apiTokenRotatedAt, isNotNull);
      expect(details.apiTokenRotatedAt!.isBefore(before), isFalse);
      expect(details.apiTokenRotatedAt!.isAfter(after), isFalse);
    }

    test('a new-device key produces a fresh token', () async {
      when(() => api.authorizeDevice(any())).thenAnswer(
        (_) async => ServerMutationResult(
          outcome: ServerMutationOutcome.confirmed,
          payload: const ServerMutationPayload.available('fresh-token'),
        ),
      );

      await expectFresh(
        () => repository.authorizeByNewDeviceKey(
          aServerDomain(),
          'new-device-key',
          ServerRecoveryCapabilities.loginTokens,
        ),
      );
    });

    test('a recovery key produces a fresh token', () async {
      when(() => api.useRecoveryToken(any())).thenAnswer(
        (_) async => ServerMutationResult(
          outcome: ServerMutationOutcome.confirmed,
          payload: const ServerMutationPayload.available('fresh-token'),
        ),
      );

      await expectFresh(
        () => repository.authorizeByRecoveryKey(
          aServerDomain(),
          'recovery-key',
          ServerRecoveryCapabilities.loginTokens,
        ),
      );
    });

    test('a current API token is exchanged for a fresh device token', () async {
      when(() => api.createDeviceToken()).thenAnswer(
        (_) async => ServerMutationResult(
          outcome: ServerMutationOutcome.confirmed,
          payload: const ServerMutationPayload.available('device-key'),
        ),
      );
      when(() => api.authorizeDevice(any())).thenAnswer(
        (_) async => ServerMutationResult(
          outcome: ServerMutationOutcome.confirmed,
          payload: const ServerMutationPayload.available('fresh-token'),
        ),
      );

      await expectFresh(
        () => repository.authorizeByApiToken(
          aServerDomain(),
          'api-token',
          ServerRecoveryCapabilities.loginTokens,
        ),
      );
    });

    test('a legacy supplied token keeps an unknown age', () async {
      when(() => api.isHttpServerWorking()).thenAnswer((_) async => true);

      final details = await repository.authorizeByApiToken(
        aServerDomain(),
        'legacy-token',
        ServerRecoveryCapabilities.legacy,
      );

      expect(details.apiToken, 'legacy-token');
      expect(details.apiTokenRotatedAt, isNull);
    });
  });

  test(
    'isHttpServerWorking asks the server over an authenticated client',
    () async {
      when(() => api.isHttpServerWorking()).thenAnswer((_) async => true);

      expect(await repository.isHttpServerWorking(), isTrue);
      expect(lastFactoryCall['isWithToken'], isTrue);
      expect(lastFactoryCall['token'], 'api-token');
    },
  );
}
