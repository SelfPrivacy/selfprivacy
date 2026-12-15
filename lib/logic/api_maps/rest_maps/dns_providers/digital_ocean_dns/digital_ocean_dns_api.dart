import 'dart:io';

import 'package:dio/dio.dart';
import 'package:selfprivacy/logic/api_maps/generic_result.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/pagination.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/rest_api_map.dart';
import 'package:selfprivacy/logic/models/json/dns_providers/digital_ocean/digital_ocean_dns_info.dart';

class DigitalOceanDnsApi extends RestApiMap {
  DigitalOceanDnsApi({
    this.token = '',
    this.isWithToken = true,
    this.customToken,
    super.clientFactory,
  }) : assert(
         !isWithToken || token.isNotEmpty,
         'DigitalOcean API requires a token to be set when isWithToken is true.',
       );

  @override
  final bool isWithToken;

  final String token;
  final String? customToken;

  @override
  BaseOptions get options {
    final BaseOptions options = BaseOptions(
      baseUrl: rootAddress,
      contentType: Headers.jsonContentType,
      responseType: ResponseType.json,
    );
    if (isWithToken) {
      assert(
        token.isNotEmpty,
        'DigitalOcean API requires a token to be set when isWithToken is true.',
      );
      options.headers = {'Authorization': 'Bearer $token'};
    }

    if (customToken != null) {
      options.headers = {'Authorization': 'Bearer $customToken'};
    }

    if (validateStatus != null) {
      options.validateStatus = validateStatus!;
    }
    return options;
  }

  @override
  String rootAddress = 'https://api.digitalocean.com/v2';

  Future<GenericResult<bool>> isApiTokenValid(final String token) async {
    bool isValid = false;
    Response? response;
    String? message;
    final Dio client = await getClient();
    try {
      response = await client.get(
        '/account',
        options: Options(
          followRedirects: false,
          validateStatus: (final status) =>
              status != null && (status >= 200 || status == 401),
          headers: {'Authorization': 'Bearer $token'},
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
      isValid = true;
    } else if (response.statusCode == HttpStatus.unauthorized) {
      message = 'initializing.provider_bad_key_error';
      isValid = false;
    } else {
      throw Exception('code: ${response.statusCode}');
    }

    return GenericResult(data: isValid, success: true, message: message);
  }

  Future<GenericResult<List<DigitalOceanDomain>>> getDomains() async {
    List<DigitalOceanDomain> domains = [];

    final Dio client = await getClient();
    try {
      domains = await _getAllPages(
        client: client,
        path: '/domains',
        resourceKey: 'domains',
        parse: DigitalOceanDomain.fromJson,
      );
    } catch (e) {
      return GenericResult(
        data: domains,
        success: false,
        code: e is DioException ? e.response?.statusCode : null,
        message: e.toString(),
      );
    } finally {
      close(client);
    }

    return GenericResult(data: domains, success: true);
  }

  Future<GenericResult<void>> createMultipleDnsRecords({
    required final String domainName,
    required final List<DigitalOceanDnsRecord> records,
  }) async {
    final List<Future> allCreateFutures = <Future>[];

    final Dio client = await getClient();
    try {
      for (final DigitalOceanDnsRecord record in records) {
        allCreateFutures.add(
          client.post('/domains/$domainName/records', data: record.toJson()),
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

  Future<GenericResult<void>> removeSimilarRecords({
    required final String domainName,
    required final List<DigitalOceanDnsRecord> records,
  }) async {
    final Dio client = await getClient();
    try {
      final List<Future> allDeleteFutures = [];
      for (final record in records) {
        allDeleteFutures.add(
          client.delete('/domains/$domainName/records/${record.id}'),
        );
      }
      await Future.wait(allDeleteFutures);
    } catch (e) {
      return GenericResult(success: false, data: null, message: e.toString());
    } finally {
      close(client);
    }

    return GenericResult(success: true, data: null);
  }

  Future<GenericResult<List<DigitalOceanDnsRecord>>> getDnsRecords(
    final String domainName,
  ) async {
    List<DigitalOceanDnsRecord> allRecords = [];

    final Dio client = await getClient();
    try {
      allRecords = await _getAllPages(
        client: client,
        path: '/domains/$domainName/records',
        resourceKey: 'domain_records',
        parse: DigitalOceanDnsRecord.fromJson,
      );
    } catch (e) {
      return GenericResult(data: [], success: false, message: e.toString());
    } finally {
      close(client);
    }

    return GenericResult(data: allRecords, success: true);
  }

  Future<List<T>> _getAllPages<T>({
    required final Dio client,
    required final String path,
    required final String resourceKey,
    required final T Function(Map<String, dynamic>) parse,
  }) => getAllPages((final page) async {
    final response = await client.get<dynamic>(
      path,
      queryParameters: {'page': page, 'per_page': 200},
    );
    final data = response.data as Map<String, dynamic>;
    final links = data['links'] as Map<String, dynamic>?;
    final pages = links?['pages'] as Map<String, dynamic>?;
    final next = pages?['next'];
    final nextPage = next == null
        ? null
        : int.tryParse(Uri.parse(next as String).queryParameters['page'] ?? '');
    if (next != null && nextPage == null) {
      throw const FormatException(
        'DigitalOcean returned an invalid next page.',
      );
    }
    return PaginatedPage(
      items: (data[resourceKey] as List<dynamic>)
          .map((final item) => parse(item as Map<String, dynamic>))
          .toList(),
      nextPage: nextPage,
    );
  });
}
