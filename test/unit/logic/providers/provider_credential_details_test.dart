import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/logic/models/console_log.dart';
import 'package:selfprivacy/logic/providers/backups_providers/backblaze.dart';
import 'package:selfprivacy/logic/providers/dns_providers/cloudflare.dart';
import 'package:selfprivacy/logic/providers/dns_providers/desec.dart';
import 'package:selfprivacy/logic/providers/dns_providers/porkbun.dart';
import 'package:selfprivacy/logic/providers/server_providers/digital_ocean.dart';

typedef _Reply = ({int status, Object body});

class _ProviderAdapter implements HttpClientAdapter {
  _ProviderAdapter(this.reply);

  final _Reply Function(RequestOptions) reply;

  @override
  Future<ResponseBody> fetch(
    final RequestOptions options,
    final Stream<Uint8List>? requestStream,
    final Future<void>? cancelFuture,
  ) async {
    final response = reply(options);
    return ResponseBody.fromString(
      jsonEncode(response.body),
      response.status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({final bool force = false}) {}
}

void main() {
  setUp(() => getIt.registerSingleton<ConsoleModel>(ConsoleModel()));
  tearDown(getIt.reset);

  test(
    'account permission does not hide paginated DigitalOcean servers',
    () async {
      final pages = <String?>[];
      final details = DigitalOceanServerProvider.load(
        token: 'fixture-key',
        clientFactory: (final options) => Dio(options)
          ..httpClientAdapter = _ProviderAdapter((final request) {
            expect(request.headers['Authorization'], 'Bearer fixture-key');
            if (request.uri.path == '/v2/account') {
              return (status: 403, body: {'message': 'no account scope'});
            }
            expect(request.uri.path, '/v2/droplets');
            final page = request.uri.queryParameters['page'];
            pages.add(page);
            return (
              status: 200,
              body: {
                'droplets': [
                  {'name': 'server-$page'},
                ],
                if (page == '1')
                  'links': {
                    'pages': {
                      'next': 'https://api.digitalocean.com/v2/droplets?page=2',
                    },
                  },
              },
            );
          }),
      ).getCredentialDetails();

      final [accounts, resources] = await Future.wait([
        details.accounts!,
        details.resources,
      ]);
      expect(accounts.success, isFalse);
      expect(accounts.code, 403);
      expect(resources.success, isTrue);
      expect(resources.data, ['server-1', 'server-2']);
      expect(pages, ['1', '2']);
    },
  );

  test(
    'Cloudflare lists distinct zone accounts without a second request',
    () async {
      var requests = 0;
      final details = CloudflareDnsProvider.load(
        isAuthorized: true,
        token: 'fixture-key',
        clientFactory: (final options) =>
            Dio(options)
              ..httpClientAdapter = _ProviderAdapter((final request) {
                requests++;
                expect(request.uri.path, '/client/v4/zones');
                return (
                  status: 200,
                  body: {
                    'success': true,
                    'result': [
                      {
                        'id': '1',
                        'name': 'first.example',
                        'account': {'id': 'acct', 'name': 'Example account'},
                      },
                      {
                        'id': '2',
                        'name': 'second.example',
                        'account': {'id': 'acct', 'name': 'Example account'},
                      },
                    ],
                    'result_info': {'page': 1, 'total_pages': 1},
                  },
                );
              }),
      ).getCredentialDetails();

      final [accounts, resources] = await Future.wait([
        details.accounts!,
        details.resources,
      ]);
      expect(accounts.data, ['Example account']);
      expect(resources.data, ['first.example', 'second.example']);
      expect(requests, 1);
    },
  );

  test('Porkbun lists only domains enabled for API access', () async {
    final details = PorkbunDnsProvider.load(
      isAuthorized: true,
      token: 'fixture-key',
      tokenId: 'fixture-id',
      clientFactory: (final options) =>
          Dio(options)
            ..httpClientAdapter = _ProviderAdapter((final request) {
              expect(request.headers['X-Secret-API-Key'], 'fixture-key');
              return (
                status: 200,
                body: {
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
              );
            }),
    ).getCredentialDetails();

    expect(details.accounts, isNull);
    expect((await details.resources).data, ['enabled.example']);
  });

  test(
    'deSEC keeps the account available when the domain request fails',
    () async {
      final details = DesecDnsProvider.load(
        isAuthorized: true,
        token: 'fixture-key',
        clientFactory: (final options) =>
            Dio(options)
              ..httpClientAdapter = _ProviderAdapter((final request) {
                expect(request.headers['Authorization'], 'Token fixture-key');
                if (request.uri.path == '/api/v1/auth/account/') {
                  return (status: 200, body: {'email': 'owner@example.org'});
                }
                expect(request.uri.path, '/api/v1/domains/');
                return (status: 503, body: {'detail': 'Unavailable'});
              }),
      ).getCredentialDetails();

      final [accounts, resources] = await Future.wait([
        details.accounts!,
        details.resources,
      ]);
      expect(accounts.success, isTrue);
      expect(accounts.data, ['owner@example.org']);
      expect(resources.success, isFalse);
      expect(resources.code, 503);
    },
  );

  test(
    'Backblaze shares authorization and keeps it out of the console',
    () async {
      var authorizations = 0;
      final details = BackblazeBackupsProvider.load(
        tokenId: 'fixture-id',
        token: 'fixture-key',
        clientFactory: (final options) => Dio(options)
          ..httpClientAdapter = _ProviderAdapter((final request) {
            if (request.uri.path.endsWith('/b2_authorize_account')) {
              authorizations++;
              return (
                status: 200,
                body: {
                  'accountId': 'example-account',
                  'authorizationToken': 'fixture-auth-token',
                  'apiUrl': 'https://api001.backblazeb2.com',
                  'allowed': {'bucketId': 'example-bucket-id'},
                },
              );
            }
            expect(request.uri.host, 'api001.backblazeb2.com');
            expect(request.uri.path, '/b2api/v2/b2_list_buckets');
            expect(request.headers['Authorization'], 'fixture-auth-token');
            expect(request.data, containsPair('bucketId', 'example-bucket-id'));
            return (
              status: 200,
              body: {
                'buckets': [
                  {'bucketName': 'example-bucket'},
                ],
              },
            );
          }),
      ).getCredentialDetails();

      final [accounts, resources] = await Future.wait([
        details.accounts!,
        details.resources,
      ]);
      expect(accounts.data, ['example-account']);
      expect(resources.data, ['example-bucket']);
      expect(authorizations, 1);
      final logs = getIt<ConsoleModel>().logs;
      final request = logs.whereType<RestApiRequestConsoleLog>().single;
      final response = logs.whereType<RestApiResponseConsoleLog>().single;
      expect(request.uri?.path, '/b2api/v2/b2_list_buckets');
      expect(request.headers, isNot(contains('Authorization')));
      expect(response.uri?.path, '/b2api/v2/b2_list_buckets');
    },
  );

  test('Backblaze reports rejected authorization for both requests', () async {
    final details = BackblazeBackupsProvider.load(
      tokenId: 'fixture-id',
      token: 'fixture-key',
      clientFactory: (final options) =>
          Dio(options)
            ..httpClientAdapter = _ProviderAdapter((final request) {
              expect(request.uri.path, '/b2api/v2/b2_authorize_account');
              return (status: 403, body: {'code': 'unauthorized'});
            }),
    ).getCredentialDetails();

    final results = await Future.wait([details.accounts!, details.resources]);
    expect(results.map((final result) => result.success), [false, false]);
    expect(results.map((final result) => result.code), [403, 403]);
    expect(getIt<ConsoleModel>().logs, isEmpty);
  });
}
