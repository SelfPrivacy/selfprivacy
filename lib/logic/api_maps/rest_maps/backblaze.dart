// ignore_for_file: avoid_dynamic_calls

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:selfprivacy/logic/api_maps/generic_result.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/rest_api_map.dart';
import 'package:selfprivacy/logic/models/backup.dart';
import 'package:selfprivacy/logic/models/hive/backblaze_bucket.dart';
import 'package:selfprivacy/logic/models/hive/backups_credential.dart';

export 'package:selfprivacy/logic/api_maps/generic_result.dart';

class BackblazeApiAuth {
  BackblazeApiAuth({
    required this.accountId,
    required this.authorizationToken,
    required this.apiUrl,
    required this.canConfigureBackups,
    this.bucketId,
  });

  final String accountId;
  final String authorizationToken;
  final String apiUrl;
  final bool canConfigureBackups;
  final String? bucketId;
}

class BackblazeApplicationKey {
  BackblazeApplicationKey({
    required this.applicationKeyId,
    required this.applicationKey,
  });

  final String applicationKeyId;
  final String applicationKey;
}

class BackblazeApi extends RestApiMap {
  BackblazeApi({
    this.token = '',
    this.tokenId = '',
    this.isWithToken = true,
    super.clientFactory,
  }) : assert(
         !isWithToken || token.isNotEmpty && tokenId.isNotEmpty,
         'Backblaze API requires token and tokenId to be set when isWithToken is true.',
       );

  @override
  bool isWithToken;

  final String token;
  final String tokenId;

  @override
  BaseOptions get options {
    final BaseOptions options = BaseOptions(
      baseUrl: rootAddress,
      contentType: Headers.jsonContentType,
      responseType: .json,
    );
    if (isWithToken) {
      final encodedApiKey = encodedBackblazeKey(tokenId, token);
      options.headers = {'Authorization': 'Basic $encodedApiKey'};
    }

    if (validateStatus != null) {
      options.validateStatus = validateStatus!;
    }

    return options;
  }

  @override
  String rootAddress = 'https://api.backblazeb2.com/b2api/v2/';

  String apiPrefix = '/b2api/v2';

  static bool _canConfigureBackups(Map<String, dynamic> allowed) {
    final capabilities = allowed['capabilities'];
    return capabilities is List &&
        allowed['bucketId'] == null &&
        allowed['namePrefix'] == null &&
        const [
          'listBuckets',
          'writeBuckets',
          'writeKeys',
        ].every(capabilities.contains);
  }

  Future<BackblazeApiAuth> getAuthorizationToken() async {
    if (token.isEmpty || tokenId.isEmpty) {
      throw Exception('Backblaze credential is null');
    }
    final client = await getClient(sensitive: true);
    try {
      final encodedApiKey = encodedBackblazeKey(tokenId, token);
      final response = await client.get(
        'b2_authorize_account',
        options: Options(headers: {'Authorization': 'Basic $encodedApiKey'}),
      );
      if (response.statusCode != HttpStatus.ok) {
        throw Exception('code: ${response.statusCode}');
      }
      final allowed = response.data['allowed'] as Map<String, dynamic>?;
      return BackblazeApiAuth(
        accountId: response.data['accountId'] as String,
        authorizationToken: response.data['authorizationToken'] as String,
        apiUrl: response.data['apiUrl'] as String,
        bucketId: allowed?['bucketId'] as String?,
        canConfigureBackups: allowed != null && _canConfigureBackups(allowed),
      );
    } finally {
      close(client);
    }
  }

  Future<GenericResult<bool>> isApiTokenValid(String encodedApiKey) async {
    final client = await getClient(sensitive: true);
    try {
      final response = await client.get<dynamic>(
        'b2_authorize_account',
        options: Options(
          followRedirects: false,
          validateStatus: (status) =>
              status == HttpStatus.ok || status == HttpStatus.unauthorized,
          headers: {'Authorization': 'Basic $encodedApiKey'},
        ),
      );
      if (response.statusCode == HttpStatus.unauthorized) {
        return GenericResult(
          success: true,
          data: false,
          code: response.statusCode,
        );
      }
      final data = response.data;
      final allowed = data is Map<String, dynamic> ? data['allowed'] : null;
      if (allowed is! Map<String, dynamic> ||
          allowed['capabilities'] is! List) {
        return GenericResult(
          success: false,
          data: false,
          code: response.statusCode,
        );
      }
      if (!_canConfigureBackups(allowed)) {
        return InsufficientPermissions(data: false, code: response.statusCode);
      }
      return GenericResult(
        success: true,
        data: true,
        code: response.statusCode,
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

  Future<GenericResult<List<String>>> getBucketNames(
    BackblazeApiAuth auth,
  ) async {
    final endpoint = Uri.parse(auth.apiUrl);
    if (endpoint.scheme != 'https' ||
        !endpoint.host.endsWith('.backblazeb2.com') ||
        endpoint.userInfo.isNotEmpty) {
      throw const FormatException('Backblaze returned an invalid API URL.');
    }
    final client = await getClient();
    try {
      final response = await client.postUri<Map<String, dynamic>>(
        endpoint.resolve('$apiPrefix/b2_list_buckets'),
        data: {
          'accountId': auth.accountId,
          'bucketTypes': ['all'],
          if (auth.bucketId case final String bucketId) 'bucketId': bucketId,
        },
        options: Options(headers: {'Authorization': auth.authorizationToken}),
      );
      final buckets = response.data?['buckets'] as List<dynamic>;
      return GenericResult(
        success: true,
        data: buckets
            .cast<Map<String, dynamic>>()
            .map((bucket) => bucket['bucketName'] as String)
            .toList(),
      );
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

  // Create bucket
  Future<GenericResult<String>> createBucket(String bucketName) async {
    final BackblazeApiAuth auth = await getAuthorizationToken();
    if (!auth.canConfigureBackups) {
      return InsufficientPermissions(data: '');
    }
    final Dio client = await getClient();
    client.options.baseUrl = auth.apiUrl;
    final response = await client.post(
      '$apiPrefix/b2_create_bucket',
      data: {
        'accountId': auth.accountId,
        'bucketName': bucketName,
        'bucketType': 'allPrivate',
        'lifecycleRules': [
          {
            'daysFromHidingToDeleting': 30,
            'daysFromUploadingToHiding': null,
            'fileNamePrefix': '',
          },
        ],
      },
      options: Options(headers: {'Authorization': auth.authorizationToken}),
    );
    close(client);
    if (response.statusCode == HttpStatus.ok) {
      return GenericResult(
        data: response.data['bucketId'] as String,
        success: true,
      );
    } else {
      return GenericResult(
        data: '',
        success: false,
        message: 'code: ${response.statusCode}, ${response.data}',
      );
    }
  }

  // Create a limited capability key with access to the given bucket
  Future<GenericResult<BackblazeApplicationKey>> createKey(
    String bucketId,
  ) async {
    final BackblazeApiAuth auth = await getAuthorizationToken();
    final Dio client = await getClient(sensitive: true);
    client.options.baseUrl = auth.apiUrl;
    final response = await client.post(
      '$apiPrefix/b2_create_key',
      data: {
        'accountId': auth.accountId,
        'bucketId': bucketId,
        'capabilities': ['listBuckets', 'listFiles', 'readFiles', 'writeFiles'],
        'keyName': 'selfprivacy-restricted-server-key',
      },
      options: Options(headers: {'Authorization': auth.authorizationToken}),
    );
    close(client);
    if (response.statusCode == HttpStatus.ok) {
      return GenericResult(
        success: true,
        data: BackblazeApplicationKey(
          applicationKeyId: response.data['applicationKeyId'] as String,
          applicationKey: response.data['applicationKey'] as String,
        ),
      );
    } else {
      return GenericResult(
        success: false,
        data: BackblazeApplicationKey(applicationKeyId: '', applicationKey: ''),
        message: 'code: ${response.statusCode}, ${response.data}',
      );
    }
  }

  Future<GenericResult<BackblazeBucket?>> fetchBucket(
    BackupsCredential credentials,
    BackupConfiguration configuration,
  ) async {
    BackblazeBucket? bucket;
    final BackblazeApiAuth auth = await getAuthorizationToken();
    final Dio client = await getClient();
    client.options.baseUrl = auth.apiUrl;
    final response = await client.get(
      '$apiPrefix/b2_list_buckets',
      queryParameters: {'accountId': auth.accountId},
      options: Options(headers: {'Authorization': auth.authorizationToken}),
    );
    close(client);
    if (response.statusCode == HttpStatus.ok) {
      final buckets = response.data['buckets'] as List<Object?>;
      for (final rawBucket in buckets.cast<Map<String, dynamic>>()) {
        if (rawBucket['bucketId'] == configuration.locationId) {
          bucket = BackblazeBucket(
            bucketId: rawBucket['bucketId'] as String,
            bucketName: rawBucket['bucketName'] as String,
            encryptionKey: configuration.encryptionKey,
            applicationKeyId: '',
            applicationKey: '',
          );
        }
      }
      return GenericResult(success: bucket != null, data: bucket);
    } else {
      return GenericResult(
        success: false,
        data: null,
        message: 'code: ${response.statusCode}, ${response.data}',
      );
    }
  }
}
