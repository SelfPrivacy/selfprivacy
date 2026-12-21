import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/json/dns_records.dart';
import 'package:sp_vcr/sp_vcr.dart';

import '../../../conformance/dns_providers/dns_provider_contract.dart';
import '../../../helpers/dns/dns_test_session.dart';
import '../../../helpers/dns/dns_wire_fixtures.dart';
import '../../../helpers/dns/scripted_dns_transport.dart';
import '../../../helpers/fixtures/json_fixture.dart';

void main() {
  for (final scenario in [
    (name: 'success', failScenario: false, unsupported: false),
    (
      name: 'scenario and anonymization fail',
      failScenario: true,
      unsupported: true,
    ),
    (name: 'only anonymization fails', failScenario: false, unsupported: true),
  ]) {
    test('recording finalizes after cleanup: ${scenario.name}', () async {
      final directory = await Directory.systemTemp.createTemp(
        'dns_record_finalize_',
      );
      addTearDown(() => directory.delete(recursive: true));
      var created = false;
      final transport = ScriptedDnsTransport((final request) async {
        if (request.uri.path.endsWith('/verify')) {
          return DnsReply({
            'success': true,
            'result': {'status': 'active'},
            if (scenario.unsupported)
              'unrecognized': 'private-response-sentinel',
          });
        }
        if (request.uri.path.endsWith('/zones')) {
          final zones = loadJsonFixture('dns_providers/cloudflare/zones.json');
          ((zones['result'] as List).single as Map)['name'] = 'example.org';
          return DnsReply(zones);
        }
        if (request.method == 'GET') {
          return DnsReply(
            aWireListing(
              DnsProviderType.cloudflare,
              created ? [aWireRecord(DnsProviderType.cloudflare)] : [],
            ),
          );
        }
        if (request.method == 'DELETE') {
          created = false;
          return const DnsReply({
            'success': true,
            'result': {'id': 'record-1'},
          });
        }
        created = true;
        return DnsReply({
          'success': true,
          'result': aWireRecord(DnsProviderType.cloudflare),
        });
      });
      Object? failure;
      try {
        await withDnsTestSession(
          providerType: DnsProviderType.cloudflare,
          environment: {
            'VCR_MODE': 'record',
            'CLOUDFLARE_API_TOKEN': 'credential-sentinel',
            'CLOUDFLARE_TEST_DOMAIN': 'example.org',
          },
          cassetteDirectory: directory.path,
          liveClientFactory: transport.call,
          run: (final session) async {
            final result = await session.provider.setDnsRecord(
              const DnsRecord(
                name: 'api.sp-vcr',
                type: 'A',
                content: '192.0.2.10',
              ),
              session.domain,
            );
            expect(result.success, isTrue);
            if (scenario.failScenario) {
              throw StateError('private-scenario-sentinel');
            }
          },
        );
      } catch (error) {
        failure = error;
      }
      expect(created, isFalse);
      final raw = File('${directory.path}/installer_lifecycle.json');
      final published = File(
        '${directory.path}/installer_lifecycle.anonymized.json',
      );
      expect(raw.existsSync(), isTrue);
      if (scenario.unsupported) {
        expect(failure, isA<DnsSessionFailure>());
        final details = failure! as DnsSessionFailure;
        expect(details.cleanupError, isNull);
        expect(details.anonymizationError, isA<FormatException>());
        expect(
          details.scenarioError,
          scenario.failScenario ? isA<StateError>() : isNull,
        );
        expect(details.toString(), isNot(contains('private-')));
        expect(published.existsSync(), isFalse);
        expect(await raw.readAsString(), contains('private-response-sentinel'));
      } else {
        expect(failure, isNull);
        expect(published.existsSync(), isTrue);
        final copy =
            jsonDecode(await published.readAsString()) as Map<String, dynamic>;
        final entries = copy['interactions'] as List;
        final last = entries.last as Map<String, dynamic>;
        expect((last['request'] as Map)['method'], 'GET');
        final body =
            jsonDecode((last['response'] as Map)['body'] as String) as Map;
        expect(body['result'], isEmpty);
        expect(
          await published.readAsString(),
          isNot(contains('credential-sentinel')),
        );
      }
    });
  }
  for (final networkFailure in [true, false]) {
    test(
      'credential failure reports a safe cause: network=$networkFailure',
      () async {
        final transport = ScriptedDnsTransport((final request) async {
          if (networkFailure) {
            throw DioException.connectionError(
              requestOptions: request,
              reason: 'credential-secret-sentinel',
            );
          }
          return const DnsReply({
            'message': 'response-secret-sentinel',
          }, status: 403);
        });
        try {
          await withDnsTestSession(
            providerType: DnsProviderType.digitalOcean,
            environment: {
              'VCR_MODE': 'bypass',
              'DIGITAL_OCEAN_API_TOKEN': 'token-secret-sentinel',
              'DIGITAL_OCEAN_TEST_DOMAIN': 'example.org',
            },
            liveClientFactory: transport.call,
            run: (_) async =>
                fail('Credential failure must stop the lifecycle.'),
          );
          fail('Credential failure must fail the session.');
        } on DnsSessionFailure catch (error) {
          final diagnostic = error.toString();
          expect(diagnostic, contains('credentials'));
          expect(
            diagnostic,
            contains(networkFailure ? 'connectionError' : 'HTTP 403'),
          );
          expect(diagnostic, isNot(contains('secret-sentinel')));
        }
        expect(transport.requests.map((final request) => request.uri.path), [
          '/v2/domains',
        ]);
        expect(
          transport.requests.map((final request) => request.method),
          everyElement('GET'),
        );
      },
    );
  }
  test(
    'invalid requested recording fails instead of registering a skipped success',
    () {
      for (final mode in ['auto', 'record']) {
        expect(
          () => registerDnsProviderContract(
            DnsProviderType.cloudflare,
            environment: {'VCR_MODE': mode},
          ),
          throwsArgumentError,
        );
      }
    },
  );
  test(
    'scenario and cleanup failures are preserved without leaking diagnostic secrets',
    () async {
      var created = false;
      final transport = ScriptedDnsTransport((final request) async {
        if (request.uri.path.endsWith('/verify')) {
          return const DnsReply({
            'success': true,
            'result': {'status': 'active'},
          });
        }
        if (request.uri.path.endsWith('/zones')) {
          final zones = loadJsonFixture('dns_providers/cloudflare/zones.json');
          ((zones['result'] as List).single as Map)['name'] = 'example.org';
          return DnsReply(zones);
        }
        if (request.method == 'GET') {
          return DnsReply(
            aWireListing(
              DnsProviderType.cloudflare,
              created ? [aWireRecord(DnsProviderType.cloudflare)] : [],
            ),
          );
        }
        if (request.method == 'DELETE') {
          return const DnsReply({}, status: 503);
        }
        created = true;
        return DnsReply({
          'success': true,
          'result': aWireRecord(DnsProviderType.cloudflare),
        });
      });
      try {
        await withDnsTestSession(
          providerType: DnsProviderType.cloudflare,
          environment: {
            'VCR_MODE': 'bypass',
            'CLOUDFLARE_API_TOKEN': 'credential-sentinel',
            'CLOUDFLARE_TEST_DOMAIN': 'example.org',
          },
          liveClientFactory: transport.call,
          run: (final session) async {
            final result = await session.provider.setDnsRecord(
              const DnsRecord(
                type: 'A',
                name: 'api.sp-vcr',
                content: '192.0.2.10',
              ),
              session.domain,
            );
            expect(result.success, isTrue);
            throw StateError('diagnostic-secret-sentinel');
          },
        );
        fail('The session must report both failures.');
      } on DnsSessionFailure catch (error) {
        expect(error.scenarioError, isA<StateError>());
        expect(error.cleanupError, isNotNull);
        expect(error.toString(), isNot(contains('credential-sentinel')));
        expect(error.toString(), isNot(contains('diagnostic-secret-sentinel')));
      }
      final lock = await DnsZoneLock.acquire('example.org');
      await lock.close();
    },
  );
  test('offline configuration ignores live credentials and domains', () {
    final config = DnsTestConfig.fromEnvironment(DnsProviderType.cloudflare, {
      'CLOUDFLARE_API_TOKEN': 'must-not-be-used',
      'CLOUDFLARE_TEST_DOMAIN': 'production.example',
    });
    expect(config.mode, Mode.replay);
    expect(config.zoneName, 'example.org');
    expect(config.token, isNot('must-not-be-used'));
  });

  test('record mode needs credentials and a named zone but no extra flag', () {
    expect(
      () => DnsTestConfig.fromEnvironment(DnsProviderType.cloudflare, {
        'VCR_MODE': 'record',
      }),
      throwsArgumentError,
    );
    expect(
      () => DnsTestConfig.fromEnvironment(DnsProviderType.cloudflare, {
        'VCR_MODE': 'record',
        'CLOUDFLARE_API_TOKEN': 'secret',
      }),
      throwsArgumentError,
    );
    final config = DnsTestConfig.fromEnvironment(DnsProviderType.cloudflare, {
      'VCR_MODE': 'record',
      'CLOUDFLARE_API_TOKEN': 'secret',
      'CLOUDFLARE_TEST_DOMAIN': 'example.org',
    });
    expect(config.mode, Mode.record);
    expect(config.zoneName, 'example.org');
  });

  test('automatic mode cannot turn a missing recording into a live write', () {
    expect(
      () => DnsTestConfig.fromEnvironment(DnsProviderType.porkbun, {
        'VCR_MODE': 'auto',
      }),
      throwsArgumentError,
    );
  });

  test('a failed session releases its same-zone lock', () async {
    final first = await DnsZoneLock.acquire('example.org');
    await expectLater(DnsZoneLock.acquire('example.org'), throwsStateError);
    await first.close();
    final next = await DnsZoneLock.acquire('example.org');
    await next.close();
  });

  test(
    'the operating system lock also blocks another Dart process',
    () async {
      final lock = await DnsZoneLock.acquire('example.org');
      try {
        final configFile = File('.dart_tool/package_config.json').absolute;
        final packages =
            (jsonDecode(await configFile.readAsString())
                    as Map<String, dynamic>)['packages']
                as List<dynamic>;
        final flutter = packages.cast<Map<String, dynamic>>().singleWhere(
          (final package) => package['name'] == 'flutter',
        );
        final root = Directory.fromUri(
          configFile.uri.resolve(flutter['rootUri'] as String),
        ).uri;
        final dart = root
            .resolve(
              '../../bin/cache/dart-sdk/bin/${Platform.isWindows ? "dart.exe" : "dart"}',
            )
            .toFilePath();
        final result = await Process.run(
          dart,
          ['test/helpers/dns/zone_lock_probe.dart', lock.path],
          environment: {'PATH': '/nonexistent'},
          includeParentEnvironment: false,
        );
        expect(result.exitCode, 23, reason: result.stderr.toString());
      } finally {
        await lock.close();
      }
    },
    timeout: const Timeout(Duration(minutes: 1)),
  );
}
