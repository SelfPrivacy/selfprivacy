import 'dart:io';

import 'package:dio/dio.dart';
import 'package:selfprivacy/logic/api_maps/generic_result.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/http_link_header.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/rest_api_map.dart';
import 'package:selfprivacy/logic/models/json/dns_providers/desec/desec_dns_info.dart';

class DesecApi extends RestApiMap {
  DesecApi({
    this.token = '',
    this.isWithToken = true,
    this.customToken,
    super.clientFactory,
  }) : assert(
         !isWithToken || token.isNotEmpty,
         'Desec API requires a token to be set when isWithToken is true.',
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
        'Desec API requires a token to be set when isWithToken is true.',
      );
      options.headers = {'Authorization': 'Token $token'};
    }

    if (customToken != null) {
      options.headers = {'Authorization': 'Token $customToken'};
    }

    if (validateStatus != null) {
      options.validateStatus = validateStatus!;
    }
    return options;
  }

  @override
  String rootAddress = 'https://desec.io/api/v1/domains/';

  Future<GenericResult<bool>> isApiTokenValid(final String token) async {
    bool isValid = false;
    Response? response;
    String? message;
    final Dio client = await getClient();
    try {
      response = await client.get(
        '',
        options: Options(
          followRedirects: false,
          validateStatus: (final status) =>
              status != null && (status >= 200 || status == 401),
          headers: {'Authorization': 'Token $token'},
        ),
      );
      await Future.delayed(const Duration(seconds: 1));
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

  Future<GenericResult<List<DesecDomain>>> getDomains() async {
    List<DesecDomain> domains = [];

    Response? response;
    final Dio client = await getClient();
    try {
      domains = await _getAllPages(
        client: client,
        path: '',
        parse: DesecDomain.fromJson,
        onResponse: (final value) => response = value,
      );
    } catch (e) {
      final failedResponse = e is DioException ? e.response : response;
      return GenericResult(
        success: false,
        data: domains,
        code: failedResponse?.statusCode,
        message: failedResponse?.statusMessage,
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

  Future<GenericResult<List<String>>> getAccountNames() async {
    final client = await getClient();
    try {
      final accountUrl = Uri.parse(rootAddress).resolve('../auth/account/');
      final response = await client.getUri<Map<String, dynamic>>(accountUrl);
      if (response.data case {
        'email': final String email,
      } when email.isNotEmpty) {
        return GenericResult(success: true, data: [email]);
      }
      if (response.data case {'id': final String id} when id.isNotEmpty) {
        return GenericResult(success: true, data: [id]);
      }
      return GenericResult(success: true, data: const []);
    } on DioException catch (error) {
      return GenericResult(
        success: false,
        data: const [],
        code: error.response?.statusCode,
      );
    } finally {
      close(client);
    }
  }

  Future<GenericResult<void>> createMultipleDnsRecords({
    required final String domainName,
    required final List<DesecDnsRecord> records,
  }) async {
    final String url = '/$domainName/rrsets/';

    final Dio client = await getClient();
    try {
      await client.post(
        url,
        data: records.map((final rec) => rec.toJson()).toList(),
      );
      await Future.delayed(const Duration(seconds: 1));
    } catch (e) {
      return GenericResult(success: false, data: null, message: e.toString());
    } finally {
      close(client);
    }

    return GenericResult(success: true, data: null);
  }

  Future<GenericResult<void>> putRecords({
    required final String domainName,
    required final List<DesecDnsRecord> records,
  }) async {
    final String url = '/$domainName/rrsets/';

    final Dio client = await getClient();
    try {
      await client.put(
        url,
        data: records.map((final rec) => rec.toJson()).toList(),
      );
      await Future.delayed(const Duration(seconds: 1));
    } catch (e) {
      return GenericResult(success: false, data: null, message: e.toString());
    } finally {
      close(client);
    }

    return GenericResult(success: true, data: null);
  }

  Future<GenericResult<List<DesecDnsRecord>>> getDnsRecords(
    final String domainName,
  ) async {
    Response? response;
    List<DesecDnsRecord> allRecords = [];

    final String url = '/$domainName/rrsets/';

    final Dio client = await getClient();
    try {
      allRecords = await _getAllPages(
        client: client,
        path: url,
        parse: DesecDnsRecord.fromJson,
        onResponse: (final value) => response = value,
      );
    } catch (e) {
      return GenericResult(
        data: allRecords,
        success: false,
        message: e.toString(),
        code: response?.statusCode,
      );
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
  }) async {
    final result = <T>[];
    final seen = <Uri>{};
    final initial = Options()
        .compose(client.options, path)
        .uri
        .replace(queryParameters: {'cursor': ''});
    Uri? next = initial;
    while (next != null) {
      if (next.origin != initial.origin ||
          next.path != initial.path ||
          !seen.add(next)) {
        throw const FormatException('deSEC returned invalid pagination.');
      }
      final response = await client.get<dynamic>(next.toString());
      onResponse?.call(response);
      await Future<void>.delayed(const Duration(seconds: 1));
      result.addAll(
        (response.data as List<dynamic>).map(
          (final item) => parse(item as Map<String, dynamic>),
        ),
      );
      final link = nextPageLink(response.headers['link'] ?? const []);
      next = link == null ? null : next.resolveUri(link);
    }
    return result;
  }
}
