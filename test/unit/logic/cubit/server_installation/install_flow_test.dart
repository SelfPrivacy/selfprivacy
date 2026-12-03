import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/server_api/server_api.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/server_api/server_mutation_result.dart';
import 'package:selfprivacy/logic/connection/server_connection_hub.dart';
import 'package:selfprivacy/logic/cubit/server_installation/server_installation_cubit.dart';
import 'package:selfprivacy/logic/cubit/server_installation/server_installation_repository.dart';
import 'package:selfprivacy/logic/models/json/dns_records.dart';
import 'package:selfprivacy/logic/models/provisioning_result.dart';
import 'package:selfprivacy/logic/providers/dns_providers/dns_provider.dart';
import 'package:selfprivacy/logic/providers/server_providers/server_provider.dart';

import '../../../../helpers/fixtures/credential_fixtures.dart';
import '../../../../helpers/fixtures/server_fixtures.dart';

class _Navigation extends Mock implements NavigationService {}

class _MockRepository extends Mock implements ServerInstallationRepository {}

class _ServerProvider extends Mock implements ServerProvider {}

class _DnsProvider extends Mock implements DnsProvider {}

class _ConnectionHub extends Mock implements ServerConnectionHub {}

ServerInstallationNotFinished _stateAfterServerStarted({
  final bool isCertificateVerified = false,
}) => ServerInstallationNotFinished(
  providerApiToken: 'srv-token',
  serverTypeIdentificator: 'cx22',
  serverLocation: 'fsn1',
  dnsApiCredential: aDnsProviderCredential(),
  serverDomain: aServerDomain(),
  serverDetails: aServerHostingDetails(),
  isServerStarted: true,
  isCertificateVerified: isCertificateVerified,
  isServerRebooted: false,
  isLoading: false,
  dnsMatches: null,
  customSshKey: null,
);

void main() {
  setUpAll(() {
    registerFallbackValue(aProvisioningRequest());
    registerFallbackValue(aServerHostingDetails());
    registerFallbackValue(aServerDomain());
    registerFallbackValue(<DnsRecord>[]);
  });
  late _MockRepository repository;
  late ServerInstallationCubit cubit;

  setUp(() {
    getIt.registerSingleton<NavigationService>(_Navigation());
    repository = _MockRepository();
    cubit = ServerInstallationCubit(repository: repository);

    when(
      () => repository.saveIsCertificateVerified(
        certificateVerified: any(named: 'certificateVerified'),
      ),
    ).thenAnswer((_) async {});
    when(
      () => repository.saveIsServerRebooted(
        serverRebooted: any(named: 'serverRebooted'),
      ),
    ).thenAnswer((_) async {});
  });

  tearDown(() async {
    cubit.closeTimer();
    await cubit.close();
    await getIt.reset();
  });

  test(
    'recovery only saves a DNS token that can access the server domain',
    () async {
      final domain = aServerDomain();
      final denied = aDnsProviderCredential(token: 'other-zone');
      final allowed = aDnsProviderCredential(token: 'server-zone');
      final hub = _ConnectionHub();
      getIt.registerSingleton<ServerConnectionHub>(hub);
      final dnsStep = ServerInstallationRecovery(
        currentStep: RecoveryStep.dnsProviderToken,
        recoveryCapabilities: ServerRecoveryCapabilities.legacy,
        serverDomain: domain,
        serverDetails: aServerHostingDetails(),
      );
      when(repository.load).thenAnswer((_) async => dnsStep);
      when(
        () => repository.validateDnsToken(denied, domain.domainName),
      ).thenAnswer((_) async => GenericResult(success: true, data: false));
      when(
        () => repository.validateDnsToken(allowed, domain.domainName),
      ).thenAnswer((_) async => GenericResult(success: true, data: true));
      when(() => repository.setDnsApiToken(allowed)).thenAnswer((_) async {});
      when(
        () => repository.saveIsServerStarted(serverStarted: true),
      ).thenAnswer((_) async {});
      when(
        () => repository.saveIsRecoveringServer(isRecoveringServer: false),
      ).thenAnswer((_) async {});
      when(
        () => repository.saveHasFinalChecked(finalCheckCompleted: true),
      ).thenAnswer((_) async {});

      await cubit.load();
      await cubit.setDnsApiCredential(denied);

      expect(cubit.state, same(dnsStep));
      verifyNever(() => repository.setDnsApiToken(denied));
      verify(
        () => getIt<NavigationService>().showSnackBar(
          'recovering.domain_not_available_on_token',
        ),
      ).called(1);
      verifyNever(hub.resume);

      await cubit.setDnsApiCredential(allowed);

      expect(cubit.state, isA<ServerInstallationFinished>());
      expect(cubit.state.dnsApiCredential, same(allowed));
      expect(cubit.state.serverDomain, same(domain));
      verify(() => repository.setDnsApiToken(allowed)).called(1);
      verify(hub.resume).called(1);
    },
  );

  group('provisioning', () {
    late _ServerProvider provider;
    late Completer<ProvisioningResult> response;

    setUp(() async {
      await cubit.close();
      provider = _ServerProvider();
      cubit = ServerInstallationCubit(
        repository: repository,
        serverProvider: provider,
      );
      response = Completer<ProvisioningResult>();
      when(
        () => provider.provisionServer(any()),
      ).thenAnswer((_) => response.future);
      when(() => repository.load()).thenAnswer(
        (_) async => ServerInstallationNotFinished(
          providerApiToken: 'provider-token',
          serverTypeIdentificator: 'cpx22',
          serverLocation: 'fsn1',
          dnsApiCredential: aDnsProviderCredential(),
          serverDomain: aServerDomain(),
          isServerStarted: false,
          isCertificateVerified: false,
          isServerRebooted: false,
          isLoading: false,
          dnsMatches: null,
          customSshKey: null,
        ),
      );
      await cubit.load();
    });

    test(
      'DNS conflicts are removed before publishing the exact installer records',
      () async {
        final dns = _DnsProvider();
        await cubit.close();
        cubit = ServerInstallationCubit(
          repository: repository,
          serverProvider: provider,
          dnsProvider: dns,
        );
        await cubit.load();
        when(
          () => repository.saveServerDetails(any()),
        ).thenAnswer((_) async {});
        final removalStarted = Completer<void>();
        final allowCreation = Completer<GenericResult<void>>();
        List<DnsRecord>? removed;
        List<DnsRecord>? created;
        when(
          () => dns.removeDomainRecords(
            records: any(named: 'records'),
            domain: any(named: 'domain'),
          ),
        ).thenAnswer((final invocation) {
          removed = invocation.namedArguments[#records] as List<DnsRecord>;
          removalStarted.complete();
          return allowCreation.future;
        });
        when(
          () => dns.createDomainRecords(
            records: any(named: 'records'),
            domain: any(named: 'domain'),
          ),
        ).thenAnswer((final invocation) async {
          created = invocation.namedArguments[#records] as List<DnsRecord>;
          return GenericResult(success: true, data: null);
        });
        final pending = cubit.createServerAndSetDnsRecords();
        response.complete(
          ProvisioningCompleted(
            details: aServerHostingDetails(),
            resources: [],
          ),
        );
        await removalStarted.future;
        expect(created, isNull);
        expect(removed!.map((final r) => (r.name, r.type)), [
          ('example.org', 'A'),
          ('api', 'A'),
          ('auth', 'A'),
          ('cloud', 'A'),
          ('@', 'MX'),
          ('_dmarc', 'TXT'),
          ('example.org', 'TXT'),
          ('selector._domainkey', 'TXT'),
        ]);
        allowCreation.complete(GenericResult(success: true, data: null));
        await pending;
        expect(created!.map((final r) => (r.name, r.type)), [
          ('example.org', 'A'),
          ('api', 'A'),
          ('auth', 'A'),
          ('cloud', 'A'),
          ('@', 'MX'),
          ('_dmarc', 'TXT'),
          ('example.org', 'TXT'),
        ]);
        expect(
          created!.singleWhere((final r) => r.type == 'MX').content,
          'example.org',
        );
        expect(created!.last.content, 'v=spf1 a mx ip4:203.0.113.10 -all');
      },
    );

    test('double submission creates only one attempt', () async {
      final first = cubit.createServerAndSetDnsRecords();
      final second = cubit.createServerAndSetDnsRecords();
      verify(() => provider.provisionServer(any())).called(1);
      await cubit.close();
      response.complete(
        ProvisioningFailed(
          stage: ProvisioningStage.createServer,
          kind: ProvisioningFailureKind.indeterminate,
          resources: [],
        ),
      );
      await Future.wait([first, second]);
      verifyNever(() => repository.saveServerDetails(any()));
    });

    test(
      'late completion after close cannot persist or continue DNS',
      () async {
        final pending = cubit.createServerAndSetDnsRecords();
        await cubit.close();
        response.complete(
          ProvisioningCompleted(
            details: aServerHostingDetails(),
            resources: [],
          ),
        );
        await pending;
        verifyNever(() => repository.saveServerDetails(any()));
      },
    );

    test(
      'late completion in another phase cannot persist or continue DNS',
      () async {
        final pending = cubit.createServerAndSetDnsRecords();
        when(() => repository.load()).thenAnswer(
          (_) async => const ServerInstallationRecovery(
            currentStep: RecoveryStep.serverProviderToken,
            recoveryCapabilities: ServerRecoveryCapabilities.none,
          ),
        );
        await cubit.load();
        response.complete(
          ProvisioningCompleted(
            details: aServerHostingDetails(),
            resources: [],
          ),
        );
        await pending;
        expect(cubit.state, isA<ServerInstallationRecovery>());
        verifyNever(() => repository.saveServerDetails(any()));
      },
    );
  });

  test('an unreachable server keeps waiting and sends nothing', () async {
    when(
      () => repository.probeServer(),
    ).thenAnswer((_) async => ServerProbeResult.unreachable);

    await cubit.waitForCertificate(state: _stateAfterServerStarted());

    verifyNever(() => repository.restart());
    verifyNever(
      () => repository.saveIsCertificateVerified(
        certificateVerified: any(named: 'certificateVerified'),
      ),
    );
  });

  test(
    'a self-signed certificate keeps waiting rather than rebooting',
    () async {
      when(
        () => repository.probeServer(),
      ).thenAnswer((_) async => ServerProbeResult.untrustedCertificate);

      await cubit.waitForCertificate(state: _stateAfterServerStarted());

      // The reboot is the first authenticated call of the install, so it must
      // not run while the server is still serving its ACME placeholder.
      verifyNever(() => repository.restart());
      expect(
        (cubit.state as ServerInstallationNotFinished).isWaitingForCertificate,
        isTrue,
      );
    },
  );

  test('a verified certificate records the gate as passed', () async {
    when(
      () => repository.probeServer(),
    ).thenAnswer((_) async => ServerProbeResult.reachable);

    await cubit.waitForCertificate(state: _stateAfterServerStarted());

    verify(
      () => repository.saveIsCertificateVerified(certificateVerified: true),
    ).called(1);
    expect(cubit.state.isCertificateVerified, isTrue);
  });

  group('rebootServer', () {
    ServerInstallationNotFinished afterCertificate() =>
        _stateAfterServerStarted(isCertificateVerified: true);

    test('records the reboot once the server accepts it', () async {
      when(() => repository.restart()).thenAnswer(
        (_) async => ServerMutationResult<void>(
          outcome: ServerMutationOutcome.confirmed,
          payload: const ServerMutationPayload.notExpected(),
        ),
      );

      await cubit.rebootServer(state: afterCertificate());

      verify(
        () => repository.saveIsServerRebooted(serverRebooted: true),
      ).called(1);
      expect(cubit.state.isServerRebooted, isTrue);
    });

    for (final outcome in [
      ServerMutationOutcome.rejected,
      ServerMutationOutcome.indeterminate,
    ]) {
      test(
        'stops without advancing or retrying after $outcome reboot',
        () async {
          when(() => repository.restart()).thenAnswer(
            (_) async => ServerMutationResult<void>(
              outcome: outcome,
              payload: const ServerMutationPayload.notExpected(),
            ),
          );

          await cubit.rebootServer(state: afterCertificate());

          verifyNever(
            () => repository.saveIsServerRebooted(
              serverRebooted: any(named: 'serverRebooted'),
            ),
          );
          expect(cubit.state.isServerRebooted, isFalse);
          expect(cubit.timer?.isActive ?? false, isFalse);
          expect(cubit.state, isNot(isA<TimerState>()));
        },
      );
    }
  });

  test(
    'a self-signed retry clears a stale certificate flag, so the wizard does '
    'not falsely claim success',
    () async {
      when(
        () => repository.probeServer(),
      ).thenAnswer((_) async => ServerProbeResult.untrustedCertificate);

      await cubit.waitForCertificate(
        state: _stateAfterServerStarted(isCertificateVerified: true),
      );

      expect(cubit.state.isCertificateVerified, isFalse);
      expect(
        (cubit.state as ServerInstallationNotFinished).isWaitingForCertificate,
        isTrue,
      );
    },
  );

  group('a certificate that never arrives', () {
    ServerInstallationNotFinished current() =>
        cubit.state as ServerInstallationNotFinished;

    // The count lives in the state, so each probe has to be handed the state
    // the previous one produced, exactly as runDelayed does in the real loop.
    Future<void> waitOut(
      final int attempts, {
      final ServerProbeResult probeResult =
          ServerProbeResult.untrustedCertificate,
    }) async {
      when(() => repository.probeServer()).thenAnswer((_) async => probeResult);

      ServerInstallationNotFinished state = _stateAfterServerStarted();
      for (int i = 0; i < attempts; i++) {
        await cubit.waitForCertificate(state: state);
        state = current();
      }
    }

    bool stalled() => current().isCertificateStalled;

    test('keeps quiet while the wait is still plausible', () async {
      await waitOut(
        ServerInstallationCubit.certificateAttemptsBeforePrompt - 1,
      );

      expect(stalled(), isFalse);
    });

    test('eventually tells the user something is wrong', () async {
      await waitOut(ServerInstallationCubit.certificateAttemptsBeforePrompt);

      expect(stalled(), isTrue);
    });

    test('unreachable probes do not count as certificate attempts', () async {
      await waitOut(
        ServerInstallationCubit.certificateAttemptsBeforePrompt + 3,
        probeResult: ServerProbeResult.unreachable,
      );

      expect(current().certificateAttempts, 0);
      expect(stalled(), isFalse);
    });

    test('an unreachable probe hides a stalled certificate warning', () async {
      await waitOut(ServerInstallationCubit.certificateAttemptsBeforePrompt);
      when(
        () => repository.probeServer(),
      ).thenAnswer((_) async => ServerProbeResult.unreachable);

      await cubit.waitForCertificate(state: current());

      expect(
        current().certificateAttempts,
        ServerInstallationCubit.certificateAttemptsBeforePrompt,
      );
      expect(stalled(), isFalse);
    });

    test('keeps probing after it has given up quietly', () async {
      await waitOut(
        ServerInstallationCubit.certificateAttemptsBeforePrompt + 3,
      );

      expect(stalled(), isTrue);
      verify(
        () => repository.probeServer(),
      ).called(ServerInstallationCubit.certificateAttemptsBeforePrompt + 3);
    });

    test('a certificate that does arrive clears the count', () async {
      await waitOut(ServerInstallationCubit.certificateAttemptsBeforePrompt);
      when(
        () => repository.probeServer(),
      ).thenAnswer((_) async => ServerProbeResult.reachable);

      await cubit.waitForCertificate(state: current());

      expect(current().certificateAttempts, 0);
      expect(stalled(), isFalse);
    });
  });

  test('a rebooted server resumes at the final checks', () async {
    when(() => repository.load()).thenAnswer(
      (_) async => _stateAfterServerStarted(
        isCertificateVerified: true,
      ).copyWith(isServerRebooted: () => true),
    );
    when(() => repository.isHttpServerWorking()).thenAnswer((_) async => false);

    await cubit.load();

    verify(() => repository.isHttpServerWorking()).called(1);
    verifyNever(() => repository.probeServer());
    verifyNever(() => repository.restart());
  });

  test('a persisted certificate flag is re-probed, never trusted', () async {
    // An install interrupted under the old two-reboot semantics can have this
    // flag set without the certificate ever having been verified.
    when(() => repository.load()).thenAnswer(
      (_) async => _stateAfterServerStarted(isCertificateVerified: true),
    );
    when(
      () => repository.probeServer(),
    ).thenAnswer((_) async => ServerProbeResult.untrustedCertificate);

    await cubit.load();

    verify(() => repository.probeServer()).called(1);
    verifyNever(() => repository.restart());
  });
}
