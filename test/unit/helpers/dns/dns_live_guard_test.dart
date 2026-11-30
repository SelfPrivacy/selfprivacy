import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';

import '../../../helpers/dns/dns_live_guard.dart';
import '../../../helpers/dns/dns_record_scope.dart';
import '../../../helpers/dns/dns_wire_fixtures.dart';
import '../../../helpers/dns/scripted_dns_transport.dart';
import '../../../helpers/fixtures/json_fixture.dart';

const _cases = [
  (
    type: DnsProviderType.cloudflare,
    base: 'https://api.cloudflare.com/client/v4',
    records: '/zones/zone-second/dns_records',
  ),
  (
    type: DnsProviderType.digitalOcean,
    base: 'https://api.digitalocean.com/v2',
    records: '/domains/example.org/records',
  ),
  (
    type: DnsProviderType.desec,
    base: 'https://desec.io/api/v1/domains',
    records: '/example.org/rrsets/',
  ),
  (
    type: DnsProviderType.porkbun,
    base: 'https://api.porkbun.com/api/json/v3',
    records: '/dns/retrieve/example.org',
  ),
];

void main() {
  test('network dispatch waits for the session pacing gate', () async {
    final allow = Completer<void>();
    final entered = Completer<void>();
    final transport = ScriptedDnsTransport(
      (_) async => const DnsReply({'credentialsValid': true}),
    );
    final guard = DnsLiveGuard(
      providerType: DnsProviderType.porkbun,
      scope: DnsRecordScope(zoneName: 'example.org'),
      beforeDispatch: () {
        entered.complete();
        return allow.future;
      },
    );
    final client = guard.wrap(transport.call)(
      BaseOptions(baseUrl: 'https://api.porkbun.com/api/json/v3'),
    );
    final response = client.get<dynamic>('/ping');
    await entered.future;
    expect(transport.requests, isEmpty);
    allow.complete();
    await response;
    expect(transport.requests, hasLength(1));
    client.close();
  });
  for (final entry in _cases) {
    group(entry.type.name, () {
      late DnsLiveGuard guard;
      late ScriptedDnsTransport transport;
      late Dio client;
      var listing = <Map<String, dynamic>>[];
      var rejectDelete = false;
      var readStatus = 200;
      var missingIdentity = false;
      var rejectAuthCreation = false;
      var paginate = false;
      var inconsistentCounts = false;
      var applyAuthBeforeFailure = false;
      var rejectOnlyFirstDelete = false;

      setUp(() async {
        listing = [];
        rejectDelete = false;
        readStatus = 200;
        missingIdentity = false;
        rejectAuthCreation = false;
        paginate = false;
        inconsistentCounts = false;
        applyAuthBeforeFailure = false;
        rejectOnlyFirstDelete = false;
        guard = DnsLiveGuard(
          providerType: entry.type,
          scope: DnsRecordScope(zoneName: 'example.org'),
        );
        transport = ScriptedDnsTransport((final request) async {
          if (request.uri.path.endsWith('/zones')) {
            final zones = loadJsonFixture(
              'dns_providers/cloudflare/zones.json',
            );
            ((zones['result'] as List).single as Map)['name'] = 'example.org';
            return DnsReply(zones);
          }
          if (request.method == 'GET' && paginate) {
            final second =
                request.uri.queryParameters['page'] == '2' ||
                request.uri.queryParameters['cursor'] == 'second';
            final data = aWireListing(
              entry.type,
              second ? [aWireRecord(entry.type, owner: 'leftover.sp-vcr')] : [],
            );
            switch (entry.type) {
              case DnsProviderType.cloudflare:
                (data as Map)['result_info'] = {
                  'page': second ? 2 : 1,
                  'total_pages': 2,
                  'count': second ? 1 : 0,
                  'total_count': 1,
                };
              case DnsProviderType.digitalOcean:
                (data as Map)['links'] = second
                    ? {}
                    : {
                        'pages': {
                          'next':
                              'https://api.digitalocean.com/v2/domains/example.org/records?page=2',
                        },
                      };
                data['meta'] = {'total': 1};
              case DnsProviderType.desec:
                const nextPageHeader =
                    '<https://desec.io/api/v1/domains/example.org/rrsets/?cursor=second>; '
                    'title="Page, two"; type="application/json"; rel="next"';
                return DnsReply(
                  data,
                  headers: second
                      ? {}
                      : {
                          'link': [nextPageHeader],
                        },
                );
              case DnsProviderType.porkbun:
              case DnsProviderType.unknown:
                throw StateError('Unexpected paginated fixture.');
            }
            return DnsReply(data, status: readStatus);
          }
          if (request.method == 'GET') {
            final data = aWireListing(entry.type, listing);
            if (inconsistentCounts &&
                entry.type == DnsProviderType.cloudflare) {
              ((data as Map)['result_info'] as Map)['total_count'] = 1;
            }
            return DnsReply(data, status: readStatus);
          }
          final deletion =
              request.method == 'DELETE' ||
              request.uri.path.contains('/dns/delete/') ||
              (request.data is List &&
                  (((request.data as List).first as Map)['records'] as List)
                      .isEmpty);
          if (deletion &&
              (rejectDelete ||
                  (rejectOnlyFirstDelete &&
                      (request.uri.path.endsWith('/1') ||
                          request.uri.path.endsWith('/record-1') ||
                          (entry.type == DnsProviderType.desec &&
                              ((request.data as List).first
                                      as Map)['subname'] ==
                                  'api.sp-vcr'))))) {
            return const DnsReply({}, status: 503);
          }
          if (deletion) {
            if (entry.type == DnsProviderType.desec) {
              final deleting = (request.data as List).first as Map;
              listing.removeWhere(
                (final record) =>
                    record['subname'] == deleting['subname'] &&
                    record['type'] == deleting['type'],
              );
            } else {
              listing.removeWhere(
                (final record) =>
                    record['id'].toString() == request.uri.pathSegments.last,
              );
            }
            return DnsReply(switch (entry.type) {
              DnsProviderType.cloudflare => {
                'success': true,
                'result': {'id': 'record-1'},
              },
              DnsProviderType.porkbun => {'status': 'SUCCESS'},
              DnsProviderType.desec => <Object>[],
              _ => null,
            }, status: entry.type == DnsProviderType.digitalOcean ? 204 : 200);
          }
          final body = request.data is List
              ? (request.data as List).first as Map
              : request.data as Map;
          if (rejectAuthCreation &&
              '${body['name'] ?? body['subname']}'.startsWith('auth.sp-vcr')) {
            if (applyAuthBeforeFailure) {
              listing.add(aWireRecord(entry.type, owner: 'auth.sp-vcr', id: 2));
            }
            return const DnsReply({}, status: 503);
          }
          final owner = '${body['subname'] ?? body['name']}'.replaceFirst(
            RegExp(r'\.example\.org$'),
            '',
          );
          final record = aWireRecord(
            entry.type,
            owner: owner,
            id: owner.startsWith('auth.') ? 2 : 1,
          );
          listing.add(record);
          if (missingIdentity) {
            return const DnsReply({});
          }
          return DnsReply(switch (entry.type) {
            DnsProviderType.cloudflare => {'success': true, 'result': record},
            DnsProviderType.digitalOcean => {'domain_record': record},
            DnsProviderType.porkbun => {
              'status': 'SUCCESS',
              'id': record['id'],
            },
            _ => [record],
          });
        });
        client = guard.wrap(transport.call)(BaseOptions(baseUrl: entry.base));
        if (entry.type == DnsProviderType.cloudflare) {
          await client.get<dynamic>('/zones');
        }
      });

      tearDown(() => client.close(force: true));

      Future<void> create({final String owner = 'api.sp-vcr'}) async {
        final record = aWireRecord(entry.type, owner: owner);
        if (entry.type == DnsProviderType.porkbun) {
          record['name'] = owner;
        }
        await client.post<dynamic>(
          entry.type == DnsProviderType.porkbun
              ? '/dns/create/example.org'
              : entry.records,
          data: entry.type == DnsProviderType.desec ? [record] : record,
        );
      }

      test('blocks writes before preflight and outside the subtree', () async {
        await expectLater(create(), throwsA(isA<DioException>()));
        await guard.preflight();
        final count = transport.requests.length;
        await expectLater(create(owner: 'www'), throwsA(isA<DioException>()));
        await expectLater(
          client.delete<dynamic>('${entry.records}/null'),
          throwsA(isA<DioException>()),
        );
        await expectLater(
          client.post<dynamic>('https://foreign.example/create', data: {}),
          throwsA(isA<DioException>()),
        );
        expect(transport.requests.length, count);
      });

      if (entry.type != DnsProviderType.cloudflare) {
        test(
          'relative wire names ending in zone labels cannot masquerade as absolute names',
          () async {
            await guard.preflight();
            final count = transport.requests.length;
            final record = aWireRecord(entry.type);
            record[entry.type == DnsProviderType.desec ? 'subname' : 'name'] =
                'sp-vcr.example.org';
            await expectLater(
              client.post<dynamic>(
                entry.type == DnsProviderType.porkbun
                    ? '/dns/create/example.org'
                    : entry.records,
                data: entry.type == DnsProviderType.desec ? [record] : record,
              ),
              throwsA(isA<DioException>()),
            );
            expect(transport.requests.length, count);
          },
        );
      }

      if (entry.type == DnsProviderType.digitalOcean) {
        test(
          'equivalent MX targets establish ownership and can be cleaned',
          () async {
            await guard.preflight();
            final record = aWireRecord(
              entry.type,
              recordType: 'MX',
              content: 'sp-vcr.example.org',
            );
            final scripted = ScriptedDnsTransport((final request) async {
              if (request.method == 'GET') {
                return DnsReply(aWireListing(entry.type, listing));
              }
              if (request.method == 'DELETE') {
                listing = [];
                return const DnsReply(null, status: 204);
              }
              listing = [record];
              return DnsReply({'domain_record': record}, status: 201);
            });
            final mxClient = guard.wrap(scripted.call)(
              BaseOptions(baseUrl: entry.base),
            );
            addTearDown(() => mxClient.close(force: true));
            await mxClient.post<dynamic>(
              entry.records,
              data: {...record, 'data': 'sp-vcr.example.org.'},
            );
            await guard.cleanup();
            expect(listing, isEmpty);
            expect(
              scripted.requests
                  .where((final r) => r.method == 'DELETE')
                  .single
                  .uri
                  .path,
              '/v2/domains/example.org/records/1',
            );
          },
        );
      }

      if (entry.type == DnsProviderType.desec) {
        test('equivalent TXT chunking establishes RRset ownership', () async {
          await guard.preflight();
          final record = aWireRecord(
            entry.type,
            recordType: 'TXT',
            content: 'canary',
          );
          final scripted = ScriptedDnsTransport((final request) async {
            if (request.method == 'GET') {
              return DnsReply(aWireListing(entry.type, listing));
            }
            if (request.method == 'PUT') {
              listing = [];
              return const DnsReply(<Object>[]);
            }
            listing = [record];
            return DnsReply(listing);
          });
          final txtClient = guard.wrap(scripted.call)(
            BaseOptions(baseUrl: entry.base),
          );
          await txtClient.post<dynamic>(
            entry.records,
            data: [
              {
                ...record,
                'records': ['"can" "ary"'],
              },
            ],
          );
          await guard.cleanup();
          expect(listing, isEmpty);
          txtClient.close();
        });
      }

      if (entry.type == DnsProviderType.cloudflare) {
        test(
          'inconsistent record counts cannot prove that a subtree is empty',
          () async {
            inconsistentCounts = true;
            await expectLater(guard.preflight(), throwsStateError);
            final count = transport.requests.length;
            await expectLater(create(), throwsA(isA<DioException>()));
            expect(transport.requests.length, count);
          },
        );
        test(
          'equivalent quoted TXT replies establish ownership and can be cleaned',
          () async {
            await guard.preflight();
            final record = aWireRecord(
              entry.type,
              recordType: 'TXT',
              content: 'canary',
            );
            final scripted = ScriptedDnsTransport((final request) async {
              if (request.method == 'GET') {
                return DnsReply(aWireListing(entry.type, listing));
              }
              if (request.method == 'DELETE') {
                listing = [];
                return const DnsReply({'success': true});
              }
              listing = [
                {...record, 'content': '"canary"'},
              ];
              return DnsReply({'success': true, 'result': listing.single});
            });
            final txtClient = guard.wrap(scripted.call)(
              BaseOptions(baseUrl: entry.base),
            );
            await txtClient.post<dynamic>(entry.records, data: record);
            await guard.cleanup();
            expect(listing, isEmpty);
            txtClient.close();
          },
        );
      }

      test('an occupied subtree prevents every write', () async {
        listing = [
          aWireRecord(entry.type, owner: 'leftover.sp-vcr', recordType: 'TXT'),
        ];
        await expectLater(guard.preflight(), throwsStateError);
        final count = transport.requests.length;
        await expectLater(create(), throwsA(isA<DioException>()));
        await guard.cleanup();
        expect(transport.requests.length, count);
      });

      test('an unsuccessful preflight read never enables mutations', () async {
        readStatus = 503;
        await expectLater(guard.preflight(), throwsA(isA<DioException>()));
        final count = transport.requests.length;
        await expectLater(create(), throwsA(isA<DioException>()));
        await guard.cleanup();
        expect(transport.requests.length, count);
      });

      if (entry.type == DnsProviderType.cloudflare) {
        test(
          'unrelated structured CAA records do not block safe preflight',
          () async {
            final record = aWireRecord(
              entry.type,
              owner: 'www',
              recordType: 'CAA',
            );
            record['content'] = null;
            record['data'] = {
              'flags': 0,
              'tag': 'issue',
              'value': 'letsencrypt.org',
            };
            listing = [record];
            await guard.preflight();
            expect(
              transport.requests.every(
                (final request) => request.method == 'GET',
              ),
              isTrue,
            );
          },
        );
      }

      test(
        'cleanup deletes the current resource and verifies absence',
        () async {
          await guard.preflight();
          await create();
          await guard.cleanup();
          expect(listing, isEmpty);
          final requests = transport.requests;
          expect(requests.last.method, 'GET');
          expect(
            requests.where(
              (final r) =>
                  r.method == 'DELETE' ||
                  r.uri.path.contains('/dns/delete/') ||
                  r.method == 'PUT',
            ),
            hasLength(1),
          );
          expect(requests.every((final r) => !r.followRedirects), isTrue);
        },
      );

      if (entry.type != DnsProviderType.porkbun) {
        test('a collision on a later page prevents writes', () async {
          paginate = true;
          await expectLater(guard.preflight(), throwsStateError);
          final count = transport.requests.length;
          await expectLater(create(), throwsA(isA<DioException>()));
          expect(transport.requests.length, count);
        });
      }

      test(
        'an unreadable creation identity never authorizes cleanup by name',
        () async {
          await guard.preflight();
          missingIdentity = true;
          await expectLater(create(), throwsA(isA<DioException>()));
          final count = transport.requests.length;
          await expectLater(guard.cleanup(), throwsStateError);
          expect(
            transport.requests
                .skip(count)
                .every((final r) => r.method == 'GET'),
            isTrue,
          );
          expect(listing, isNotEmpty);
        },
      );

      test('partial creation still cleans the confirmed resource', () async {
        await guard.preflight();
        rejectAuthCreation = true;
        await expectLater(
          Future.wait([create(), create(owner: 'auth.sp-vcr')]),
          throwsA(isA<DioException>()),
        );
        await guard.cleanup();
        expect(listing, isEmpty);
      });

      test(
        'an applied uncertain write does not prevent independent confirmed cleanup',
        () async {
          await guard.preflight();
          await create();
          rejectAuthCreation = true;
          applyAuthBeforeFailure = true;
          await expectLater(
            create(owner: 'auth.sp-vcr'),
            throwsA(isA<DioException>()),
          );
          await expectLater(guard.cleanup(), throwsStateError);
          expect(listing, hasLength(1));
          expect(
            '${listing.single['subname'] ?? listing.single['name']}',
            startsWith('auth.sp-vcr'),
          );
        },
      );

      test(
        'a failed delete does not abandon other confirmed records',
        () async {
          await guard.preflight();
          await create();
          await create(owner: 'auth.sp-vcr');
          rejectOnlyFirstDelete = true;
          await expectLater(guard.cleanup(), throwsA(anything));
          expect(listing, hasLength(1));
          expect(
            '${listing.single['subname'] ?? listing.single['name']}',
            startsWith('api.sp-vcr'),
          );
        },
      );

      test('cleanup failure is reported rather than hidden', () async {
        await guard.preflight();
        await create();
        rejectDelete = true;
        await expectLater(guard.cleanup(), throwsA(anything));
        expect(listing, isNotEmpty);
      });

      test('cleanup refuses a resource changed by another writer', () async {
        await guard.preflight();
        await create();
        listing = [aWireRecord(entry.type, content: '198.51.100.99')];
        final count = transport.requests.length;
        await expectLater(guard.cleanup(), throwsStateError);
        expect(
          transport.requests.skip(count).every((final r) => r.method == 'GET'),
          isTrue,
        );
      });
    });
  }
}
