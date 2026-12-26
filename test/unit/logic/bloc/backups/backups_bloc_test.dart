import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pub_semver/pub_semver.dart';
import 'package:selfprivacy/config/connection_blocs.dart';
import 'package:selfprivacy/config/hive_config.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/schema/backups.graphql.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/schema/services.graphql.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/server_api/server_api.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/server_api/server_mutation_result.dart';
import 'package:selfprivacy/logic/bloc/backups/backups_bloc.dart';
import 'package:selfprivacy/logic/connection/server_connection.dart';
import 'package:selfprivacy/logic/connection/server_connection_hub.dart';
import 'package:selfprivacy/logic/cubit/client_jobs/operations_cubit.dart';
import 'package:selfprivacy/logic/get_it/resources_model.dart';
import 'package:selfprivacy/logic/models/backup.dart';
import 'package:selfprivacy/logic/models/hive/backblaze_bucket.dart';
import 'package:selfprivacy/logic/models/initialize_repository_input.dart';
import 'package:selfprivacy/logic/models/json/server_job.dart';
import 'package:selfprivacy/logic/models/provider_credential_reference.dart';
import 'package:selfprivacy/logic/models/service.dart';
import 'package:selfprivacy/logic/operations/operation_queue.dart';
import 'package:selfprivacy/logic/providers/backups_providers/backups_provider.dart';
import 'package:selfprivacy/ui/organisms/modals/backups/change_period_modal.dart';

import '../../../../fakes/hive/in_memory_hive.dart';
import '../../../../helpers/fixtures/backup_fixtures.dart';
import '../../../../helpers/fixtures/credential_fixtures.dart';
import '../../../../helpers/fixtures/json_fixture.dart';
import '../../../../helpers/fixtures/server_fixtures.dart';
import '../../../../helpers/operation_fixture.dart';
import '../../../../helpers/widget_harness.dart';

class _Api extends Mock implements ServerApi {}

class _Box extends Mock implements Box {}

class _Resources extends Mock implements ResourcesModel {}

class _Provider extends Mock implements BackupsProvider {}

class _Input extends Fake implements InitializeRepositoryInput {}

void main() {
  setUpAll(() async {
    await setUpWidgetTestHarness();
    registerFallbackValue(_Input());
    registerFallbackValue(aBackblazeBucket());
    registerFallbackValue((final BackblazeBucket? _) => true);
    registerFallbackValue(aBackupConfiguration().autobackupQuotas);
    registerFallbackValue((
      kind: ProviderCredentialKind.backups,
      uuid: 'fixture',
    ));
  });

  late _Api api;
  late _Resources resources;
  late _Provider provider;
  late List<String> messages;
  late BackblazeBucket? bucket;
  late ServerConnectionHub hub;
  late ServerConnection connection;
  late BackupsBloc bloc;
  late List<Service> services;

  Future<bool> saveBucket() => resources.setBackblazeBucket(
    connection.serverId,
    any(),
    canSave: any(named: 'canSave'),
  );

  Future<bool> removeBucket([final String? serverId]) =>
      resources.removeBackblazeBucket(
        serverId ?? connection.serverId,
        canRemove: any(named: 'canRemove'),
      );

  setUp(() {
    api = _Api();
    resources = _Resources();
    provider = _Provider();
    messages = [];
    bucket = aBackblazeBucket();
    hub = fixtureHub(api);
    connection = hub.active!;
    final fixtures = loadJsonFixture('graphql/domain_reads.json');
    connection.backups.configStore.push(aBackupConfiguration());
    connection.backups.store.push(
      List.unmodifiable(
        Query$AllBackupSnapshots.fromJson(
          fixtures['AllBackupSnapshots'] as Map<String, dynamic>,
        ).backup.allSnapshots.map(Backup.fromGraphQL),
      ),
    );
    services = Query$AllServices.fromJson(
      fixtures['AllServices'] as Map<String, dynamic>,
    ).services.allServices.map(Service.fromGraphQL).toList();
    when(() => resources.servers).thenReturn([aServer()]);
    when(
      () => resources.reserveProviderCredential(
        any<ProviderCredentialRef>(),
        any(),
      ),
    ).thenAnswer(
      (_) async => ProviderCredentialReservation(
        aBackupsCredential(),
        Future<void>.value,
      ),
    );
    when(
      () => resources.backblazeBucketFor(connection.serverId),
    ).thenAnswer((_) => bucket);
    when(saveBucket).thenAnswer((final call) async {
      bucket = call.positionalArguments[1] as BackblazeBucket;
      return true;
    });
    when(removeBucket).thenAnswer((_) async {
      bucket = null;
      return true;
    });
    bloc = createBackupsBloc(
      hub.active!,
      resources: resources,
      showMessage: messages.add,
      createProvider: (_) => provider,
    );
  });

  tearDown(() async {
    await bloc.close();
    hub.dispose();
  });

  test('background backup removal only clears its server bucket', () async {
    final secondBucket = aBackblazeBucket().copyWith(bucketId: 'second-bucket');
    when(
      () => resources.servers,
    ).thenReturn([aServer(), aServer(uuid: 'second')]);
    when(() => resources.statusStream).thenAnswer((_) => const Stream.empty());
    when(() => resources.backblazeBucketFor('second')).thenReturn(secondBucket);
    final local = ServerConnectionHub(
      resourcesModel: resources,
      createApi: (_, _, _) => api,
    );
    addTearDown(local.dispose);
    final original = local.active!;
    original.cache.setVersion(Version(3, 6, 0));
    original.backups.configStore.push(aBackupConfiguration());
    original.backups.store.push([]);
    final firstBloc = createBackupsBloc(
      original,
      resources: resources,
      showMessage: messages.add,
    );
    final response = Completer<ServerMutationResult<BackupConfiguration>>();
    when(api.removeRepository).thenAnswer((_) => response.future);
    await pumpEventQueue();
    firstBloc.add(const RemoveBackupsRepository());
    await pumpEventQueue();
    await local.selectServer('second');
    final closing = firstBloc.close();
    response.complete(
      ServerMutationResult(
        outcome: ServerMutationOutcome.confirmed,
        payload: ServerMutationPayload.available(
          aBackupConfiguration().copyWith(isInitialized: false),
        ),
      ),
    );
    await closing;
    await pumpEventQueue();
    verify(() => removeBucket(original.serverId)).called(1);
    verifyNever(() => removeBucket('second'));
    expect(resources.backblazeBucketFor('second'), same(secondBucket));
  });

  Future<void> ready({
    final bool initialized = true,
    final bool jobsLoaded = true,
  }) async {
    if (jobsLoaded) {
      connection.jobs.store.push(const []);
    }
    connection.backups.configStore.push(
      aBackupConfiguration().copyWith(isInitialized: initialized),
    );
    await pumpEventQueue();
    expect(
      bloc.state,
      initialized ? isA<BackupsInitialized>() : isA<BackupsUninitialized>(),
    );
  }

  for (final restore in [false, true]) {
    test('backup progress opens before dispatch: restore=$restore', () async {
      await ready();
      connection.operations.pause();
      final history = OperationsCubit(
        queue: connection.operations,
        remove: (_) async => true,
        showMessage: (_) {},
      );
      addTearDown(history.close);
      addTearDown(connection.operations.dispose);
      bloc.add(
        restore
            ? const RestoreBackup('snapshot', BackupRestoreStrategy.inplace)
            : CreateBackups([services.first]),
      );
      await pumpEventQueue();
      expect(history.state.operations.single.jobIds, isEmpty);
      expect(history.state.focusId, history.state.operations.single.id);
    });
  }

  test('backup initialization is not repeated by a replacement UI', () async {
    await ready(initialized: false);
    final response = Completer<ServerMutationResult<BackupConfiguration>>();
    when(
      () => api.initializeRepository(any()),
    ).thenAnswer((_) => response.future);
    bloc.add(InitializeBackupsRepository(aBackupsCredential()));
    await pumpEventQueue();
    final closing = bloc.close();
    bloc = createBackupsBloc(
      connection,
      resources: resources,
      showMessage: messages.add,
      createProvider: (_) => provider,
    );
    await pumpEventQueue();
    bloc.add(InitializeBackupsRepository(aBackupsCredential()));
    await pumpEventQueue();
    response.complete(
      ServerMutationResult(
        outcome: ServerMutationOutcome.confirmed,
        payload: ServerMutationPayload.available(aBackupConfiguration()),
      ),
    );
    await closing;
    await pumpEventQueue();
    verify(() => api.initializeRepository(any())).called(1);
    expect(bloc.state, isA<BackupsInitialized>());
  });

  testWidgets('an open backup period draft cannot cross a reset', (
    final tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.runAsync(ready);
    await pumpForTest(
      tester,
      BlocProvider.value(
        value: bloc,
        child: ChangeAutobackupsPeriodModal(scrollController: controller),
      ),
    );
    await tester.tap(find.byType(RadioListTile<Duration?>).at(1));
    await tester.pump();
    await tester.runAsync(() async {
      hub
        ..clear()
        ..resume();
      connection = hub.active!;
      connection.cache.setVersion(Version(3, 6, 0));
      connection.backups.store.push(const []);
      await pumpEventQueue();
      expect(bloc.state, isA<BackupsInitial>());
    });
    await tester.pump();
    when(
      () => api.setAutobackupPeriod(period: any(named: 'period')),
    ).thenAnswer(
      (_) async => ServerMutationResult(
        outcome: ServerMutationOutcome.confirmed,
        payload: ServerMutationPayload.available(aBackupConfiguration()),
      ),
    );
    await tester.runAsync(() async {
      await tester.tap(find.byType(FilledButton));
      await pumpEventQueue();
    });
    await tester.pump();
    verifyNever(() => api.setAutobackupPeriod(period: any(named: 'period')));
  });

  Future<void> dispatch(final BackupsEvent event) async {
    final settled = bloc.stream.firstWhere(
      (final state) => state is! BackupsBusy && state is! BackupsInitializing,
    );
    bloc.add(event);
    await settled;
    await pumpEventQueue();
  }

  testWidgets(
    'failed bucket persistence settles initialization without configuring the server',
    (final tester) async {
      await pumpForTest(tester, const SizedBox.shrink());
      await tester.runAsync(() async {
        bucket = null;
        await ready(initialized: false);
        when(() => provider.createStorage(any())).thenAnswer(
          (_) async => GenericResult(success: true, data: 'bucket-id'),
        );
        when(() => provider.createApplicationKey('bucket-id')).thenAnswer(
          (_) async =>
              GenericResult(success: true, data: aBackupsApplicationKey()),
        );
        when(saveBucket).thenThrow(Exception('secret-sentinel'));
        bloc.add(InitializeBackupsRepository(aBackupsCredential()));
        await pumpEventQueue();
        expect(bloc.state, isA<BackupsUninitialized>());
        verifyNever(() => api.initializeRepository(any()));
        expect(messages, contains('server_mutation.outcome_unknown'.tr()));
        expect(messages, isNot(contains('secret-sentinel')));
      });
    },
  );

  testWidgets(
    'a failed Hive flush retries the prepared bucket after reopening the page',
    (final tester) async {
      await pumpForTest(tester, const SizedBox.shrink());
      await tester.runAsync(() async {
        await bloc.close();
        await setUpInMemoryHive();
        addTearDown(tearDownInMemoryHive);
        final real = await Hive.openBox(BNames.resourcesBox);
        final box = _Box();
        when(() => box.put(any(), any())).thenAnswer(
          (final call) => real.put(
            call.positionalArguments.first,
            call.positionalArguments.last,
          ),
        );
        when(box.flush).thenAnswer((_) => real.flush());
        final model = ResourcesModel(box: box);
        addTearDown(model.dispose);
        await model.addServer(aServer());
        final key = aBackupsCredential();
        await model.saveProviderCredential(key);
        BackupsBloc open() => createBackupsBloc(
          connection,
          resources: model,
          showMessage: messages.add,
          createProvider: (_) => provider,
        );
        bloc = open();
        await ready(initialized: false);
        when(() => provider.createStorage(any())).thenAnswer(
          (_) async => GenericResult(success: true, data: 'bucket-id'),
        );
        when(() => provider.createApplicationKey('bucket-id')).thenAnswer(
          (_) async =>
              GenericResult(success: true, data: aBackupsApplicationKey()),
        );
        var fail = true;
        when(box.flush).thenAnswer((_) async {
          if (fail) {
            fail = false;
            throw StateError('flush failed');
          }
          await real.flush();
        });
        await dispatch(InitializeBackupsRepository(key));
        expect(model.backblazeBucketFor(connection.serverId), isNull);
        verifyNever(() => api.initializeRepository(any()));
        await bloc.close();
        bloc = open();
        await ready(initialized: false);
        expect(bloc.state.backblazeBucket?.bucketId, 'bucket-id');
        when(() => api.initializeRepository(any())).thenAnswer((_) async {
          expect(
            model.backblazeBucketFor(connection.serverId)?.bucketId,
            'bucket-id',
          );
          return ServerMutationResult(
            outcome: ServerMutationOutcome.confirmed,
            payload: ServerMutationPayload.available(aBackupConfiguration()),
          );
        });
        await dispatch(const InitializeBackupsRepository());
        expect(bloc.state, isA<BackupsInitialized>());
        verify(() => provider.createStorage(any())).called(1);
        verify(() => provider.createApplicationKey('bucket-id')).called(1);
      });
    },
  );

  testWidgets('removal clears the previous bucket before the next setup', (
    final tester,
  ) async {
    await pumpForTest(tester, const SizedBox.shrink());
    await tester.runAsync(() async {
      await ready();
      when(api.removeRepository).thenAnswer(
        (_) async => ServerMutationResult(
          outcome: ServerMutationOutcome.confirmed,
          payload: ServerMutationPayload.available(
            aBackupConfiguration().copyWith(isInitialized: false),
          ),
        ),
      );
      final cleanup = Completer<void>();
      when(removeBucket).thenAnswer((_) async {
        await cleanup.future;
        bucket = null;
        return true;
      });
      bloc.add(const RemoveBackupsRepository());
      await pumpEventQueue();
      final duringCleanup = bloc.state;
      cleanup.complete();
      await pumpEventQueue();
      expect(duringCleanup, isA<BackupsBusy>());
      expect(bloc.state, isA<BackupsUninitialized>());
      expect(bloc.state.backblazeBucket, isNull);
      when(() => provider.createStorage(any())).thenAnswer(
        (_) async => GenericResult(success: true, data: 'new-bucket'),
      );
      when(() => provider.createApplicationKey('new-bucket')).thenAnswer(
        (_) async =>
            GenericResult(success: true, data: aBackupsApplicationKey()),
      );
      when(() => api.initializeRepository(any())).thenAnswer(
        (_) async => ServerMutationResult(
          outcome: ServerMutationOutcome.confirmed,
          payload: ServerMutationPayload.available(aBackupConfiguration()),
        ),
      );
      await dispatch(InitializeBackupsRepository(aBackupsCredential()));
      expect(bloc.state.backblazeBucket?.bucketId, 'new-bucket');
    });
  });

  testWidgets(
    'a restricted key stops setup before creating an application key',
    (final tester) async {
      await pumpForTest(tester, const SizedBox.shrink());
      await tester.runAsync(() async {
        bucket = null;
        await ready(initialized: false);
        when(
          () => provider.createStorage(any()),
        ).thenAnswer((_) async => InsufficientPermissions(data: ''));
        await dispatch(InitializeBackupsRepository(aBackupsCredential()));
        expect(bloc.state, isA<BackupsUninitialized>());
        expect(messages, contains('tokens.provider_access_denied'.tr()));
        verifyNever(() => provider.createApplicationKey(any()));
        verifyNever(() => api.initializeRepository(any()));
      });
    },
  );

  for (final retryFails in [false, true]) {
    testWidgets(
      'initialization retry persists its retained bucket before configuring, retryFails=$retryFails',
      (final tester) async {
        await pumpForTest(tester, const SizedBox.shrink());
        await tester.runAsync(() async {
          bucket = null;
          await ready(initialized: false);
          when(() => provider.createStorage(any())).thenAnswer(
            (_) async => GenericResult(success: true, data: 'bucket-id'),
          );
          when(() => provider.createApplicationKey('bucket-id')).thenAnswer(
            (_) async =>
                GenericResult(success: true, data: aBackupsApplicationKey()),
          );
          final persisted = Completer<void>();
          var writes = 0;
          when(saveBucket).thenAnswer((final call) async {
            if (++writes == 1) {
              throw StateError('Persistence failed');
            }
            await persisted.future;
            if (retryFails) {
              throw StateError('Persistence still unavailable');
            }
            bucket = call.positionalArguments[1] as BackblazeBucket;
            return true;
          });
          when(() => api.initializeRepository(any())).thenAnswer(
            (_) async => ServerMutationResult(
              outcome: ServerMutationOutcome.confirmed,
              payload: ServerMutationPayload.available(aBackupConfiguration()),
            ),
          );
          await dispatch(InitializeBackupsRepository(aBackupsCredential()));
          expect(bloc.state, isA<BackupsUninitialized>());
          expect(bucket, isNull);
          expect(bloc.state.backblazeBucket?.bucketId, 'bucket-id');
          verifyNever(() => api.initializeRepository(any()));

          bloc.add(const InitializeBackupsRepository());
          await pumpEventQueue();
          try {
            verifyNever(() => api.initializeRepository(any()));
            expect(writes, 2);
            expect(bloc.state, isA<BackupsInitializing>());
            expect(
              connection.operations.pending.single.steps.single.id,
              'persist',
            );
          } finally {
            persisted.complete();
            await pumpEventQueue();
          }
          verify(() => provider.createStorage(any())).called(1);
          verify(() => provider.createApplicationKey('bucket-id')).called(1);
          if (retryFails) {
            verifyNever(() => api.initializeRepository(any()));
            expect(bloc.state, isA<BackupsUninitialized>());
          } else {
            final input =
                verify(
                      () => api.initializeRepository(captureAny()),
                    ).captured.single
                    as InitializeRepositoryInput;
            expect(input.locationId, 'bucket-id');
            expect(input.password, aBackupsApplicationKey().applicationKey);
            expect(bloc.state, isA<BackupsInitialized>());
          }
        });
      },
    );
  }

  testWidgets('closing the presentation suppresses late mutation feedback', (
    final tester,
  ) async {
    await pumpForTest(tester, const SizedBox.shrink());
    await tester.runAsync(() async {
      await ready();
      final pending = Completer<ServerMutationResult<BackupConfiguration>>();
      when(
        () => api.setAutobackupPeriod(period: 15),
      ).thenAnswer((_) => pending.future);
      bloc.add(const SetAutobackupPeriod(Duration(minutes: 15)));
      await pumpEventQueue();
      final closing = bloc.close();
      pending.complete(
        ServerMutationResult(
          outcome: ServerMutationOutcome.rejected,
          payload: const ServerMutationPayload.missing(),
        ),
      );
      await closing;
      expect(messages, isEmpty);
    });
  });

  testWidgets('shows the server encryption key without rewriting the bucket', (
    final tester,
  ) async {
    await pumpForTest(tester, const SizedBox.shrink());
    await tester.runAsync(() async {
      await ready();
      final savedBucket = aBackblazeBucket().copyWith(
        encryptionKey: 'previous-key',
      );
      bucket = savedBucket;
      connection.backups.configStore.push(aBackupConfiguration());
      await pumpEventQueue();
      expect(bloc.state, isA<BackupsInitialized>());
      expect(bloc.state.encryptionKey, aBackupConfiguration().encryptionKey);
      expect(bloc.state.backblazeBucket, same(savedBucket));
      verifyNever(saveBucket);
    });
  });

  for (final unsupported in [false, true]) {
    test('initial backup read settles: unsupported=$unsupported', () async {
      hub
        ..clear()
        ..resume();
      hub.active!.cache.setVersion(
        unsupported ? Version(1, 0, 0) : Version(3, 6, 0),
      );
      await bloc.close();
      bloc = createBackupsBloc(
        hub.active!,
        resources: resources,
        showMessage: messages.add,
        createProvider: (_) => provider,
      );
      when(api.getBackups).thenThrow(StateError('unavailable'));
      when(api.getBackupsConfiguration).thenThrow(StateError('unavailable'));
      await hub.active!.backups.refresh(force: true);
      await pumpEventQueue();
      expect(bloc.state, isNot(isA<BackupsLoading>()));
      expect(bloc.state, isNot(isA<BackupsUninitialized>()));
      expect((bloc.state as BackupsUnavailable).isUnsupported, unsupported);
    });
  }

  testWidgets(
    'initialization survives UI closure while waiting for local storage',
    (final tester) async {
      await pumpForTest(tester, const SizedBox.shrink());
      await tester.runAsync(() async {
        bucket = null;
        await ready(initialized: false);
        when(() => provider.createStorage(any())).thenAnswer(
          (_) async => GenericResult(success: true, data: 'bucket-id'),
        );
        when(() => provider.createApplicationKey('bucket-id')).thenAnswer(
          (_) async =>
              GenericResult(success: true, data: aBackupsApplicationKey()),
        );
        final persisted = Completer<void>();
        when(saveBucket).thenAnswer((final call) async {
          await persisted.future;
          bucket = call.positionalArguments[1] as BackblazeBucket;
          return true;
        });
        when(() => api.initializeRepository(any())).thenAnswer(
          (_) async => ServerMutationResult(
            outcome: ServerMutationOutcome.confirmed,
            payload: ServerMutationPayload.available(aBackupConfiguration()),
          ),
        );
        bloc.add(InitializeBackupsRepository(aBackupsCredential()));
        await pumpEventQueue();
        expect(bloc.state, isA<BackupsInitializing>());
        final steps = connection.operations.pending.single.steps;
        expect(steps.map((final step) => step.id), [
          'storage',
          'credentials',
          'persist',
        ]);
        expect(steps.map((final step) => step.status), [
          OperationStatus.succeeded,
          OperationStatus.succeeded,
          OperationStatus.running,
        ]);
        verifyNever(() => api.initializeRepository(any()));
        final closing = bloc.close();
        persisted.complete();
        await closing;
        await pumpEventQueue();
        expect(connection.backups.configValue.data?.isInitialized, isTrue);
        expect(
          connection.operations.history.single.steps.map(
            (final step) => step.status,
          ),
          everyElement(OperationStatus.succeeded),
        );
        final input =
            verify(() => api.initializeRepository(captureAny())).captured.single
                as InitializeRepositoryInput;
        expect(input.locationId, bucket!.bucketId);
        expect(input.password, aBackupsApplicationKey().applicationKey);
      });
    },
  );

  testWidgets(
    'reset after creating storage stops before creating its application key',
    (final tester) async {
      await pumpForTest(tester, const SizedBox.shrink());
      await tester.runAsync(() async {
        bucket = null;
        await ready(initialized: false);
        final created = Completer<GenericResult<String>>();
        when(
          () => provider.createStorage(any()),
        ).thenAnswer((_) => created.future);
        bloc.add(InitializeBackupsRepository(aBackupsCredential()));
        await pumpEventQueue();
        hub.clear();
        created.complete(GenericResult(success: true, data: 'bucket-id'));
        await pumpEventQueue();
        expect(bloc.state, isA<BackupsInitial>());
        verifyNever(() => provider.createApplicationKey(any()));
        verifyNever(saveBucket);
        verifyNever(() => api.initializeRepository(any()));
      });
    },
  );

  for (final rejected in [false, true]) {
    testWidgets(
      'unusable backup application key never reaches the server, rejected=$rejected',
      (final tester) async {
        await pumpForTest(tester, const SizedBox.shrink());
        await tester.runAsync(() async {
          bucket = null;
          await ready(initialized: false);
          when(() => provider.createStorage(any())).thenAnswer(
            (_) async => GenericResult(success: true, data: 'bucket-id'),
          );
          final credential = aBackupsApplicationKey();
          when(() => provider.createApplicationKey('bucket-id')).thenAnswer(
            (_) async => GenericResult(
              success: !rejected,
              data: rejected
                  ? credential
                  : BackupsApplicationKey(
                      applicationKeyId: credential.applicationKeyId,
                      applicationKey: '',
                    ),
            ),
          );
          await dispatch(InitializeBackupsRepository(aBackupsCredential()));
          expect(bloc.state, isA<BackupsUninitialized>());
          verifyNever(saveBucket);
          verifyNever(() => api.initializeRepository(any()));
          expect(
            messages,
            contains('backup.create_application_key_failed'.tr()),
          );
        });
      },
    );
  }

  testWidgets('repository removal finishes local cleanup after UI closure', (
    final tester,
  ) async {
    await pumpForTest(tester, const SizedBox.shrink());
    await tester.runAsync(() async {
      await ready();
      final response = Completer<ServerMutationResult<BackupConfiguration>>();
      when(api.removeRepository).thenAnswer((_) => response.future);
      bloc.add(const RemoveBackupsRepository());
      await pumpEventQueue();
      final closing = bloc.close();
      response.complete(
        ServerMutationResult(
          outcome: ServerMutationOutcome.confirmed,
          payload: ServerMutationPayload.available(
            aBackupConfiguration().copyWith(isInitialized: false),
          ),
        ),
      );
      await closing;
      verify(removeBucket).called(1);
      expect(messages, isEmpty);
    });
  });

  for (final operation in ['period', 'quotas', 'initialize', 'remove']) {
    for (final outcome in ServerMutationOutcome.values) {
      for (final missing in [false, true]) {
        testWidgets('$operation ${outcome.name}, missing=$missing', (
          final tester,
        ) async {
          await pumpForTest(tester, const SizedBox.shrink());
          await tester.runAsync(() async {
            await ready(initialized: operation != 'initialize');
            final original = connection.backups.configValue.data;
            final fixture = loadJsonFixture('graphql/mutation_results.json');
            final returned = operation == 'remove'
                ? BackupConfiguration.fromGraphQL(
                    Mutation$RemoveRepository.fromJson(
                      fixture['RemoveRepository'] as Map<String, dynamic>,
                    ).backup.removeRepository.configuration!,
                  )
                : aBackupConfiguration();
            final result = ServerMutationResult<BackupConfiguration>(
              outcome: outcome,
              payload: missing
                  ? const ServerMutationPayload.missing()
                  : ServerMutationPayload.available(returned),
              message: 'secret-sentinel',
            );
            when(
              () => api.setAutobackupPeriod(period: any(named: 'period')),
            ).thenAnswer((_) async => result);
            when(
              () => api.setAutobackupQuotas(any()),
            ).thenAnswer((_) async => result);
            when(
              () => api.initializeRepository(any()),
            ).thenAnswer((_) async => result);
            when(api.removeRepository).thenAnswer((_) async => result);
            final event = switch (operation) {
              'period' => const SetAutobackupPeriod(Duration(minutes: 15)),
              'quotas' => SetAutobackupQuotas(
                returned.autobackupQuotas.copyWith(last: 99),
              ),
              'initialize' => InitializeBackupsRepository(aBackupsCredential()),
              _ => const RemoveBackupsRepository(),
            };
            await dispatch(event);
            final confirmed = outcome == ServerMutationOutcome.confirmed;
            expect(
              connection.backups.configValue.data,
              confirmed && !missing ? returned : original,
            );
            expect(
              connection.backups.configValue.needsReconciliation,
              !confirmed || missing,
            );
            expect(bloc.state, isNot(isA<BackupsBusy>()));
            expect(bloc.state, isNot(isA<BackupsInitializing>()));
            if (operation == 'remove' && confirmed) {
              verify(removeBucket).called(1);
              expect(
                bloc.state,
                missing
                    ? isA<BackupsInitialized>()
                    : isA<BackupsUninitialized>(),
              );
            } else {
              verifyNever(removeBucket);
            }
            if (!confirmed || missing) {
              final key = outcome == ServerMutationOutcome.indeterminate
                  ? 'server_mutation.outcome_unknown'
                  : outcome == ServerMutationOutcome.rejected
                  ? 'server_mutation.rejected'
                  : 'server_mutation.payload_unavailable';
              expect(key.tr(), isNot(key));
              expect(
                messages.where((final message) => message == key.tr()),
                hasLength(1),
              );
            }
            expect(messages, isNot(contains('secret-sentinel')));
          });
        });
      }
    }
  }

  testWidgets('confirmed disabled schedule replaces the previous period', (
    final tester,
  ) async {
    await pumpForTest(tester, const SizedBox.shrink());
    await tester.runAsync(() async {
      await ready();
      final fixture =
          loadJsonFixture(
                'graphql/mutation_results.json',
              )['SetAutobackupPeriod']
              as Map<String, dynamic>;
      final backup = fixture['backup'] as Map<String, dynamic>;
      final mutation = backup['setAutobackupPeriod'] as Map<String, dynamic>;
      (mutation['configuration'] as Map<String, dynamic>)['autobackupPeriod'] =
          null;
      final returned = BackupConfiguration.fromGraphQL(
        Mutation$SetAutobackupPeriod.fromJson(
          fixture,
        ).backup.setAutobackupPeriod.configuration!,
      );
      when(() => api.setAutobackupPeriod(period: null)).thenAnswer(
        (_) async => ServerMutationResult(
          outcome: ServerMutationOutcome.confirmed,
          payload: ServerMutationPayload.available(returned),
        ),
      );
      await dispatch(const SetAutobackupPeriod(null));
      expect(connection.backups.configValue.data!.autobackupPeriod, isNull);
      expect(bloc.state.autobackupPeriod, isNull);
    });
  });

  for (final outcome in ServerMutationOutcome.values) {
    testWidgets('snapshot removal waits for ${outcome.name}', (
      final tester,
    ) async {
      await pumpForTest(tester, const SizedBox.shrink());
      await tester.runAsync(() async {
        await ready();
        final original = List<Backup>.of(connection.backups.value.data!);
        final snapshotId = original.first.id;
        final pending = Completer<ServerMutationResult<void>>();
        when(
          () => api.forgetSnapshot(snapshotId),
        ).thenAnswer((_) => pending.future);
        final busy = bloc.stream.firstWhere(
          (final state) => state is BackupsBusy,
        );
        bloc.add(ForgetSnapshot(snapshotId));
        await busy;
        expect(connection.backups.value.data, original);
        final done = bloc.stream.firstWhere(
          (final state) => state is! BackupsBusy,
        );
        pending.complete(
          ServerMutationResult(
            outcome: outcome,
            payload: const ServerMutationPayload.notExpected(),
          ),
        );
        await done;
        await pumpEventQueue();
        expect(
          connection.backups.value.data,
          outcome == ServerMutationOutcome.confirmed
              ? original.where((final item) => item.id != snapshotId).toList()
              : original,
        );
        expect(bloc.state, isNot(isA<BackupsBusy>()));
      });
    });

    if (outcome == ServerMutationOutcome.confirmed) {
      testWidgets('force reload requests snapshot reconciliation', (
        final tester,
      ) async {
        await pumpForTest(tester, const SizedBox.shrink());
        await tester.runAsync(() async {
          await ready();
          when(api.forceBackupListReload).thenAnswer(
            (_) async => ServerMutationResult<void>(
              outcome: outcome,
              payload: const ServerMutationPayload.notExpected(),
            ),
          );
          await dispatch(const ForceSnapshotListUpdate());
          expect(connection.backups.value.needsReconciliation, isTrue);
        });
      });
    }
  }

  testWidgets(
    'a backup batch tracks both jobs and retains an earlier failure',
    (final tester) async {
      await pumpForTest(tester, const SizedBox.shrink());
      await tester.runAsync(() async {
        await ready();
        final selected = services.take(2).toList();
        final jobs = [aBackupJob(uid: 'first'), aBackupJob(uid: 'second')];
        for (var index = 0; index < selected.length; index++) {
          final job = jobs[index];
          when(() => api.startBackup(selected[index].id)).thenAnswer(
            (_) async => ServerMutationResult(
              outcome: ServerMutationOutcome.confirmed,
              payload: ServerMutationPayload.available(job),
            ),
          );
        }
        await dispatch(CreateBackups(selected));
        final queue = hub.active!.operations;
        expect(queue.pending.single.jobIds, {'first', 'second'});
        queue.observeJob('first', succeeded: false);
        expect(queue.pending.single.status, OperationStatus.accepted);
        queue.observeJob('second', succeeded: true);
        expect(queue.pending, isEmpty);
        expect(queue.history.single.status, OperationStatus.failed);
      });
    },
  );

  test('closing the bloc does not stop an admitted backup batch', () async {
    await ready();
    final selected = services.take(2).toList();
    final first = Completer<ServerMutationResult<ServerJob>>();
    final sent = Completer<void>();
    when(() => api.startBackup(selected.first.id)).thenAnswer((_) {
      sent.complete();
      return first.future;
    });
    when(() => api.startBackup(selected.last.id)).thenAnswer(
      (_) async => ServerMutationResult(
        outcome: ServerMutationOutcome.confirmed,
        payload: ServerMutationPayload.available(aBackupJob(uid: 'second')),
      ),
    );
    bloc.add(CreateBackups(selected));
    await sent.future;
    final closing = bloc.close();
    first.complete(
      ServerMutationResult(
        outcome: ServerMutationOutcome.indeterminate,
        payload: const ServerMutationPayload.missing(),
      ),
    );
    await closing;
    await connection.operations.whenIdle;
    expect(connection.operations.pending.single.jobIds, {'second'});
    connection.operations.observeJob('second', succeeded: true);
    expect(
      connection.operations.history.single.status,
      OperationStatus.unknown,
    );
    expect(messages, isEmpty);
  });

  for (final restore in [false, true]) {
    for (final outcome in ServerMutationOutcome.values) {
      for (final missing in [false, true]) {
        testWidgets('job restore=$restore ${outcome.name}, missing=$missing', (
          final tester,
        ) async {
          await pumpForTest(tester, const SizedBox.shrink());
          await tester.runAsync(() async {
            await ready();
            final job = aBackupJob();
            final result = ServerMutationResult<ServerJob>(
              outcome: outcome,
              payload: missing
                  ? const ServerMutationPayload.missing()
                  : ServerMutationPayload.available(job),
            );
            when(() => api.startBackup(any())).thenAnswer((_) async => result);
            when(
              () => api.restoreBackup(
                'snapshot-1',
                BackupRestoreStrategy.inplace,
              ),
            ).thenAnswer((_) async => result);
            await dispatch(
              restore
                  ? const RestoreBackup(
                      'snapshot-1',
                      BackupRestoreStrategy.inplace,
                    )
                  : CreateBackups(services.take(1).toList()),
            );
            expect(
              connection.jobs.store.value.data,
              outcome == ServerMutationOutcome.confirmed && !missing
                  ? [job]
                  : isEmpty,
            );
            expect(
              connection.jobs.store.value.needsReconciliation,
              outcome != ServerMutationOutcome.confirmed || missing,
            );
            expect(bloc.state, isNot(isA<BackupsBusy>()));
          });
        });
      }
    }
  }

  for (final missingList in [false, true]) {
    testWidgets(
      'returned jobs are retained and deduplicated, missing list=$missingList',
      (final tester) async {
        await pumpForTest(tester, const SizedBox.shrink());
        await tester.runAsync(() async {
          await ready(jobsLoaded: !missingList);
          final job = aBackupJob();
          if (!missingList) {
            connection.jobs.store.push([job]);
          }
          when(() => api.startBackup(any())).thenAnswer(
            (_) async => ServerMutationResult(
              outcome: ServerMutationOutcome.confirmed,
              payload: ServerMutationPayload.available(job),
            ),
          );
          await dispatch(CreateBackups(services.take(1).toList()));
          expect(connection.jobs.store.value.data, missingList ? null : [job]);
          if (missingList) {
            expect(connection.jobs.confirmedBeforeLoad, {job.uid: job});
          }
        });
      },
    );
  }
  testWidgets(
    'initialization can retry with its existing bucket after rejection',
    (final tester) async {
      await pumpForTest(tester, const SizedBox.shrink());
      await tester.runAsync(() async {
        await ready(initialized: false);
        var attempts = 0;
        when(() => api.initializeRepository(any())).thenAnswer(
          (_) async => ServerMutationResult(
            outcome: attempts++ == 0
                ? ServerMutationOutcome.rejected
                : ServerMutationOutcome.confirmed,
            payload: ServerMutationPayload.available(aBackupConfiguration()),
          ),
        );
        const event = InitializeBackupsRepository();
        await dispatch(event);
        expect(bloc.state, isA<BackupsUninitialized>());
        expect(
          bloc.state.backblazeBucket?.bucketId,
          aBackblazeBucket().bucketId,
        );
        await dispatch(event);
        expect(bloc.state, isA<BackupsInitialized>());
        verifyNever(() => provider.createStorage(any()));
        verifyNever(() => resources.reserveProviderCredential(any(), any()));
        final inputs = verify(
          () => api.initializeRepository(captureAny()),
        ).captured.cast<InitializeRepositoryInput>();
        expect(inputs, hasLength(2));
        expect(
          inputs.map((final input) => input.locationId),
          everyElement(aBackblazeBucket().bucketId),
        );
      });
    },
  );

  testWidgets('initialization needs an encryption key before calling the API', (
    final tester,
  ) async {
    await pumpForTest(tester, const SizedBox.shrink());
    await tester.runAsync(() async {
      await ready(initialized: false);
      connection.backups.configStore.push(
        aBackupConfiguration().copyWith(
          isInitialized: false,
          encryptionKey: '',
        ),
      );
      await pumpEventQueue();
      await dispatch(InitializeBackupsRepository(aBackupsCredential()));
      expect(bloc.state, isA<BackupsUninitialized>());
      verifyNever(() => api.initializeRepository(any()));
      expect(
        messages,
        contains('backup.backups_encryption_key_not_found'.tr()),
      );
    });
  });

  testWidgets('mutation events do nothing before backup state loads', (
    final tester,
  ) async {
    await pumpForTest(tester, const SizedBox.shrink());
    await tester.runAsync(() async {
      hub.clear();
      await pumpEventQueue();
      for (final event in <BackupsEvent>[
        const SetAutobackupPeriod(null),
        SetAutobackupQuotas(aBackupConfiguration().autobackupQuotas),
        const RemoveBackupsRepository(),
        InitializeBackupsRepository(aBackupsCredential()),
        const ForceSnapshotListUpdate(),
        const ForgetSnapshot('snapshot-1'),
        const RestoreBackup('snapshot-1', BackupRestoreStrategy.inplace),
        CreateBackups(services),
      ]) {
        bloc.add(event);
        await pumpEventQueue();
      }
      verifyZeroInteractions(api);
      expect(bloc.state, isA<BackupsInitial>());
    });
  });

  testWidgets('configuration completion does not restore a removed snapshot', (
    final tester,
  ) async {
    await pumpForTest(tester, const SizedBox.shrink());
    await tester.runAsync(() async {
      await ready();
      final pending = Completer<ServerMutationResult<BackupConfiguration>>();
      when(
        () => api.setAutobackupPeriod(period: 15),
      ).thenAnswer((_) => pending.future);
      final id = connection.backups.value.data!.first.id;
      when(() => api.forgetSnapshot(id)).thenAnswer(
        (_) async => ServerMutationResult<void>(
          outcome: ServerMutationOutcome.confirmed,
          payload: const ServerMutationPayload.notExpected(),
        ),
      );
      bloc.add(const SetAutobackupPeriod(Duration(minutes: 15)));
      await pumpEventQueue();
      await dispatch(ForgetSnapshot(id));
      pending.complete(
        ServerMutationResult(
          outcome: ServerMutationOutcome.confirmed,
          payload: ServerMutationPayload.available(aBackupConfiguration()),
        ),
      );
      await pumpEventQueue();
      expect(
        bloc.state.backups.map((final backup) => backup.id),
        isNot(contains(id)),
      );
    });
  });

  testWidgets('reset stops a backup batch at its original connection', (
    final tester,
  ) async {
    await pumpForTest(tester, const SizedBox.shrink());
    await tester.runAsync(() async {
      await ready();
      final first = Completer<ServerMutationResult<ServerJob>>();
      when(
        () => api.startBackup(services.first.id),
      ).thenAnswer((_) => first.future);
      bloc.add(CreateBackups(services));
      await pumpEventQueue();
      hub
        ..clear()
        ..resume();
      final replacement = hub.active!;
      await pumpEventQueue();
      first.complete(
        ServerMutationResult(
          outcome: ServerMutationOutcome.confirmed,
          payload: ServerMutationPayload.available(aBackupJob()),
        ),
      );
      await pumpEventQueue();
      expect(bloc.state, isA<BackupsInitial>());
      expect(connection.jobs.value.data, isEmpty);
      expect(replacement.jobs.value.data, isNull);
      verify(() => api.startBackup(services.first.id)).called(1);
      for (final service in services.skip(1)) {
        verifyNever(() => api.startBackup(service.id));
      }
    });
  });
}
