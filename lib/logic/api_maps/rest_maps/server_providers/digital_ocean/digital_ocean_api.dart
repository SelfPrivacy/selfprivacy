// ignore_for_file: avoid_dynamic_calls

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/logic/api_maps/generic_result.dart';
import 'package:selfprivacy/logic/api_maps/resource_creation_result.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/pagination.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/rest_api_map.dart';
import 'package:selfprivacy/logic/models/hive/dns_provider_credential.dart';
import 'package:selfprivacy/logic/models/json/digital_ocean_server_info.dart';
import 'package:selfprivacy/utils/password_generator.dart';

class DigitalOceanApi extends RestApiMap {
  DigitalOceanApi({
    this.token = '',
    this.isWithToken = true,
    super.clientFactory,
  }) : assert(
         !isWithToken || token.isNotEmpty,
         'DigitalOcean API requires a token to be set when isWithToken is true.',
       );

  @override
  bool isWithToken;

  final String token;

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

    if (validateStatus != null) {
      options.validateStatus = validateStatus!;
    }

    return options;
  }

  @override
  String get rootAddress => 'https://api.digitalocean.com/v2';
  String get infectProviderName => 'DIGITALOCEAN';

  Future<GenericResult<List>> getServers() async {
    List servers = [];

    final Dio client = await getClient();
    try {
      servers = await _getAllPages<dynamic>(
        client: client,
        path: '/droplets',
        resourceKey: 'droplets',
        parseItem: (final item) => item,
      );
    } catch (e) {
      return GenericResult(
        success: false,
        data: servers,
        code: e is DioException ? e.response?.statusCode : null,
        message: e.toString(),
      );
    } finally {
      close(client);
    }

    return GenericResult(success: true, data: servers);
  }

  Future<GenericResult<List<String>>> getAccountNames() async {
    final client = await getClient();
    try {
      final response = await client.get<Map<String, dynamic>>('/account');
      final account = response.data?['account'];
      if (account case {'email': final String email} when email.isNotEmpty) {
        return GenericResult(success: true, data: [email]);
      }
      if (account case {'uuid': final String uuid} when uuid.isNotEmpty) {
        return GenericResult(success: true, data: [uuid]);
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

  Future<ResourceCreationResult<int>> createServer({
    required final DnsProviderCredential dnsApiCredential,
    required final String serverApiToken,
    required final String domainName,
    required final String hostName,
    required final String serverType,
    required final String? customSshKey,
    required final String region,
  }) async {
    final String stagingAcme = getIt<DeveloperSettingsModel>().stagingAcme
        ? 'true'
        : 'false';
    final dnsProviderType = dnsApiCredential.provider.toInfectName();

    int? dropletId;
    String? rawDropletId;
    Response? serverCreateResponse;
    final Dio client = await getClient();
    try {
      final Map<String, Object> data = {
        'name': hostName,
        'size': serverType,
        'image': 'ubuntu-24-04-x64',
        'user_data':
            '#cloud-config\n'
            'runcmd:\n'
            '- curl https://git.selfprivacy.org/SelfPrivacy/selfprivacy-nixos-infect/raw/branch/master/nixos-infect | '
            'API_TOKEN=$serverApiToken '
            "DNS_PROVIDER_TOKEN=${dnsApiCredential.token} DNS_PROVIDER_TYPE=$dnsProviderType DOMAIN='$domainName' "
            "HOSTNAME=$hostName PROVIDER=$infectProviderName STAGING_ACME='$stagingAcme' "
            "${customSshKey != null ? "SSH_AUTHORIZED_KEY='$customSshKey'" : ""} "
            "${dnsApiCredential.tokenId != null ? "DNS_PROVIDER_TOKEN_ID=${dnsApiCredential.tokenId}" : ""} "
            "${dnsApiCredential.url != null ? "DNS_PROVIDER_URL=${dnsApiCredential.url}" : ""} "
            "${dnsApiCredential.tenant != null ? "DNS_PROVIDER_TENANT=${dnsApiCredential.tenant}" : ""} "
            "${dnsApiCredential.secondaryToken != null ? "DNS_PROVIDER_SECONDARY_TOKEN=${dnsApiCredential.secondaryToken}" : ""} "
            'bash 2>&1 | tee /root/nixos-infect.log',
        'region': region,
      };

      serverCreateResponse = await client.post('/droplets', data: data);
      final rawId = serverCreateResponse.data['droplet']?['id'];
      if (rawId is int) {
        dropletId = rawId;
        rawDropletId = rawId.toString();
      }
    } catch (e) {
      if (e is DioException) {
        serverCreateResponse ??= e.response;
      }
      return ResourceCreationResult(
        success: false,
        data: null,
        outcome: resourceCreationOutcomeForStatus(
          serverCreateResponse?.statusCode,
        ),
        resourceId: rawDropletId,
        code: serverCreateResponse?.statusCode,
        message: e.toString(),
      );
    } finally {
      close(client);
    }

    final outcome = resourceCreationOutcomeForStatus(
      serverCreateResponse.statusCode,
    );
    return ResourceCreationResult(
      data: dropletId,
      success:
          outcome == ResourceCreationOutcome.confirmed && dropletId != null,
      outcome: outcome,
      resourceId: rawDropletId,
      code: serverCreateResponse.statusCode,
      message: serverCreateResponse.statusMessage,
    );
  }

  Future<GenericResult<void>> deleteServer(final int serverId) async {
    final Dio client = await getClient();
    try {
      await client.delete('/droplets/$serverId');
    } catch (e) {
      final status = e is DioException ? e.response?.statusCode : null;
      return GenericResult(
        success: status == 404,
        data: null,
        code: status,
        message: status == 404 ? null : e.toString(),
      );
    } finally {
      close(client);
    }

    return GenericResult(success: true, data: null);
  }

  Future<GenericResult<bool>> isApiTokenValid(final String token) async {
    final client = await getClient();
    try {
      final requestOptions = Options(
        followRedirects: false,
        validateStatus: (final status) =>
            status == HttpStatus.ok || status == HttpStatus.unauthorized,
        headers: {'Authorization': 'Bearer $token'},
      );
      Response<dynamic> response;
      try {
        response = await client.get<dynamic>(
          '/account',
          options: requestOptions,
        );
      } on DioException catch (error) {
        if (error.response?.statusCode != HttpStatus.forbidden) {
          rethrow;
        }
        response = await client.get<dynamic>(
          '/droplets',
          queryParameters: {'per_page': 1},
          options: requestOptions,
        );
      }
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

  Future<GenericResult<List<DigitalOceanLocation>>>
  getAvailableLocations() async {
    List<DigitalOceanLocation> locations = [];

    final Dio client = await getClient();
    try {
      locations = await _getAllPages(
        client: client,
        path: '/regions',
        resourceKey: 'regions',
        parseItem: DigitalOceanLocation.fromJson,
      );
    } catch (e) {
      return GenericResult(data: [], success: false, message: e.toString());
    } finally {
      close(client);
    }

    return GenericResult(data: locations, success: true);
  }

  Future<GenericResult<List<DigitalOceanServerType>>>
  getAvailableServerTypes() async {
    List<DigitalOceanServerType> types = [];

    final Dio client = await getClient();
    try {
      types = await _getAllPages(
        client: client,
        path: '/sizes',
        resourceKey: 'sizes',
        parseItem: DigitalOceanServerType.fromJson,
      );
    } catch (e) {
      return GenericResult(data: [], success: false, message: e.toString());
    } finally {
      close(client);
    }

    return GenericResult(data: types, success: true);
  }

  Future<GenericResult<void>> powerOn(final int serverId) async {
    final Dio client = await getClient();
    try {
      await client.post(
        '/droplets/$serverId/actions',
        data: {'type': 'power_on'},
      );
    } catch (e) {
      return GenericResult(success: false, data: null, message: e.toString());
    } finally {
      close(client);
    }

    return GenericResult(success: true, data: null);
  }

  Future<GenericResult<void>> restart(final int serverId) async {
    final Dio client = await getClient();
    try {
      await client.post(
        '/droplets/$serverId/actions',
        data: {'type': 'reboot'},
      );
    } catch (e) {
      return GenericResult(success: false, data: null, message: e.toString());
    } finally {
      close(client);
    }

    return GenericResult(success: true, data: null);
  }

  Future<GenericResult<List<DigitalOceanVolume>>> getVolumes({
    final String? status,
  }) async {
    List<DigitalOceanVolume> volumes = [];

    final Dio client = await getClient();
    try {
      volumes = await _getAllPages(
        client: client,
        path: '/volumes',
        resourceKey: 'volumes',
        parseItem: DigitalOceanVolume.fromJson,
        queryParameters: {'status': status},
      );
    } catch (e) {
      return GenericResult(data: [], success: false, message: e.toString());
    } finally {
      client.close();
    }

    return GenericResult(data: volumes, success: true);
  }

  Future<List<T>> _getAllPages<T>({
    required final Dio client,
    required final String path,
    required final String resourceKey,
    required final T Function(Map<String, dynamic>) parseItem,
    final Map<String, dynamic>? queryParameters,
  }) => getAllPages((final page) async {
    final response = await client.get<dynamic>(
      path,
      queryParameters: {...?queryParameters, 'page': page, 'per_page': 200},
    );
    final data = response.data as Map<String, dynamic>;
    final rawItems = data[resourceKey] as List<dynamic>;
    return PaginatedPage(
      items: rawItems
          .map((final item) => parseItem(item as Map<String, dynamic>))
          .toList(),
      nextPage: _getNextPage(data),
    );
  });

  int? _getNextPage(final Map<String, dynamic> data) {
    final rawLinks = data['links'];
    if (rawLinks == null) {
      return null;
    }
    final links = rawLinks as Map<String, dynamic>;
    final rawPages = links['pages'];
    if (rawPages == null) {
      return null;
    }
    final pages = rawPages as Map<String, dynamic>;
    final next = pages['next'];
    if (next == null) {
      return null;
    }
    if (next is! String) {
      throw const FormatException(
        'DigitalOcean returned an invalid next page.',
      );
    }
    final nextPage = int.tryParse(
      Uri.parse(next).queryParameters['page'] ?? '',
    );
    if (nextPage == null) {
      throw const FormatException(
        'DigitalOcean returned an invalid next page.',
      );
    }
    return nextPage;
  }

  Future<ResourceCreationResult<DigitalOceanVolume>> createVolume({
    required final int gb,
    required final String region,
  }) async {
    DigitalOceanVolume? volume;
    String? volumeId;
    Response? createVolumeResponse;
    final Dio client = await getClient();
    try {
      await Future.delayed(const Duration(seconds: 6));

      createVolumeResponse = await client.post(
        '/volumes',
        data: {
          'size_gigabytes': gb,
          'name': 'volume${StringGenerators.storageName()}',
          'labels': {'labelkey': 'value'},
          'region': region,
          'filesystem_type': 'ext4',
        },
      );
      final rawVolume = createVolumeResponse.data['volume'];
      final rawVolumeId = rawVolume?['id'];
      if (rawVolumeId is String) {
        volumeId = rawVolumeId;
      }
      volume = DigitalOceanVolume.fromJson(rawVolume);
    } catch (e) {
      if (e is DioException) {
        createVolumeResponse ??= e.response;
      }
      return ResourceCreationResult(
        data: null,
        success: false,
        outcome: resourceCreationOutcomeForStatus(
          createVolumeResponse?.statusCode,
        ),
        resourceId: volumeId,
        code: createVolumeResponse?.statusCode,
        message: e.toString(),
      );
    } finally {
      client.close();
    }

    final outcome = resourceCreationOutcomeForStatus(
      createVolumeResponse.statusCode,
    );
    return ResourceCreationResult(
      data: volume,
      success: outcome == ResourceCreationOutcome.confirmed,
      outcome: outcome,
      resourceId: volumeId,
      code: createVolumeResponse.statusCode,
      message: createVolumeResponse.statusMessage,
    );
  }

  Future<GenericResult<bool>> attachVolume({
    required final String uuid,
    required final int serverId,
    required final String region,
  }) async {
    bool success = false;

    Response? attachVolumeResponse;
    final Dio client = await getClient();
    try {
      attachVolumeResponse = await client.post(
        '/volumes/$uuid/actions',
        data: {'type': 'attach', 'region': region, 'droplet_id': serverId},
      );
      final status = attachVolumeResponse.data['action']['status'].toString();
      success = status != 'error' && status != 'errored';
    } catch (e) {
      return GenericResult(data: false, success: false, message: e.toString());
    } finally {
      close(client);
    }

    return GenericResult(
      data: success,
      success: true,
      code: attachVolumeResponse.statusCode,
      message: attachVolumeResponse.statusMessage,
    );
  }

  Future<GenericResult<bool>> detachVolume({
    required final String uuid,
    required final int serverId,
    required final String region,
  }) async {
    bool success = false;

    final Response detachVolumeResponse;
    final Dio client = await getClient();
    try {
      detachVolumeResponse = await client.post(
        '/volumes/$uuid/actions',
        data: {'type': 'detach', 'droplet_id': serverId, 'region': region},
      );
      final status = detachVolumeResponse.data['action']['status'].toString();
      success = status != 'error' && status != 'errored';
    } catch (e) {
      return GenericResult(data: false, success: false, message: e.toString());
    } finally {
      client.close();
    }

    return GenericResult(data: success, success: true);
  }

  Future<GenericResult<void>> deleteVolume(final String uuid) async {
    final Dio client = await getClient();
    try {
      await client.delete('/volumes/$uuid');
    } catch (e) {
      final status = e is DioException ? e.response?.statusCode : null;
      return GenericResult(
        success: status == 404,
        data: null,
        code: status,
        message: status == 404 ? null : e.toString(),
      );
    } finally {
      client.close();
    }

    return GenericResult(data: null, success: true);
  }

  Future<GenericResult<bool>> resizeVolume({
    required final String uuid,
    required final int gb,
    required final String region,
  }) async {
    bool success = false;

    final Response resizeVolumeResponse;
    final Dio client = await getClient();
    try {
      resizeVolumeResponse = await client.post(
        '/volumes/$uuid/actions',
        data: {'type': 'resize', 'size_gigabytes': gb, 'region': region},
      );
      success =
          resizeVolumeResponse.data['action']['status'].toString() != 'error';
    } catch (e) {
      return GenericResult(data: false, success: false, message: e.toString());
    } finally {
      client.close();
    }

    return GenericResult(data: success, success: true);
  }

  Future<GenericResult<List>> getMetricsCpu(
    final int serverId,
    final DateTime start,
    final DateTime end,
  ) async {
    List metrics = [];

    final Dio client = await getClient();
    try {
      final Response response = await client.get(
        '/monitoring/metrics/droplet/cpu',
        queryParameters: {
          'start': '${(start.microsecondsSinceEpoch / 1000000).round()}',
          'end': '${(end.microsecondsSinceEpoch / 1000000).round()}',
          'host_id': '$serverId',
        },
      );
      metrics = response.data['data']['result'];
    } catch (e) {
      return GenericResult(success: false, data: [], message: e.toString());
    } finally {
      close(client);
    }

    return GenericResult(success: true, data: metrics);
  }

  Future<GenericResult<List>> getMetricsBandwidth({
    required final int serverId,
    required final DateTime start,
    required final DateTime end,
    required final bool isInbound,
  }) async {
    List metrics = [];

    final Dio client = await getClient();
    try {
      final Response response = await client.get(
        '/monitoring/metrics/droplet/bandwidth',
        queryParameters: {
          'start': '${(start.microsecondsSinceEpoch / 1000000).round()}',
          'end': '${(end.microsecondsSinceEpoch / 1000000).round()}',
          'host_id': '$serverId',
          'interface': 'public',
          'direction': isInbound ? 'inbound' : 'outbound',
        },
      );
      metrics = response.data['data']['result'][0]['values'];
    } catch (e) {
      return GenericResult(success: false, data: [], message: e.toString());
    } finally {
      close(client);
    }

    return GenericResult(success: true, data: metrics);
  }
}
