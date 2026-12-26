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
      responseType: .json,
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

  Future<GenericResult<bool>> isApiTokenValid(String token) async {
    final client = await getClient();
    try {
      final response = await client.get<dynamic>(
        '/domains',
        queryParameters: {'per_page': 1},
        options: Options(
          followRedirects: false,
          validateStatus: (status) =>
              status == HttpStatus.ok || status == HttpStatus.unauthorized,
          headers: {'Authorization': 'Bearer $token'},
        ),
      );
      final valid = response.statusCode == HttpStatus.ok;
      return GenericResult(
        success: true,
        data: valid,
        code: response.statusCode,
        message: valid
            ? response.statusMessage
            : 'initializing.provider_bad_key_error',
      );
    } catch (error) {
      return GenericResult(
        success: false,
        data: false,
        code: error is DioException ? error.response?.statusCode : null,
        message: error.toString(),
      );
    } finally {
      close(client);
    }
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
    required String domainName,
    required List<DigitalOceanDnsRecord> records,
  }) async {
    final allCreateFutures = <Future<Response<Object?>>>[];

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
    required String domainName,
    required List<DigitalOceanDnsRecord> records,
  }) async {
    final Dio client = await getClient();
    try {
      final allDeleteFutures = <Future<Response<Object?>>>[];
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
    String domainName,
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
    required Dio client,
    required String path,
    required String resourceKey,
    required T Function(Map<String, dynamic>) parse,
  }) => getAllPages((page) async {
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
          .map((item) => parse(item as Map<String, dynamic>))
          .toList(),
      nextPage: nextPage,
    );
  });
}
