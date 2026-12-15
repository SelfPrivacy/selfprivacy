import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:mocktail/mocktail.dart';
import 'package:selfprivacy/config/hive_config.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/server_api/server_api.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/server_api/server_mutation_result.dart';
import 'package:selfprivacy/logic/connection/lifecycle/token_rotation.dart';
import 'package:selfprivacy/logic/connection/server_connection_hub.dart';
import 'package:selfprivacy/logic/get_it/resources_model.dart';
import 'package:selfprivacy/logic/models/provider_credential_reference.dart';
import 'package:selfprivacy/logic/models/server_basic_info.dart';
import 'package:selfprivacy/logic/operations/operation_queue.dart';

import '../../../fakes/hive/in_memory_hive.dart';
import '../../../helpers/fixtures/backup_fixtures.dart';
import '../../../helpers/fixtures/credential_fixtures.dart';
import '../../../helpers/fixtures/server_fixtures.dart';

class _Box extends Mock implements Box {}

class _Api extends Mock implements ServerApi {}

void main() {
  late Box realBox;
  late _Box box;
  late ResourcesModel resources;
  Completer<void>? held;
  setUp(() async {
    await setUpInMemoryHive();
    realBox = await Hive.openBox(BNames.resourcesBox);
    box = _Box();
    held = null;
    when(
      () => box.get(any(), defaultValue: any(named: 'defaultValue')),
    ).thenAnswer(
      (final call) => realBox.get(
        call.positionalArguments.single,
        defaultValue: call.namedArguments[#defaultValue],
      ),
    );
    when(() => box.put(any(), any())).thenAnswer((final call) async {
      await held?.future;
      await realBox.put(
        call.positionalArguments[0],
        call.positionalArguments[1],
      );
    });
    when(() => box.putAll(any())).thenAnswer((final call) async {
      await realBox.putAll(
        call.positionalArguments.single as Map<dynamic, dynamic>,
      );
    });
    when(box.flush).thenAnswer((_) => realBox.flush());
    when(box.clear).thenAnswer((_) => realBox.clear());
    when(box.compact).thenAnswer((_) => realBox.compact());
    resources = ResourcesModel(box: box)..init();
    await resources.addServer(aServer());
  });
  tearDown(() async {
    if (held != null && !held!.isCompleted) {
      held!.complete();
    }
    await resources.dispose();
    await tearDownInMemoryHive();
  });

  test('reset waits for owned writes before clearing storage', () async {
    held = Completer<void>();
    final saving = resources.updateServerByUuid(
      aServer(hostingDetails: aServerHostingDetails(apiToken: 'replacement')),
    );
    await pumpEventQueue();
    final clearing = resources.clear();
    await pumpEventQueue();
    expect(resources.servers, isEmpty);
    verifyNever(box.clear);
    held!.complete();
    await Future.wait([saving, clearing]);
    expect(realBox.get(BNames.servers), isNull);
  });

  test('disposal waits for persistence before closing notifications', () async {
    held = Completer<void>();
    final saving = resources.updateServerByUuid(
      aServer(hostingDetails: aServerHostingDetails(apiToken: 'replacement')),
    );
    await pumpEventQueue();
    var disposed = false;
    final disposing = resources.dispose().then((_) => disposed = true);
    await pumpEventQueue();
    expect(disposed, isFalse);
    held!.complete();
    await saving;
    await disposing;
    expect(disposed, isTrue);
  });

  test('a failed removal flush restores the saved credential', () async {
    final credential = aServerProviderCredential();
    final reference = (
      kind: ProviderCredentialKind.hosting,
      uuid: credential.uuid,
    );
    await resources.saveProviderCredential(credential);
    var flushes = 0;
    when(box.flush).thenAnswer((_) async {
      if (flushes++ == 0) {
        throw StateError('Storage flush failed');
      }
      await realBox.flush();
    });

    await expectLater(
      resources.removeProviderCredential(reference),
      throwsStateError,
    );

    expect(resources.providerCredential(reference), same(credential));
    final reloaded = ResourcesModel(box: realBox)..init();
    addTearDown(reloaded.dispose);
    expect(reloaded.providerCredential(reference), isNotNull);
  });

  test(
    'a bucket write rechecks its owner after queued server persistence',
    () async {
      final server = resources.servers.single;
      final bucket = aBackblazeBucket();
      await resources.setBackblazeBucket(server.uuid, bucket);
      held = Completer<void>();
      final saving = resources.updateServerByUuid(server);
      var attached = true;
      final savingBucket = resources.setBackblazeBucket(
        server.uuid,
        bucket.copyWith(bucketId: 'replacement'),
        canSave: (final current) => attached && identical(current, bucket),
      );
      await pumpEventQueue();
      attached = false;
      held!.complete();

      await saving;
      expect(await savingBucket, isFalse);
      expect(resources.backblazeBucketFor(server.uuid), same(bucket));
    },
  );

  test(
    'a failed hosting attachment restores the original server and key',
    () async {
      final original = resources.servers.single;
      final credential = aServerProviderCredential();
      await resources.saveProviderCredential(credential);
      final selected = ServerBasicInfo(
        providerId: '42',
        name: 'confirmed',
        reverseDns: 'other.example',
        ip: '203.0.113.42',
        created: DateTime.utc(2025),
        location: 'fsn1',
      );
      var failNextFlush = true;
      when(box.flush).thenAnswer((_) async {
        if (failNextFlush) {
          failNextFlush = false;
          throw StateError('Storage flush failed');
        }
        await realBox.flush();
      });

      Future<void> attach() => resources.attachServerProviderCredential(
        server: original,
        credential: credential,
        selectedServer: selected,
      );

      await expectLater(attach(), throwsStateError);

      expect(resources.servers.single, same(original));
      final beforeRetry = ResourcesModel(box: realBox)..init();
      addTearDown(beforeRetry.dispose);
      expect(beforeRetry.servers.single.hostingDetails.providerId, '1');
      expect(
        beforeRetry.serverProviderCredentials.single.associatedServerUuids,
        isEmpty,
      );

      await attach();

      final afterRetry = ResourcesModel(box: realBox)..init();
      addTearDown(afterRetry.dispose);
      expect(afterRetry.servers.single.hostingDetails.providerId, '42');
      expect(afterRetry.servers.single.hostingDetails.apiToken, 'api-token');
      expect(
        afterRetry.serverProviderCredentials.single.associatedServerUuids,
        [original.uuid],
      );
      await expectLater(attach(), throwsStateError);
    },
  );

  test(
    'a rotation during hosting attachment preserves the new server ID',
    () async {
      final server = resources.servers.single;
      final credential = aServerProviderCredential();
      await resources.saveProviderCredential(credential);
      final api = _Api();
      when(api.refreshDeviceApiToken).thenAnswer(
        (_) async => ServerMutationResult(
          outcome: ServerMutationOutcome.confirmed,
          payload: const ServerMutationPayload.available('replacement'),
        ),
      );
      final hub = ServerConnectionHub(
        resourcesModel: resources,
        createApi: (_, _, _) => api,
      );
      addTearDown(hub.dispose);
      final flushing = Completer<void>();
      final resume = Completer<void>();
      when(box.flush).thenAnswer((_) async {
        if (!flushing.isCompleted) {
          flushing.complete();
          await resume.future;
        }
        await realBox.flush();
      });
      final attach = resources.attachServerProviderCredential(
        server: server,
        credential: credential,
        selectedServer: ServerBasicInfo(
          providerId: '42',
          name: 'confirmed',
          reverseDns: 'other.example',
          ip: '203.0.113.42',
          created: DateTime.utc(2025),
          location: 'fsn1',
        ),
      );

      await flushing.future;
      final rotation = hub.active!.rotateToken();
      try {
        await pumpEventQueue();
        verify(api.refreshDeviceApiToken).called(1);
      } finally {
        resume.complete();
        await attach;
      }
      expect(await rotation, RotationOutcome.succeeded);

      final reloaded = ResourcesModel(box: realBox)..init();
      addTearDown(reloaded.dispose);
      expect(reloaded.servers.single.hostingDetails.providerId, '42');
      expect(reloaded.servers.single.hostingDetails.apiToken, 'replacement');
      expect(reloaded.serverProviderCredentials.single.associatedServerUuids, [
        server.uuid,
      ]);
    },
  );

  test(
    'a failed credential save keeps the wizard at the credential step',
    () async {
      await Hive.openBox(BNames.wizardDataBox);
      final wizard = WizardDataModel()..init();
      var failNextFlush = true;
      when(box.flush).thenAnswer((_) async {
        if (failNextFlush) {
          failNextFlush = false;
          throw StateError('Storage flush failed');
        }
        await realBox.flush();
      });

      final credential = aDnsProviderCredential();
      await expectLater(
        resources.addDnsProviderToken(
          credential,
          prepareInstallation: () =>
              wizard.setDnsProviderCredential(credential),
        ),
        throwsStateError,
      );

      expect(wizard.serverInstallation?.dnsProviderCredential, isNull);
      expect(resources.dnsProviderCredentials, isEmpty);
    },
  );

  test(
    'reset during a failed token save keeps the replacement quarantined',
    () async {
      final api = _Api();
      when(api.refreshDeviceApiToken).thenAnswer(
        (_) async => ServerMutationResult(
          outcome: ServerMutationOutcome.confirmed,
          payload: const ServerMutationPayload.available('replacement'),
        ),
      );
      final hub = ServerConnectionHub(
        resourcesModel: resources,
        createApi: (_, _, _) => api,
      );
      addTearDown(hub.dispose);
      held = Completer<void>();
      final rotation = hub.active!.rotateToken();
      await pumpEventQueue();
      expect(resources.servers.single.hostingDetails.apiToken, 'replacement');
      hub.clear();
      expect(await rotation, RotationOutcome.detached);
      held!.completeError(StateError('storage unavailable'));
      await pumpEventQueue();
      hub.resume();
      var dispatched = false;
      await hub.active!.run(
        OperationKind.manageUsers,
        (_) async => dispatched = true,
      );
      expect(dispatched, isFalse);
      expect(hub.active!.canRead, isFalse);
      expect(hub.active!.rotation.status, RotationStatus.suppressed);
      held = null;
      await resources.updateServerByUuid(
        aServer(
          hostingDetails: aServerHostingDetails(apiToken: 'manually-replaced'),
        ),
      );
      await hub.active!.run(
        OperationKind.manageUsers,
        (_) async => dispatched = true,
      );
      expect(dispatched, isTrue);
      expect(hub.active!.canRead, isTrue);
    },
  );

  test('a completed token save cannot resume a reset session', () async {
    final api = _Api();
    when(api.refreshDeviceApiToken).thenAnswer(
      (_) async => ServerMutationResult(
        outcome: ServerMutationOutcome.confirmed,
        payload: const ServerMutationPayload.available('replacement'),
      ),
    );
    final hub = ServerConnectionHub(
      resourcesModel: resources,
      createApi: (_, _, _) => api,
    );
    addTearDown(hub.dispose);
    held = Completer<void>();
    final saved = resources.statusStream.firstWhere(
      (final event) => event is ChangedServers,
    );
    final rotation = hub.active!.rotateToken();
    await pumpEventQueue();
    hub.clear();
    expect(await rotation, RotationOutcome.detached);
    held!.complete();
    await saved;
    await pumpEventQueue();
    expect(hub.active, isNull);
    expect(resources.servers.single.hostingDetails.apiToken, 'replacement');
    hub.resume();
    expect(hub.active, isNotNull);
  });

  for (final remove in [true, false]) {
    test(
      'a held rotation save cannot overwrite ${remove ? 'removal' : 'a newer binding'}',
      () async {
        final api = _Api();
        when(api.refreshDeviceApiToken).thenAnswer(
          (_) async => ServerMutationResult(
            outcome: ServerMutationOutcome.confirmed,
            payload: const ServerMutationPayload.available('replacement'),
          ),
        );
        final hub = ServerConnectionHub(
          resourcesModel: resources,
          createApi: (_, _, _) => api,
        );
        addTearDown(hub.dispose);
        held = Completer<void>();
        final rotation = hub.active!.rotateToken();
        await pumpEventQueue();
        final newer = remove
            ? resources.removeServer(resources.servers.single)
            : resources.updateServerByUuid(
                aServer(
                  hostingDetails: aServerHostingDetails(
                    apiToken: 'newer-token',
                  ),
                ),
              );
        held!.complete();
        await newer;
        await rotation;
        final persisted = realBox.get(BNames.servers) as List;
        if (remove) {
          expect(persisted, isEmpty);
          expect(hub.active, isNull);
        } else {
          expect(
            resources.servers.single.hostingDetails.apiToken,
            'newer-token',
          );
          final reloaded = ResourcesModel(box: realBox)..init();
          expect(
            reloaded.servers.single.hostingDetails.apiToken,
            'newer-token',
          );
          await reloaded.dispose();
        }
      },
    );
  }
}
