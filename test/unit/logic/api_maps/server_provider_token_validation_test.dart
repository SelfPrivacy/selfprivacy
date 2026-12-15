import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/backblaze.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/dns_providers/cloudflare/cloudflare_api.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/dns_providers/desec/desec_api.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/dns_providers/digital_ocean_dns/digital_ocean_dns_api.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/dns_providers/porkbun/porkbun_api.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/rest_api_map.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/server_providers/digital_ocean/digital_ocean_api.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/server_providers/hetzner/hetzner_api.dart';

class _StubHttpClientAdapter implements HttpClientAdapter {
  _StubHttpClientAdapter.response(this.statusCode, {this.followupStatusCode})
    : error = null;

  _StubHttpClientAdapter.error(this.error)
    : statusCode = null,
      followupStatusCode = null;

  final int? statusCode;
  final int? followupStatusCode;
  final Object? error;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    final RequestOptions options,
    final Stream<Uint8List>? requestStream,
    final Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (error != null) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
        error: error,
      );
    }

    final responseCode = requests.length == 1
        ? statusCode!
        : followupStatusCode ?? statusCode!;
    return ResponseBody.fromString(
      '{}',
      responseCode,
      statusMessage: 'status $responseCode',
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({final bool force = false}) {}
}

void _runTokenValidationTests({
  required final String providerName,
  required final String rootAddress,
  required final String endpoint,
  required final Future<GenericResult<bool>> Function(String token) Function(
    Dio client,
  )
  createValidator,
}) {
  group('$providerName token validation', () {
    Future<({GenericResult<bool> result, RequestOptions request})> validate({
      final int? statusCode,
      final Object? error,
    }) async {
      final adapter = error == null
          ? _StubHttpClientAdapter.response(statusCode)
          : _StubHttpClientAdapter.error(error);
      final client = Dio(BaseOptions(baseUrl: rootAddress))
        ..httpClientAdapter = adapter;
      final result = await createValidator(client)('provider-token');
      return (result: result, request: adapter.requests.first);
    }

    test('accepts a valid token', () async {
      final validation = await validate(statusCode: 200);

      expect(validation.result.success, isTrue);
      expect(validation.result.data, isTrue);
      expect(validation.request.path, endpoint);
      expect(
        validation.request.headers['Authorization'],
        'Bearer provider-token',
      );
    });

    test('rejects an unauthorized token', () async {
      final validation = await validate(statusCode: 401);

      expect(validation.result.success, isTrue);
      expect(validation.result.data, isFalse);
      expect(validation.result.message, 'initializing.provider_bad_key_error');
    });

    for (final statusCode in [403, 429, 500]) {
      test('reports HTTP $statusCode as unavailable', () async {
        final validation = await validate(statusCode: statusCode);

        expect(validation.result.success, isFalse);
        expect(validation.result.data, isFalse);
        expect(validation.result.code, statusCode);
        expect(validation.result.message, contains('$statusCode'));
      });
    }

    test('reports a transport failure as unavailable', () async {
      final validation = await validate(error: 'connection failed');

      expect(validation.result.success, isFalse);
      expect(validation.result.data, isFalse);
      expect(validation.result.message, contains('connection failed'));
    });
  });
}

void main() {
  setUp(() {
    getIt.registerSingleton<ConsoleModel>(ConsoleModel());
  });

  tearDown(() async {
    await getIt.reset();
  });

  _runTokenValidationTests(
    providerName: 'Hetzner',
    rootAddress: 'https://api.hetzner.cloud/v1',
    endpoint: '/servers',
    createValidator: (final client) {
      final api = HetznerApi(isWithToken: false, clientFactory: (_) => client);
      return api.isApiTokenValid;
    },
  );

  _runTokenValidationTests(
    providerName: 'DigitalOcean',
    rootAddress: 'https://api.digitalocean.com/v2',
    endpoint: '/account',
    createValidator: (final client) {
      final api = DigitalOceanApi(
        isWithToken: false,
        clientFactory: (_) => client,
      );
      return api.isApiTokenValid;
    },
  );

  final validators =
      <String, Future<GenericResult<bool>> Function(RestApiClientFactory)>{
        'Backblaze': (final createClient) => BackblazeApi(
          isWithToken: false,
          clientFactory: createClient,
        ).isApiTokenValid('fixture-key'),
        'Cloudflare': (final createClient) => CloudflareApi(
          isWithToken: false,
          clientFactory: createClient,
        ).isApiTokenValid('fixture-key'),
        'deSEC': (final createClient) => DesecApi(
          isWithToken: false,
          clientFactory: createClient,
        ).isApiTokenValid('fixture-key'),
        'DigitalOcean DNS': (final createClient) => DigitalOceanDnsApi(
          isWithToken: false,
          clientFactory: createClient,
        ).isApiTokenValid('fixture-key'),
        'Porkbun': (final createClient) => PorkbunApi(
          isWithToken: false,
          clientFactory: createClient,
        ).isApiTokenValid('fixture-key', 'fixture-id'),
      };
  for (final entry in validators.entries) {
    test('${entry.key} preserves HTTP 503 as an unavailable check', () async {
      final result = await entry.value(
        (final options) =>
            Dio(options)
              ..httpClientAdapter = _StubHttpClientAdapter.response(503),
      );

      expect(result.success, isFalse);
      expect(result.data, isFalse);
      expect(result.code, 503);
    });
  }

  for (final (provider, rolePath, validate) in [
    (
      'DigitalOcean hosting',
      '/droplets',
      (final RestApiClientFactory createClient) => DigitalOceanApi(
        isWithToken: false,
        clientFactory: createClient,
      ).isApiTokenValid('fixture-key'),
    ),
    ('DigitalOcean DNS', '/domains', validators['DigitalOcean DNS']!),
  ]) {
    for (final (accountCode, roleCode, expectedSuccess, expectedValid) in [
      (403, 200, true, true),
      (403, 401, true, false),
      (403, 403, false, false),
      (403, 503, false, false),
      (401, 200, true, false),
      (503, 200, false, false),
    ]) {
      test(
        '$provider validates with account HTTP $accountCode and role HTTP $roleCode',
        () async {
          final adapter = _StubHttpClientAdapter.response(
            accountCode,
            followupStatusCode: roleCode,
          );
          final result = await validate(
            (final options) => Dio(options)..httpClientAdapter = adapter,
          );

          expect(result.success, expectedSuccess);
          expect(result.data, expectedValid);
          expect(result.code, accountCode == 403 ? roleCode : accountCode);
          expect(adapter.requests.map((final request) => request.path), [
            '/account',
            if (accountCode == 403) rolePath,
          ]);
          if (accountCode == 403) {
            expect(adapter.requests.last.queryParameters, {'per_page': 1});
            expect(
              adapter.requests.last.headers['Authorization'],
              'Bearer fixture-key',
            );
          }
        },
      );
    }
  }
}
