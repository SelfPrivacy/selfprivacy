// ignore_for_file: avoid_dynamic_calls

import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:pool/pool.dart';
import 'package:selfprivacy/logic/api_maps/generic_result.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/pagination.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/rest_api_map.dart';
import 'package:selfprivacy/logic/models/json/dns_providers/porkbun/porkbun_dns_info.dart';

class PorkbunApi extends RestApiMap {
  PorkbunApi({
    this.token = '',
    this.tokenId = '',
    this.isWithToken = true,
    final RestApiClientFactory? clientFactory,
  }) : assert(
         !isWithToken || (token.isNotEmpty && tokenId.isNotEmpty),
         'Porkbun API requires both token and tokenId to be set when isWithToken is true.',
       ),
       super(clientFactory: rateLimitedClientFactory(clientFactory ?? Dio.new));

  static const _requestInterval = Duration(seconds: 2);
  static final _requestStarts = Pool(1);
  static final _sinceLastRequest = Stopwatch();
  static final _requestLimiter = InterceptorsWrapper(
    onRequest: (final request, final handler) async {
      await _requestStarts.withResource(() async {
        if (_sinceLastRequest.isRunning) {
          final remaining = _requestInterval - _sinceLastRequest.elapsed;
          if (remaining > Duration.zero) {
            await Future<void>.delayed(remaining);
          }
        }
        _sinceLastRequest
          ..reset()
          ..start();
        handler.next(request);
      });
    },
  );

  static RestApiClientFactory rateLimitedClientFactory(
    final RestApiClientFactory createClient,
  ) => (final options) {
    final client = createClient(options);
    if (!client.interceptors.contains(_requestLimiter)) {
      client.interceptors.add(_requestLimiter);
    }
    return client;
  };

  @override
  final bool isWithToken;

  final String token;
  final String tokenId;

  @override
  BaseOptions get options {
    final BaseOptions options = BaseOptions(
      baseUrl: rootAddress,
      contentType: Headers.jsonContentType,
      responseType: ResponseType.json,
    );
    if (isWithToken) {
      assert(
        token.isNotEmpty && tokenId.isNotEmpty,
        'Porkbun API requires both token and tokenId to be set when isWithToken is true.',
      );
      options.headers = {'X-API-Key': tokenId, 'X-Secret-API-Key': token};
    }

    if (validateStatus != null) {
      options.validateStatus = validateStatus!;
    }

    return options;
  }

  @override
  String rootAddress = 'https://api.porkbun.com/api/json/v3';

  Future<GenericResult<bool>> isApiTokenValid(
    final String token,
    final String tokenId,
  ) async {
    bool isValid = false;
    Response? response;
    String? message;
    final Dio client = await getClient();
    try {
      response = await client.get(
        '/ping',
        options: Options(
          followRedirects: false,
          validateStatus: (final status) =>
              status != null && (status >= 200 || status == 400),
          headers: {'X-API-Key': tokenId, 'X-Secret-API-Key': token},
        ),
      );
    } catch (e) {
      isValid = false;
      message = e.toString();
    } finally {
      close(client);
    }

    if (response == null) {
      return GenericResult(data: isValid, success: false, message: message);
    }

    message = response.statusMessage;

    if (response.statusCode == HttpStatus.ok) {
      final responseData = response.data;
      if (responseData is Map<String, dynamic>) {
        isValid = responseData['credentialsValid'] as bool? ?? false;
      } else {
        message = 'Unexpected response format';
        isValid = false;
      }
    } else if (response.statusCode == HttpStatus.badRequest) {
      message = 'initializing.provider_bad_key_error';
      isValid = false;
    } else {
      message = 'Unexpected response status: ${response.statusCode}';
      isValid = false;
    }

    return GenericResult(success: true, data: isValid, message: message);
  }

  Future<GenericResult<List<PorkbunDomain>>> getDomains() async {
    List<PorkbunDomain> domains = [];

    Response? response;
    final Dio client = await getClient();
    try {
      domains = await getAllPages((final page) async {
        response = await client.get<dynamic>(
          '/domain/listAll',
          queryParameters: {'start': (page - 1) * 1000, 'includeLabels': false},
        );
        final raw =
            (response!.data as Map<String, dynamic>)['domains']
                as List<dynamic>;
        return PaginatedPage(
          items: raw
              .map(
                (final item) =>
                    PorkbunDomain.fromJson(item as Map<String, dynamic>),
              )
              .toList(),
          nextPage: raw.length == 1000 ? page + 1 : null,
        );
      });
    } catch (e) {
      final failedResponse = e is DioException ? e.response : response;
      return GenericResult(
        success: false,
        data: domains,
        code: failedResponse?.statusCode,
        message: failedResponse?.statusMessage ?? e.toString(),
      );
    } finally {
      close(client);
    }

    return GenericResult(
      success: true,
      data: domains,
      code: response?.statusCode,
      message: response?.statusMessage,
    );
  }

  Future<GenericResult<void>> createMultipleDnsRecords({
    required final String domainName,
    required final List<PorkbunDnsRecord> records,
  }) async {
    final List<Future> allCreateFutures = <Future>[];

    final Dio client = await getClient();
    try {
      for (final PorkbunDnsRecord record in records) {
        allCreateFutures.add(
          client.post('/dns/create/$domainName', data: record.toJson()),
        );
      }
      await Future.wait(allCreateFutures);
    } on DioException {
      rethrow;
    } catch (e) {
      return GenericResult(success: false, data: null, message: e.toString());
    } finally {
      close(client);
    }

    return GenericResult(success: true, data: null);
  }

  Future<GenericResult<void>> removeRecords({
    required final String domainName,
    required final List<PorkbunDnsRecord> records,
  }) async {
    final List<Future> allDeleteFutures = <Future>[];

    final Dio client = await getClient();
    try {
      for (final PorkbunDnsRecord record in records) {
        allDeleteFutures.add(
          client.post('/dns/delete/$domainName/${record.id}'),
        );
      }
      await Future.wait(allDeleteFutures);
    } on DioException {
      rethrow;
    } catch (e) {
      return GenericResult(success: false, data: null, message: e.toString());
    } finally {
      close(client);
    }

    return GenericResult(success: true, data: null);
  }

  Future<GenericResult<List<PorkbunDnsRecord>>> getDnsRecords({
    required final String domainName,
  }) async {
    List<PorkbunDnsRecord> records = [];

    final Dio client = await getClient();
    try {
      final Response response = await client.get(
        '/dns/retrieve/$domainName',
        options: Options(
          validateStatus: (final status) =>
              status != null &&
              (status == HttpStatus.ok || status == HttpStatus.badRequest),
        ),
      );

      if (response.statusCode == HttpStatus.badRequest) {
        final responseData = response.data;
        String? errorCode;
        if (responseData is Map<String, dynamic>) {
          errorCode = responseData['code'] as String?;
        }
        return GenericResult(
          success: false,
          data: records,
          code: response.statusCode,
          message: errorCode ?? response.statusMessage,
        );
      }

      records = response.data['records']!
          .map<PorkbunDnsRecord>(
            // ignore: unnecessary_lambdas
            (final e) => PorkbunDnsRecord.fromJson(e),
          )
          .toList();

      return GenericResult(
        success: true,
        data: records,
        code: response.statusCode,
        message: response.statusMessage,
      );
    } catch (e) {
      return GenericResult(
        success: false,
        data: records,
        message: e.toString(),
      );
    } finally {
      close(client);
    }
  }
}
