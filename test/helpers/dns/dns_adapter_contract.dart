import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/json/dns_records.dart';
import 'package:selfprivacy/logic/providers/dns_providers/dns_provider.dart';
import 'package:selfprivacy/logic/providers/dns_providers/dns_provider_factory.dart';
import 'package:selfprivacy/logic/providers/provider_settings.dart';

import '../fixtures/credential_fixtures.dart';
import '../fixtures/json_fixture.dart';
import 'dns_wire_fixtures.dart';
import 'scripted_dns_transport.dart';

void registerDnsAdapterTests(final DnsProviderType type) {
  late DnsProvider provider;
  late ScriptedDnsTransport transport;
  final domain = ServerDomain(domainName: 'example.org', provider: type);
  var records = <Map<String, dynamic>>[];
  var readStatus = 200;
  var writeStatus = 200;
  var malformedRead = false;
  var failDomains = false;
  var failDelete = false;
  var paginateRecords = false;
  var paginateDomains = false;
  var failSecondPage = false;
  List<String>? desecPageLinks;
  String? domainErrorCode;

  setUp(() {
    getIt.registerSingleton<ConsoleModel>(ConsoleModel());
    records = [aWireRecord(type), aWireRecord(type, owner: 'unrelated', id: 2)];
    readStatus = 200;
    writeStatus = 200;
    malformedRead = false;
    failDomains = false;
    failDelete = false;
    paginateRecords = false;
    paginateDomains = false;
    failSecondPage = false;
    desecPageLinks = null;
    domainErrorCode = null;
    transport = ScriptedDnsTransport((final request) async {
      final page =
          int.tryParse(request.uri.queryParameters['page'] ?? '') ??
          (request.uri.queryParameters['cursor'] == 'page-2' ? 2 : 1);
      if (failSecondPage && page == 2) {
        return const DnsReply({}, status: 503);
      }
      if (request.uri.path.endsWith('/zones')) {
        if (failDomains) {
          throw DioException.connectionError(
            requestOptions: request,
            reason: 'synthetic outage',
          );
        }
        final zones = loadJsonFixture('dns_providers/cloudflare/zones.json');
        ((zones['result'] as List).single as Map)['name'] = 'example.org';
        if (paginateDomains) {
          ((zones['result'] as List).single as Map)['name'] = page == 1
              ? 'example.org'
              : 'second.example';
          zones['result_info'] = {'page': page, 'total_pages': 2};
        }
        return DnsReply(zones);
      }
      if (failDomains) {
        throw DioException.connectionError(
          requestOptions: request,
          reason: 'synthetic outage',
        );
      }
      if (request.method == 'GET') {
        if (domainErrorCode != null) {
          return DnsReply({
            'status': 'ERROR',
            'code': domainErrorCode,
          }, status: 400);
        }
        if (paginateDomains && type == DnsProviderType.porkbun) {
          final body = loadJsonFixture(
            'dns_providers/porkbun/test_domains.json',
          );
          final base = (body['domains'] as List).single as Map<String, dynamic>;
          final first = request.uri.queryParameters['start'] == '0';
          body['domains'] = first
              ? List.generate(
                  1000,
                  (final i) => {...base, 'domain': 'zone$i.example'},
                )
              : [
                  {...base, 'domain': 'last.example'},
                ];
          body['count'] = first ? 1000 : 1;
          return DnsReply(body);
        }
        if (paginateDomains &&
            type == DnsProviderType.digitalOcean &&
            request.uri.path.endsWith('/domains')) {
          final data = loadJsonFixture(
            'dns_providers/digital_ocean/test_domains.json',
          );
          ((data['domains'] as List).single as Map)['name'] = page == 1
              ? 'example.org'
              : 'second.example';
          data['links'] = page == 1
              ? {
                  'pages': {
                    'next': 'https://api.digitalocean.com/v2/domains?page=2',
                  },
                }
              : {};
          data['meta'] = {'total': 2};
          return DnsReply(data);
        }
        if (paginateRecords) {
          final data = aWireListing(type, [
            aWireRecord(
              type,
              owner: page == 1 ? 'api.sp-vcr' : 'cloud.sp-vcr',
              id: page,
            ),
          ]);
          switch (type) {
            case DnsProviderType.cloudflare:
              (data as Map)['result_info'] = {'page': page, 'total_pages': 2};
            case DnsProviderType.digitalOcean:
              (data as Map)['links'] = page == 1
                  ? {
                      'pages': {
                        'next':
                            'https://api.digitalocean.com/v2/domains/example.org/records?page=2',
                      },
                    }
                  : {};
              data['meta'] = {'total': 2};
            case DnsProviderType.desec:
              const nextPageHeader =
                  '<https://desec.io/api/v1/domains/example.org/rrsets/?cursor=>; rel="first", '
                  '<https://desec.io/api/v1/domains/example.org/rrsets/?cursor=page-2>; '
                  'title="Page, two"; type="application/json"; rel="prev next"';
              return DnsReply(
                data,
                headers: page == 1
                    ? {
                        'link': desecPageLinks ?? [nextPageHeader],
                      }
                    : {},
              );
            case DnsProviderType.porkbun:
            case DnsProviderType.unknown:
              throw StateError('Unexpected paginated fixture.');
          }
          return DnsReply(data);
        }
        return DnsReply(
          malformedRead ? {'unexpected': true} : aWireListing(type, records),
          status: readStatus,
        );
      }
      final deleting =
          request.method == 'DELETE' ||
          request.uri.path.contains('/dns/delete/') ||
          (request.method == 'PUT' &&
              request.data is List &&
              ((request.data as List).first as Map)['records'] is List &&
              (((request.data as List).first as Map)['records'] as List)
                  .isEmpty);
      return DnsReply(
        type == DnsProviderType.desec
            ? <Object>[]
            : {'success': true, 'status': 'SUCCESS'},
        status: deleting && failDelete ? 503 : writeStatus,
      );
    });
    provider = DnsProviderFactory.createDnsProviderInterface(
      DnsProviderSettings(
        provider: type,
        token: 'synthetic-token',
        tokenId: 'synthetic-key-id',
        isAuthorized: true,
      ),
      clientFactory: transport.call,
    );
  });

  tearDown(getIt.reset);

  test('invalid credentials are not accepted', () async {
    readStatus = 401;
    final result = await provider.tryInitApiByToken(
      aDnsProviderCredential(
        provider: type,
        token: 'invalid',
        tokenId: 'invalid-id',
      ),
    );
    expect(result.data, isFalse);
  });

  test('credential transport failures are returned as unavailable', () async {
    failDomains = true;
    final result = await provider.tryInitApiByToken(
      aDnsProviderCredential(provider: type, token: 'synthetic', tokenId: 'id'),
    );
    expect(result.success, isFalse);
  });

  if (type == DnsProviderType.porkbun) {
    test('relative desired names do not alias a shorter listed FQDN', () async {
      records = [
        aWireRecord(
          type,
          owner: 'sp-vcr',
          recordType: 'CNAME',
          content: 'target.example.org',
        ),
      ];
      final result = await provider.createDomainRecords(
        records: const [
          DnsRecord(
            type: 'A',
            name: 'sp-vcr.example.org',
            content: '192.0.2.10',
          ),
        ],
        domain: domain,
      );
      expect(result.success, isTrue);
      expect(
        transport.requests.where(
          (final request) => request.uri.path.contains('/dns/delete/'),
        ),
        isEmpty,
      );
    });
    test('domain discovery continues after a full 1000-domain page', () async {
      paginateDomains = true;
      final result = await provider.domainList();
      expect(result.success, isTrue);
      expect(result.data, hasLength(1001));
      expect(result.data.last.domainName, 'last.example');
      expect(
        transport.requests.map((final r) => r.uri.queryParameters['start']),
        ['0', '1000'],
      );
    });
    for (final code in ['DOMAIN_IS_NOT_OPTED_IN', 'API_ACCESS_DISABLED']) {
      test(
        'domain API opt-in error $code uses the actionable feedback key',
        () async {
          domainErrorCode = code;
          final result = await provider.validateDomainAccess(domain.domainName);
          expect(result.success, isFalse);
          expect(result.message, 'initializing.porkbun_domain_not_opted_in');
        },
      );
    }
    for (final recordType in ['CNAME', 'ALIAS']) {
      test('A creation replaces only the matching $recordType owner', () async {
        records = [
          aWireRecord(
            type,
            recordType: recordType,
            content: 'target.example.org',
          ),
          aWireRecord(type, owner: 'unrelated', id: 2),
        ];
        final result = await provider.createDomainRecords(
          records: const [
            DnsRecord(type: 'A', name: 'api.sp-vcr', content: '192.0.2.10'),
          ],
          domain: domain,
        );
        expect(result.success, isTrue);
        final writes = transport.requests
            .where((final r) => r.method == 'POST')
            .toList();
        expect(writes, hasLength(2));
        expect(writes.first.uri.path, '/api/json/v3/dns/delete/example.org/1');
        expect(writes.last.uri.path, '/api/json/v3/dns/create/example.org');
      });
    }
  }

  if (type == DnsProviderType.cloudflare || type == DnsProviderType.desec) {
    test(
      'TXT read-back joins presentation chunks without losing literal quotes',
      () async {
        final record = aWireRecord(type, recordType: 'TXT');
        if (type == DnsProviderType.desec) {
          record['records'] = [r'"one\"" "two"'];
        } else {
          record['content'] = r'"one\"" "two"';
        }
        records = [record];
        final result = await provider.getDnsRecords(domain: domain);
        expect(result.data.single.content, 'one"two');
      },
    );
    test('TXT creation quotes and escapes the domain value', () async {
      await provider.setDnsRecord(
        const DnsRecord(type: 'TXT', name: 'sp-vcr', content: 'say "yes"'),
        domain,
      );
      final body = transport.requests.last.data;
      expect(
        type == DnsProviderType.desec
            ? (((body as List).single as Map)['records'] as List).single
            : (body as Map)['content'],
        r'"say \"yes\""',
      );
    });
  }

  if (type == DnsProviderType.digitalOcean) {
    for (final entry in [
      (content: 'example.org', wire: 'example.org.'),
      (content: 'mail.example.org.', wire: 'mail.example.org.'),
    ]) {
      test('MX target ${entry.content} stays an absolute hostname', () async {
        final result = await provider.setDnsRecord(
          DnsRecord(type: 'MX', name: 'sp-vcr', content: entry.content),
          domain,
        );
        expect(result.success, isTrue);
        expect((transport.requests.last.data as Map)['data'], entry.wire);
      });
    }
  }

  if (type == DnsProviderType.desec) {
    test('pagination reads separate Link fields and relative targets', () async {
      paginateRecords = true;
      desecPageLinks = [
        '<https://desec.io/api/v1/domains/example.org/rrsets/?cursor=>; rel=first',
        '<?cursor=page-2>; type="application/json"; rel=next',
      ];
      final result = await provider.getDnsRecords(domain: domain);
      expect(result.success, isTrue);
      expect(result.data.map((final record) => record.name), [
        'api.sp-vcr',
        'cloud.sp-vcr',
      ]);
      expect(transport.requests.last.uri.queryParameters['cursor'], 'page-2');
    });

    test(
      'a foreign next-page link fails before forwarding credentials',
      () async {
        paginateRecords = true;
        desecPageLinks = ['<https://foreign.example/?cursor=page-2>; rel=next'];
        final result = await provider.getDnsRecords(domain: domain);
        expect(result.success, isFalse);
        expect(result.data, isEmpty);
        expect(transport.requests, hasLength(1));
        expect(transport.requests.single.uri.host, 'desec.io');
      },
    );
  }

  if (type != DnsProviderType.porkbun) {
    test('record reads include records after the first page', () async {
      paginateRecords = true;
      final result = await provider.getDnsRecords(domain: domain);
      expect(result.success, isTrue);
      expect(result.data.map((final r) => r.name), [
        'api.sp-vcr',
        'cloud.sp-vcr',
      ]);
    });

    test(
      'failure on a later record page discards the incomplete listing',
      () async {
        paginateRecords = true;
        failSecondPage = true;
        final result = await provider.getDnsRecords(domain: domain);
        expect(result.success, isFalse);
        expect(result.data, isEmpty);
      },
    );
  }

  if (type == DnsProviderType.cloudflare ||
      type == DnsProviderType.digitalOcean) {
    test('domain discovery includes later pages', () async {
      paginateDomains = true;
      final result = await provider.domainList();
      expect(result.success, isTrue);
      expect(result.data.map((final d) => d.domainName), [
        'example.org',
        'second.example',
      ]);
    });
  }

  test('reading records preserves nested owner names', () async {
    final result = await provider.getDnsRecords(domain: domain);
    expect(result.success, isTrue);
    expect(result.data.map((final r) => r.name), ['api.sp-vcr', 'unrelated']);
  });

  test('MX records retain their priority on reads', () async {
    records = [
      aWireRecord(type, recordType: 'MX', content: 'mail.sp-vcr.example.org'),
    ];
    final result = await provider.getDnsRecords(domain: domain);
    expect(result.success, isTrue);
    expect(result.data.single.priority, 20);
    expect(result.data.single.content, 'mail.sp-vcr.example.org');
  });

  test('creating MX records sends the requested owner and priority', () async {
    final result = await provider.createDomainRecords(
      records: const [
        DnsRecord(
          type: 'MX',
          name: 'sp-vcr',
          content: 'mail.sp-vcr.example.org',
          priority: 20,
        ),
      ],
      domain: domain,
    );
    expect(result.success, isTrue);
    final request = transport.requests.last;
    final payload = type == DnsProviderType.desec
        ? (request.data as List).single as Map
        : request.data as Map;
    switch (type) {
      case DnsProviderType.desec:
        expect(payload['subname'], 'sp-vcr');
        expect(payload['records'], ['20 mail.sp-vcr.example.org.']);
      case DnsProviderType.porkbun:
        expect(payload['name'], 'sp-vcr');
        expect(payload['prio'], '20');
      case DnsProviderType.cloudflare:
        expect(payload['name'], 'sp-vcr.example.org');
        expect(payload['priority'], 20);
      case DnsProviderType.digitalOcean:
        expect(payload['name'], 'sp-vcr');
        expect(payload['priority'], 20);
        expect(payload['data'], 'mail.sp-vcr.example.org.');
      case DnsProviderType.unknown:
        fail('Unknown provider.');
    }
  });

  test(
    'removal targets existing matching records and preserves unrelated records',
    () async {
      final result = await provider.removeDomainRecords(
        records: const [
          DnsRecord(type: 'A', name: 'api.sp-vcr', content: '192.0.2.10'),
        ],
        domain: domain,
      );
      expect(result.success, isTrue);
      final writes = transport.requests
          .where((final r) => r.method != 'GET')
          .toList();
      expect(writes, hasLength(1));
      if (type == DnsProviderType.desec) {
        expect(
          ((writes.single.data as List).single as Map)['subname'],
          'api.sp-vcr',
        );
        expect(
          ((writes.single.data as List).single as Map)['records'],
          isEmpty,
        );
      } else {
        expect(
          writes.single.uri.pathSegments.last,
          type == DnsProviderType.cloudflare ? 'record-1' : '1',
        );
      }
    },
  );

  test(
    'update deletes the current provider ID before creating a replacement',
    () async {
      final result = await provider.updateDnsRecords(
        newRecords: const [
          DnsRecord(type: 'A', name: 'api.sp-vcr', content: '192.0.2.20'),
        ],
        oldRecords: const [
          DnsRecord(type: 'A', name: 'api.sp-vcr', content: '192.0.2.10'),
        ],
        domain: domain,
      );
      expect(result.success, isTrue);
      final writes = transport.requests
          .where((final r) => r.method != 'GET')
          .toList();
      expect(writes, hasLength(2));
      if (type != DnsProviderType.desec) {
        expect(
          writes.first.uri.pathSegments.last,
          type == DnsProviderType.cloudflare ? 'record-1' : '1',
        );
      }
    },
  );

  test('a failed delete prevents creating update replacements', () async {
    failDelete = true;
    final pending = provider.updateDnsRecords(
      newRecords: const [
        DnsRecord(type: 'A', name: 'api.sp-vcr', content: '192.0.2.20'),
      ],
      oldRecords: const [
        DnsRecord(type: 'A', name: 'api.sp-vcr', content: '192.0.2.10'),
      ],
      domain: domain,
    );
    if (type == DnsProviderType.porkbun) {
      await expectLater(pending, throwsA(isA<DioException>()));
    } else {
      expect((await pending).success, isFalse);
    }
    expect(
      transport.requests.where(
        (final r) => r.method == 'POST' && !r.uri.path.contains('/dns/delete/'),
      ),
      isEmpty,
    );
    expect(
      transport.requests.where(
        (final r) =>
            r.method == 'PUT' &&
            (((r.data as List).first as Map)['records'] as List).isNotEmpty,
      ),
      isEmpty,
    );
  });

  for (final status in [403, 429, 503]) {
    test(
      'record reads report HTTP $status as failure, not an empty zone',
      () async {
        readStatus = status;
        final result = await provider.getDnsRecords(domain: domain);
        expect(result.success, isFalse);
        expect(result.data, isEmpty);
      },
    );
  }

  test(
    'malformed record payload is not reported as a successful read',
    () async {
      malformedRead = true;
      final result = await provider.getDnsRecords(domain: domain);
      expect(result.success, isFalse);
      expect(result.data, isEmpty);
    },
  );

  test(
    'domain discovery reports transport failure without uninitialized response access',
    () async {
      failDomains = true;
      final result = await provider.domainList();
      expect(result.success, isFalse);
      expect(result.data, isEmpty);
    },
  );

  test(
    'record creation preserves its existing provider failure contract',
    () async {
      writeStatus = 503;
      final pending = provider.createDomainRecords(
        records: const [
          DnsRecord(type: 'TXT', name: 'sp-vcr', content: 'test'),
        ],
        domain: domain,
      );
      if (type == DnsProviderType.desec) {
        expect((await pending).success, isFalse);
      } else {
        await expectLater(pending, throwsA(isA<DioException>()));
      }
    },
  );
}
