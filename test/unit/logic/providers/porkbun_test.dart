import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/dns_providers/porkbun/porkbun_api.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/json/dns_providers/porkbun/porkbun_dns_info.dart';

import '../../../helpers/dns/dns_adapter_contract.dart';
import '../../../helpers/dns/dns_wire_fixtures.dart';
import '../../../helpers/dns/scripted_dns_transport.dart';
import '../../../helpers/fixtures/json_fixture.dart';

void main() {
  group(
    'adapter contract',
    () => registerDnsAdapterTests(DnsProviderType.porkbun),
  );

  group('request pacing', () {
    setUp(() => getIt.registerSingleton<ConsoleModel>(ConsoleModel()));
    tearDown(getIt.reset);

    test('API instances and direct clients share a two-second limit', () async {
      final starts = <Duration>[];
      final elapsed = Stopwatch()..start();
      final transport = ScriptedDnsTransport((final request) async {
        starts.add(elapsed.elapsed);
        if (request.method == 'GET') {
          return DnsReply(
            loadJsonFixture('dns_providers/porkbun/test_domains.json'),
          );
        }
        return request.uri.path.contains('/dns/delete/')
            ? const DnsReply({'status': 'SUCCESS'})
            : const DnsReply({'status': 'SUCCESS', 'id': '1'});
      });
      final first = PorkbunApi(
        token: 'token',
        tokenId: 'id',
        clientFactory: transport.call,
      );
      final second = PorkbunApi(
        token: 'other-token',
        tokenId: 'other-id',
        clientFactory: PorkbunApi.rateLimitedClientFactory(transport.call),
      );
      final direct = PorkbunApi.rateLimitedClientFactory(transport.call)(
        BaseOptions(baseUrl: 'https://api.porkbun.com/api/json/v3'),
      );
      addTearDown(() => direct.close(force: true));
      final record = PorkbunDnsRecord.fromJson(
        aWireRecord(DnsProviderType.porkbun),
      );

      await Future.wait([
        first.getDomains(),
        second.createMultipleDnsRecords(
          domainName: 'example.org',
          records: [record],
        ),
        first.removeRecords(domainName: 'example.org', records: [record]),
        direct.get<dynamic>('/domain/listAll'),
      ]);

      expect(starts, hasLength(4));
      for (var i = 1; i < starts.length; i++) {
        expect(
          starts[i] - starts[i - 1],
          greaterThanOrEqualTo(const Duration(milliseconds: 1900)),
        );
      }
    });

    test(
      'a failed write is not retried and does not block the next read',
      () async {
        final transport = ScriptedDnsTransport(
          (final request) async => request.method == 'GET'
              ? DnsReply(
                  loadJsonFixture('dns_providers/porkbun/test_domains.json'),
                )
              : const DnsReply({}, status: 503),
        );
        final api = PorkbunApi(
          token: 'token',
          tokenId: 'id',
          clientFactory: transport.call,
        );
        final record = PorkbunDnsRecord.fromJson(
          aWireRecord(DnsProviderType.porkbun),
        );
        final failure = expectLater(
          api.createMultipleDnsRecords(
            domainName: 'example.org',
            records: [record],
          ),
          throwsA(isA<DioException>()),
        );
        final read = api.getDomains();
        await failure;
        expect((await read).success, isTrue);
        expect(transport.requests.map((final r) => r.method), ['POST', 'GET']);
      },
    );
  });
}
