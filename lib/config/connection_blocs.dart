import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pub_semver/pub_semver.dart';
import 'package:selfprivacy/config/connection_observation.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/graphql_transport.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/server_api/server_mutation_result.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/dns_providers/desired_dns_record.dart';
import 'package:selfprivacy/logic/bloc/backups/backups_bloc.dart';
import 'package:selfprivacy/logic/bloc/devices/devices_bloc.dart';
import 'package:selfprivacy/logic/bloc/recovery_key/recovery_key_bloc.dart';
import 'package:selfprivacy/logic/bloc/server_jobs/server_jobs_bloc.dart';
import 'package:selfprivacy/logic/bloc/server_logs/server_logs_bloc.dart';
import 'package:selfprivacy/logic/bloc/services/services_bloc.dart';
import 'package:selfprivacy/logic/bloc/users/reset_password_bloc.dart';
import 'package:selfprivacy/logic/bloc/users/users_bloc.dart';
import 'package:selfprivacy/logic/bloc/volumes/volumes_bloc.dart';
import 'package:selfprivacy/logic/connection/lifecycle/token_rotation.dart';
import 'package:selfprivacy/logic/connection/server_connection.dart';
import 'package:selfprivacy/logic/connection/sync/server_command_coordinator.dart';
import 'package:selfprivacy/logic/cubit/client_jobs/client_jobs_cubit.dart';
import 'package:selfprivacy/logic/cubit/client_jobs/operations_cubit.dart';
import 'package:selfprivacy/logic/cubit/dns_records/dns_records_cubit.dart';
import 'package:selfprivacy/logic/cubit/dns_records/dns_records_repository.dart';
import 'package:selfprivacy/logic/cubit/metrics/metrics_cubit.dart';
import 'package:selfprivacy/logic/cubit/metrics/metrics_repository.dart';
import 'package:selfprivacy/logic/get_it/resources_model.dart';
import 'package:selfprivacy/logic/models/hive/backups_credential.dart';
import 'package:selfprivacy/logic/models/hive/user.dart';
import 'package:selfprivacy/logic/models/job_draft.dart';
import 'package:selfprivacy/logic/models/provider_credential_reference.dart';
import 'package:selfprivacy/logic/operations/backups/initialize_backups_operation.dart';
import 'package:selfprivacy/logic/operations/configuration/apply_changes_operation.dart';
import 'package:selfprivacy/logic/operations/operation_execution.dart';
import 'package:selfprivacy/logic/operations/operation_queue.dart';
import 'package:selfprivacy/logic/operations/remove_operation_history.dart';
import 'package:selfprivacy/logic/operations/volumes/move_services.dart';
import 'package:selfprivacy/logic/operations/volumes/resize_volume_operation.dart';
import 'package:selfprivacy/logic/providers/backups_providers/backups_provider.dart';
import 'package:selfprivacy/logic/providers/backups_providers/backups_provider_factory.dart';
import 'package:selfprivacy/logic/providers/dns_providers/dns_provider.dart';
import 'package:selfprivacy/logic/providers/provider_settings.dart';
import 'package:selfprivacy/logic/providers/resolve_provider.dart';
import 'package:selfprivacy/logic/providers/server_providers/server_provider.dart';

UsersBloc createUsersBloc(ServerConnection connection) => UsersBloc(
  users: observeConnection(
    connection: connection,
    read: (owner) => owner.users.value,
    changes: (owner) => owner.users.changes,
  ),
  refresh: () async {
    await connection.users.refresh(force: true);
  },
  save: (user, {required create}) => connection.run(
    OperationKind.manageUsers,
    (owner) =>
        create ? owner.users.createUser(user) : owner.users.updateUser(user),
  ),
);

DevicesBloc createDevicesBloc(
  ServerConnection connection, {
  required void Function(String) showMessage,
}) => DevicesBloc(
  devices: observeConnection(
    connection: connection,
    read: (connection) => connection.devices.value,
    changes: (connection) => connection.devices.changes,
  ),
  refresh: () async {
    await connection.devices.refresh(force: true);
  },
  revoke: (name) => connection.run<CommandCompletion<void>?>(
    OperationKind.manageDevices,
    (owner) async {
      final completion = await owner.devices.revoke(name);
      if (completion?.result case final result?) {
        OperationExecution.current?.record(result);
      }
      return completion;
    },
  ),
  generateKey: (recipient) => recipient.receive(
    connection.submit(
      OperationKind.generateDeviceKey,
      (owner) =>
          recipient.protect(() => owner.devices.createAuthorizationKey()),
    ),
  ),
  showMessage: showMessage,
  rotationChanges: Stream<RotationStatus>.multi((output) {
    output.addSync(connection.rotation.status);
    final subscription = connection.changes.listen(
      (_) => output.addSync(connection.rotation.status),
      onDone: output.close,
    );
    output.onCancel = subscription.cancel;
  }).distinct(),
  cancelRotation: connection.cancelRotation,
  rotateToken: connection.rotateToken,
);

RecoveryKeyBloc createRecoveryKeyBloc(ServerConnection connection) =>
    RecoveryKeyBloc(
      status: observeConnection(
        connection: connection,
        read: (connection) => connection.recoveryKey.value,
        changes: (connection) => connection.recoveryKey.changes,
      ),
      refresh: () async {
        final owner = connection;
        if (owner.isAttached) {
          await owner.recoveryKey.refresh(force: true);
        }
      },
      generate: (recipient, expirationDate, numberOfUses) => recipient.receive(
        connection.submit(
          OperationKind.generateRecoveryKey,
          (owner) => recipient.protect(
            () => owner.recoveryKey.generate(
              expirationDate: expirationDate,
              numberOfUses: numberOfUses,
            ),
          ),
        ),
      ),
    );

ResetPasswordBloc createResetPasswordBloc(
  ServerConnection connection,
  User user,
) => ResetPasswordBloc(
  versions: observeConnection(
    connection: connection,
    read: (connection) => connection.cache.apiVersion.value,
    changes: (connection) => connection.cache.apiVersion.stream,
  ),
  generate: (recipient) => recipient.receive(
    connection.submit(
      OperationKind.generatePasswordResetLink,
      (owner) =>
          recipient.protect(() => owner.users.generatePasswordResetLink(user)),
    ),
  ),
);

MetricsCubit createMetricsCubit(
  ServerConnection connection, {
  required ResourcesModel resources,
  ServerProvider? Function()? serverProvider,
}) => MetricsCubit(
  access: observeReadAccess(connection),
  loadMetrics: (period) => connection.read((connection) async {
    final server = resources.servers
        .where((server) => server.uuid == connection.serverId)
        .firstOrNull;
    final provider = serverProvider != null
        ? serverProvider()
        : resolveServerProvider(resources, connection.serverId);
    await connection.refresh(connection.cache.apiVersion);
    return await MetricsRepository(
      api: connection.api,
      version: connection.cache.apiVersion.value.data,
      isAvailable: () => connection.isAttached && connection.canRead,
      provider: provider,
      providerId: server?.hostingDetails.providerId,
    ).getRelevantServerMetrics(period);
  }),
);

ServerLogsBloc createServerLogsBloc(ServerConnection connection) =>
    ServerLogsBloc(
      access: observeReadAccess(connection),
      fetch: ({required limit, downCursor, slice, unit}) =>
          connection.read((connection) async {
            await connection.refresh(connection.cache.apiVersion);
            final version = connection.cache.apiVersion.value.data;
            const supported = '>=3.3.0';
            if (version == null) {
              throw Exception('basis.network_error'.tr());
            }
            if (!VersionConstraint.parse(supported).allows(version)) {
              throw Exception(
                'basis.feature_unsupported_on_api_version'.tr(
                  namedArgs: {
                    'versionConstraint': supported,
                    'currentVersion': version.toString(),
                  },
                ),
              );
            }
            return await connection.api.getServerLogs(
              limit: limit,
              downCursor: downCursor,
              slice: slice,
              unit: unit,
            );
          }),
      entries: connection.logs,
    );

JobsCubit createJobsCubit(
  ServerConnection connection, {
  required ResourcesModel resources,
  required DnsProvider? Function() dnsProvider,
  required void Function(String) showMessage,
}) {
  Future<OperationResult<void>> admitOperation(
    OperationKind kind,
    Future<void> Function(ApplyChangesOperation) action,
  ) {
    if (connection.operations.hasPendingConfiguration) {
      return Future.syncValue(
        const OperationResult<void>(OperationStatus.notSent),
      );
    }
    return connection.submit<void>(kind, (owner) {
      final server = resources.servers
          .where((server) => server.uuid == owner.serverId)
          .firstOrNull;
      if (server == null) {
        throw const OperationNotSent();
      }
      return action(
        ApplyChangesOperation(
          users: owner.users,
          settings: owner.settings,
          updateChannels: owner.updateChannels,
          credentialPolicy: owner.credentialPolicy,
          telemetry: owner.telemetry,
          services: owner.services,
          jobs: owner.jobs,
          volumes: owner.volumes,
          readDns: () => owner.api.getDnsRecords(),
          dnsProvider: dnsProvider(),
          domain: server.domain,
        ),
      );
    }).result;
  }

  void reconcileDraft() {
    connection.settings.reconcileDraft();
    connection.updateChannels.reconcileDraft();
    connection.credentialPolicy.reconcileDraft();
    connection.telemetry.reconcileDraft();
  }

  return JobsCubit(
    draft: connection.changeDraft,
    stageChange: (change) => switch (change) {
      ServerSettingsJob() => connection.settings.stageChange(change),
      ChangeTelemetrySettingsJob() => connection.telemetry.stageChange(change),
      ChangeUpdateChannelJob() => connection.updateChannels.stageChange(change),
      ChangeCredentialPolicyJob() => connection.credentialPolicy.stageChange(
        change,
      ),
      _ => connection.changeDraft.add(change),
    },
    applyDraft: (onProgress) async {
      reconcileDraft();
      try {
        return await connection.changeDraft.apply(
          (changes) => admitOperation(
            OperationKind.applyChanges,
            (operation) => operation.run(changes, onProgress: onProgress),
          ),
        );
      } finally {
        reconcileDraft();
      }
    },
    admitOperation: admitOperation,
    showMessage: showMessage,
  );
}

BackupsBloc createBackupsBloc(
  ServerConnection connection, {
  required ResourcesModel resources,
  required void Function(String) showMessage,
  BackupsProvider Function(BackupsCredential)? createProvider,
}) => BackupsBloc(
  backups: observeConnection(
    connection: connection,
    read: (owner) => owner.backups.snapshot,
    changes: (owner) => owner.backups.changes,
  ),
  admitOperation: (kind, action, credential) async {
    ProviderCredentialReservation? reservation;
    if (credential != null) {
      final server = resources.servers
          .where((server) => server.uuid == connection.serverId)
          .firstOrNull;
      if (server == null) {
        return const OperationResult<void>(OperationStatus.notSent);
      }
      reservation = await resources.reserveProviderCredential((
        kind: ProviderCredentialKind.backups,
        uuid: credential.uuid,
      ), server.domain.domainName);
      if (reservation == null) {
        return const OperationResult<void>(OperationStatus.notSent);
      }
    }
    try {
      if ((kind == OperationKind.initializeBackups ||
              kind == OperationKind.removeBackups) &&
          connection.operations.pending.any(
            (operation) =>
                operation.kind == OperationKind.initializeBackups ||
                operation.kind == OperationKind.removeBackups,
          )) {
        return const OperationResult<void>(OperationStatus.notSent);
      }
      return await connection
          .submit<void>(kind, (owner) => action(owner.backups))
          .result;
    } finally {
      await reservation?.release();
    }
  },
  currentBucket: () => connection.isAttached
      ? resources.backblazeBucketFor(connection.serverId) ??
            connection.backups.pendingBucket
      : null,
  removeBucket: (bucket) async {
    final removed = await resources.removeBackblazeBucket(
      connection.serverId,
      canRemove: (current) =>
          connection.isAttached &&
          identical(current ?? connection.backups.pendingBucket, bucket),
    );
    if (removed) {
      connection.backups.pendingBucket = null;
    }
  },
  initialize: (repository, credential) async {
    final owner = connection;
    if (!owner.isAttached || !identical(owner.backups, repository)) {
      throw const OperationNotSent();
    }
    final server = resources.servers
        .where((server) => server.uuid == owner.serverId)
        .firstOrNull;
    if (server == null) {
      throw const OperationNotSent();
    }
    final stored = resources.backblazeBucketFor(owner.serverId);
    final previous = stored ?? repository.pendingBucket;
    ProviderCredentialReservation? reservation;
    if (previous == null) {
      if (credential == null) {
        throw const OperationNotSent();
      }
      reservation = await resources.reserveProviderCredential((
        kind: ProviderCredentialKind.backups,
        uuid: credential.uuid,
      ), server.domain.domainName);
      if (reservation == null) {
        throw const OperationNotSent();
      }
    }
    try {
      final provider = previous != null || credential == null
          ? null
          : createProvider?.call(credential) ??
                BackupsProviderFactory.createBackupsProviderInterface(
                  BackupsProviderSettings(
                    provider: .backblaze,
                    tokenId: credential.keyId,
                    token: credential.applicationKey,
                    isAuthorized: true,
                  ),
                );
      final domain = server.domain.domainName.replaceAll(
        RegExp('[^a-zA-Z0-9]'),
        '-',
      );
      final providerId = server.hostingDetails.providerId ?? 'manual';
      final name =
          '${DateTime.now().millisecondsSinceEpoch}-$providerId-$domain';
      return await InitializeBackupsOperation(
        repository: repository,
        provider: provider,
        bucketName: name.length > 49 ? name.substring(0, 49) : name,
        existingBucket: previous,
        saveBucket: (bucket) async {
          if (stored == null) {
            repository.pendingBucket = bucket;
          }
          final saved = await resources.setBackblazeBucket(
            owner.serverId,
            bucket,
            canSave: (current) =>
                owner.isAttached && identical(current, stored),
          );
          if (!saved) {
            throw const OperationNotSent();
          }
          repository.pendingBucket = null;
        },
      ).run();
    } finally {
      await reservation?.release();
    }
  },
  showMessage: showMessage,
);

VolumesBloc createVolumesBloc(
  ServerConnection connection, {
  required Stream<void> providerChanges,
  required ServerProvider? Function() serverProvider,
  required void Function(String) showMessage,
}) => VolumesBloc(
  volumes: observeConnection(
    connection: connection,
    read: (owner) => owner.volumes.value,
    changes: (owner) => owner.volumes.changes,
  ),
  providerChanges: providerChanges,
  loadProviderVolumes: () async {
    if (!connection.isAttached) {
      throw const GraphQLDispatchDeferred();
    }
    final provider = serverProvider();
    if (provider == null || !provider.isAuthorized) {
      return [];
    }
    final result = await provider.getVolumes();
    if (!result.success) {
      throw Exception('Volume metadata unavailable');
    }
    return result.data;
  },
  loadPrice: (location) async {
    if (!connection.isAttached) {
      throw const GraphQLDispatchDeferred();
    }
    final provider = serverProvider();
    if (provider == null || !provider.isAuthorized) {
      return null;
    }
    if (location == null) {
      throw Exception('Volume location unavailable');
    }
    final result = await provider.getAdditionalPricing(location);
    if (!result.success || result.data == null) {
      throw Exception('Volume pricing unavailable');
    }
    return result.data!.perVolumeGb;
  },
  resize: (volume, size, onProgress) {
    if (connection.operations.pending.any(
      (operation) => operation.kind == OperationKind.resizeVolume,
    )) {
      return Future.syncValue(
        const OperationResult<ServerMutationResult<void>?>(
          OperationStatus.notSent,
        ),
      );
    }
    return connection.submit<ServerMutationResult<void>?>(
      OperationKind.resizeVolume,
      (owner) {
        final provider = serverProvider();
        final providerVolume = volume.providerVolume;
        if (provider == null ||
            !provider.isAuthorized ||
            providerVolume == null) {
          throw const OperationNotSent();
        }
        return ResizeVolumeOperation(
          volumes: owner.volumes,
          provider: provider,
        ).resize(
          name: volume.name,
          providerVolume: providerVolume,
          size: size,
          onProgress: onProgress,
        );
      },
    ).result;
  },
  showMessage: showMessage,
);

DnsRecordsCubit createDnsRecordsCubit(
  ServerConnection connection, {
  required ResourcesModel resources,
  required DnsProvider? Function() dnsProvider,
}) {
  DnsRecordsRepository? repository(
    ServerConnection owner, {
    required bool admitted,
  }) {
    final server = resources.servers
        .where((server) => server.uuid == owner.serverId)
        .firstOrNull;
    if (server == null) {
      return null;
    }
    return DnsRecordsRepository(
      api: owner.api,
      domain: server.domain,
      provider: dnsProvider(),
      canContinue: () => owner.isAttached && (admitted || connection.canRead),
    );
  }

  return DnsRecordsCubit(
    access: observeReadAccess(connection),
    read: () => connection.read(
      (owner) async =>
          await repository(owner, admitted: false)?.read() ??
          GenericResult(success: false, data: []),
    ),
    repair: () => connection.run<GenericResult<List<DesiredDnsRecord>>?>(
      OperationKind.applyChanges,
      (owner) {
        final bound = repository(owner, admitted: true);
        if (bound == null) {
          throw const OperationNotSent();
        }
        return bound.repair();
      },
    ),
  );
}

ServicesBloc createServicesBloc(
  ServerConnection connection, {
  required void Function(String) showMessage,
}) => ServicesBloc(
  services: observeConnection(
    connection: connection,
    read: (connection) => connection.services.value,
    changes: (connection) => connection.services.changes,
  ),
  refresh: () async {
    await connection.services.refresh(force: true);
  },
  restart: (id) => connection.run(
    OperationKind.manageServices,
    (owner) => owner.services.restart(id),
  ),
  move: (destinations) => connection.run(
    OperationKind.moveServices,
    (owner) => moveServices(owner.services, destinations),
  ),
  showMessage: showMessage,
);

ServerJobsBloc createServerJobsBloc(
  ServerConnection connection, {
  required void Function(String, {SnackBarBehavior? behavior}) showMessage,
}) => ServerJobsBloc(
  jobs: observeConnection(
    connection: connection,
    read: (connection) => connection.jobs.snapshot,
    changes: (connection) => connection.jobs.changes,
  ),
  removeJob: (uid) => connection.run(
    OperationKind.manageJobs,
    (owner) => owner.jobs.removeJob(uid),
  ),
  removeFinished: () => connection.run(
    OperationKind.manageJobs,
    (owner) => owner.jobs.removeAllFinished(),
  ),
  migrate: (destinations) => connection.run(
    OperationKind.migrateVolumes,
    (owner) => owner.jobs.migrateToBinds(destinations),
  ),
  showMessage: showMessage,
);

OperationsCubit createOperationsCubit(
  ServerConnection connection, {
  required void Function(String) showMessage,
}) => OperationsCubit(
  queue: connection.operations,
  remove: (id) async =>
      await connection.run(
        OperationKind.manageJobs,
        (owner) => removeOperationHistory(
          queue: owner.operations,
          jobs: owner.jobs,
          id: id,
          readJob: (uid) => owner.api.getServerJob(uid),
        ),
      ) ??
      false,
  showMessage: showMessage,
);
