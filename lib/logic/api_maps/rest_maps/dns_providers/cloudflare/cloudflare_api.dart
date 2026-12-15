import 'dart:io';

import 'package:dio/dio.dart';
import 'package:selfprivacy/logic/api_maps/generic_result.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/pagination.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/rest_api_map.dart';
import 'package:selfprivacy/logic/models/json/dns_providers/cloudflare/cloudflare_dns_info.dart';

class CloudflareApi extends RestApiMap {
  CloudflareApi({
    this.token = '',
    this.isWithToken = true,
    this.customToken,
    super.clientFactory,
  }) : assert(
         !isWithToken || token.isNotEmpty,
         'Cloudflare API requires a token to be set when isWithToken is true.',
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
        'Cloudflare API requires a token to be set when isWithToken is true.',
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
  String rootAddress = 'https://api.cloudflare.com/client/v4';

  Future<GenericResult<bool>> isApiTokenValid(final String token) async {
    bool isValid = false;
    Response? response;
    String? message;
    final Dio client = await getClient();
    try {
      response = await client.get(
        '/user/tokens/verify',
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

  Future<GenericResult<List<CloudflareZone>>> getZones() async {
    final String url = '$rootAddress/zones';
    List<CloudflareZone> domains = [];

    Response? response;
    final Dio client = await getClient();
    try {
      domains = await _getAllPages(
        client: client,
        path: url,
        parse: CloudflareZone.fromJson,
        onResponse: (final value) => response = value,
      );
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
    required final String zoneId,
    required final List<CloudflareDnsRecord> records,
  }) async {
    final List<Future> allCreateFutures = <Future>[];

    final Dio client = await getClient();
    try {
      for (final CloudflareDnsRecord record in records) {
        allCreateFutures.add(
          client.post('/zones/$zoneId/dns_records', data: record.toJson()),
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
    required final String zoneId,
    required final List<CloudflareDnsRecord> records,
  }) async {
    final String url = '/zones/$zoneId/dns_records';

    final Dio client = await getClient();
    try {
      final List<Future> allDeleteFutures = <Future>[];

      for (final record in records) {
        allDeleteFutures.add(client.delete('$url/${record.id}'));
      }
      await Future.wait(allDeleteFutures);
    } catch (e) {
      return GenericResult(success: false, data: null, message: e.toString());
    } finally {
      close(client);
    }

    return GenericResult(success: true, data: null);
  }

  Future<GenericResult<List<CloudflareDnsRecord>>> getDnsRecords({
    required final String zoneId,
  }) async {
    List<CloudflareDnsRecord> allRecords = [];

    final String url = '/zones/$zoneId/dns_records';
    final Dio client = await getClient();
    try {
      allRecords = await _getAllPages(
        client: client,
        path: url,
        parse: CloudflareDnsRecord.fromJson,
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
    required final T Function(Map<String, dynamic>) parse,
    final void Function(Response<dynamic>)? onResponse,
  }) => getAllPages((final page) async {
    final response = await client.get<dynamic>(
      path,
      queryParameters: {'page': page, 'per_page': 50},
    );
    onResponse?.call(response);
    final data = response.data as Map<String, dynamic>;
    if (data['success'] == false) {
      throw const FormatException('Cloudflare rejected the request.');
    }
    final info = data['result_info'] as Map<String, dynamic>?;
    final total = info?['total_pages'] as int?;
    if (info != null &&
        (info['page'] != page || total == null || total < page)) {
      throw const FormatException('Cloudflare returned invalid pagination.');
    }
    return PaginatedPage(
      items: (data['result'] as List<dynamic>)
          .map((final item) => parse(item as Map<String, dynamic>))
          .toList(),
      nextPage: total != null && page < total ? page + 1 : null,
    );
  });
}
