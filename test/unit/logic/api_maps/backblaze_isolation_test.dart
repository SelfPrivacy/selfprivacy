import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/backblaze.dart';
import 'package:selfprivacy/logic/forms/checks/credential_validation_result.dart';

import '../../../helpers/fixtures/backup_fixtures.dart';
import '../../../helpers/fixtures/credential_fixtures.dart';
import '../../../helpers/fixtures/json_fixture.dart';

void main() {
  setUp(() => getIt.registerSingleton<ConsoleModel>(ConsoleModel()));
  tearDown(getIt.reset);

  for (final missing in ['writeKeys', 'writeBuckets', 'listBuckets']) {
    test('a valid key without $missing cannot provision storage', () async {
      final requests = <String>[];
      final api = BackblazeApi(
        tokenId: 'test-id',
        token: 'test-key',
        clientFactory: (final options) => Dio(options)
          ..interceptors.add(
            InterceptorsWrapper(
              onRequest: (final request, final handler) {
                requests.add(request.path);
                handler.resolve(
                  Response<dynamic>(
                    requestOptions: request,
                    statusCode: 200,
                    data: {
                      ...loadJsonFixture(
                        'backups_providers/backblaze/account.json',
                      ),
                      'allowed': {
                        'capabilities': [
                          'listBuckets',
                          'writeBuckets',
                          'writeKeys',
                        ]..remove(missing),
                      },
                    },
                  ),
                );
              },
            ),
          ),
      );
      final validation = await api.isApiTokenValid('encoded');
      expect(validation.code, 200);
      expect(
        CredentialValidationResult.fromAuthentication(validation),
        isA<CredentialValidationNoAccess>(),
      );
      final result = await api.createBucket('test-bucket');
      expect(result.success, isFalse);
      expect(result, isA<InsufficientPermissions<String>>());
      expect(requests, everyElement(endsWith('b2_authorize_account')));
    });
  }

  test(
    'bucket and key requests use the authorized account, not the key ID',
    () async {
      final requests = <RequestOptions>[];
      final bucket = loadJsonFixture('backups_providers/backblaze/bucket.json');
      final api = BackblazeApi(
        tokenId: 'application-key-id',
        token: 'application-key-secret',
        clientFactory: (final options) => Dio(options)
          ..interceptors.add(
            InterceptorsWrapper(
              onRequest: (final request, final handler) {
                requests.add(request);
                final data = switch (request.uri.path.split('/').last) {
                  'b2_authorize_account' => loadJsonFixture(
                    'backups_providers/backblaze/account.json',
                  ),
                  'b2_create_key' => loadJsonFixture(
                    'backups_providers/backblaze/key.json',
                  ),
                  'b2_list_buckets' => {
                    'buckets': [bucket],
                  },
                  _ => bucket,
                };
                handler.resolve(
                  Response<dynamic>(
                    requestOptions: request,
                    statusCode: 200,
                    data: data,
                  ),
                  true,
                );
              },
            ),
          ),
      );
      expect(
        (await api.createBucket('selfprivacy-example-backups')).data,
        'bucket-test',
      );
      expect(
        (await api.createKey('bucket-test')).data.applicationKeyId,
        'restricted-key-id',
      );
      await api.fetchBucket(aBackupsCredential(), aBackupConfiguration());
      final accountRequests = requests
          .where(
            (final request) => !request.path.endsWith('b2_authorize_account'),
          )
          .toList();
      expect(accountRequests, hasLength(3));
      for (final request in accountRequests) {
        final arguments = request.method == 'GET'
            ? request.queryParameters
            : request.data as Map;
        expect(arguments['accountId'], 'authorized-account');
        expect(request.headers['Authorization'], 'test-auth-token');
      }
      final console = getIt<ConsoleModel>().logs
          .map((final entry) => entry.content)
          .join('\n');
      expect(console, isNot(contains('restricted-key-secret')));
    },
  );
}
