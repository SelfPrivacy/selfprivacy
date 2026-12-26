import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/config/connection_blocs.dart';
import 'package:selfprivacy/config/connection_observation.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/logic/bloc/backups/backups_bloc.dart';
import 'package:selfprivacy/logic/bloc/devices/devices_bloc.dart';
import 'package:selfprivacy/logic/bloc/groups/groups_bloc.dart';
import 'package:selfprivacy/logic/bloc/outdated_server_checker/outdated_server_checker_bloc.dart';
import 'package:selfprivacy/logic/bloc/recovery_key/recovery_key_bloc.dart';
import 'package:selfprivacy/logic/bloc/server_jobs/server_jobs_bloc.dart';
import 'package:selfprivacy/logic/bloc/server_logs/server_logs_bloc.dart';
import 'package:selfprivacy/logic/bloc/server_metadata/server_metadata_bloc.dart';
import 'package:selfprivacy/logic/bloc/server_settings/server_settings_bloc.dart';
import 'package:selfprivacy/logic/bloc/services/services_bloc.dart';
import 'package:selfprivacy/logic/bloc/tokens/tokens_bloc.dart';
import 'package:selfprivacy/logic/bloc/users/users_bloc.dart';
import 'package:selfprivacy/logic/bloc/volumes/volumes_bloc.dart';
import 'package:selfprivacy/logic/connection/server_connection.dart';
import 'package:selfprivacy/logic/cubit/app_readiness/app_readiness_cubit.dart';
import 'package:selfprivacy/logic/cubit/client_jobs/operations_cubit.dart';
import 'package:selfprivacy/logic/cubit/dns_records/dns_records_cubit.dart';
import 'package:selfprivacy/logic/cubit/server_installation/server_installation_cubit.dart';
import 'package:selfprivacy/logic/cubit/support_system/support_system_cubit.dart';
import 'package:selfprivacy/logic/get_it/resources_model.dart';
import 'package:selfprivacy/logic/providers/resolve_provider.dart';
import 'package:selfprivacy/logic/providers/server_metadata.dart';
import 'package:selfprivacy/utils/show_jobs_modal.dart';

class BlocAndProviderConfig extends StatelessWidget {
  const BlocAndProviderConfig({super.key, this.child});

  final Widget? child;

  @override
  Widget build(final BuildContext context) => MultiProvider(
    providers: [
      BlocProvider(create: (_) => SupportSystemCubit()),
      BlocProvider(
        create: (_) {
          final cubit = ServerInstallationCubit();
          unawaited(cubit.load());
          return cubit;
        },
        lazy: false,
      ),
      BlocProvider(create: (_) => AppReadinessCubit()),
      BlocProvider(create: (_) => TokensBloc()),
    ],
    child: child,
  );
}

class ServerBlocConfig extends StatefulWidget {
  const ServerBlocConfig({required this.connection, this.child, super.key});
  final ServerConnection connection;
  final Widget? child;
  @override
  State<ServerBlocConfig> createState() => _ServerBlocConfigState();
}

class _ServerBlocConfigState extends State<ServerBlocConfig> {
  late final UsersBloc usersBloc;
  late final GroupsBloc groupsBloc;
  late final ServicesBloc servicesBloc;
  late final BackupsBloc backupsBloc;
  late final DnsRecordsCubit dnsRecordsCubit;
  late final RecoveryKeyBloc recoveryKeyBloc;
  late final DevicesBloc devicesBloc;
  late final ServerJobsBloc serverJobsBloc;
  late final ServerMetadataBloc serverMetadataBloc;
  late final ServerSettingsBloc serverSettingsBloc;
  late final VolumesBloc volumesBloc;
  late final ServerLogsBloc serverLogsBloc;
  late final OutdatedServerCheckerBloc outdatedServerCheckerBloc;

  @override
  void initState() {
    super.initState();
    final connection = widget.connection;
    serverSettingsBloc = ServerSettingsBloc(
      connection: connection,
      showMessage: getIt<NavigationService>().showSnackBar,
    );
    usersBloc = createUsersBloc(connection);
    groupsBloc = GroupsBloc(
      groups: observeConnection(
        connection: connection,
        read: (final connection) => connection.groups.value,
        changes: (final connection) => connection.groups.changes,
      ),
      refresh: () async {
        await connection.groups.refresh(force: true);
      },
    );
    servicesBloc = createServicesBloc(
      connection,
      showMessage: getIt<NavigationService>().showSnackBar,
    );
    backupsBloc = createBackupsBloc(
      connection,
      resources: getIt<ResourcesModel>(),
      showMessage: getIt<NavigationService>().showSnackBar,
    );
    dnsRecordsCubit = createDnsRecordsCubit(
      connection,
      resources: getIt<ResourcesModel>(),
      dnsProvider: () =>
          resolveDnsProvider(getIt<ResourcesModel>(), connection.serverId),
    );
    recoveryKeyBloc = createRecoveryKeyBloc(connection);
    devicesBloc = createDevicesBloc(
      connection,
      showMessage: getIt<NavigationService>().showSnackBar,
    );
    serverJobsBloc = createServerJobsBloc(
      connection,
      showMessage: getIt<NavigationService>().showSnackBar,
    );
    serverMetadataBloc = ServerMetadataBloc(
      isAttached: () => connection.isAttached,
      connectionChanges: connection.changes,
      onFailure: () =>
          getIt<NavigationService>().showSnackBar('basis.network_error'.tr()),
      loadMetadata: () async {
        if (!connection.isAttached) {
          return [];
        }
        final server = getIt<ResourcesModel>().servers
            .where((final server) => server.uuid == connection.serverId)
            .firstOrNull;
        if (server == null) {
          return [];
        }
        return fetchServerMetadata(
          server: server,
          serverProvider: resolveServerProvider(
            getIt<ResourcesModel>(),
            connection.serverId,
          ),
          dnsProvider: resolveDnsProvider(
            getIt<ResourcesModel>(),
            connection.serverId,
          ),
        );
      },
    );
    volumesBloc = createVolumesBloc(
      connection,
      providerChanges: getIt<ResourcesModel>().statusStream.where(
        (final event) => event is ChangedServerProviderCredentials,
      ),
      serverProvider: () =>
          resolveServerProvider(getIt<ResourcesModel>(), connection.serverId),
      showMessage: getIt<NavigationService>().showSnackBar,
    );
    serverLogsBloc = createServerLogsBloc(connection);
    outdatedServerCheckerBloc = OutdatedServerCheckerBloc(
      versions: observeConnection(
        connection: connection,
        read: (final connection) => connection.cache.apiVersion.value,
        changes: (final connection) => connection.cache.apiVersion.stream,
      ),
    );
  }

  @override
  Widget build(final BuildContext context) => MultiProvider(
    providers: [
      Provider<ServerConnection>.value(value: widget.connection),
      BlocProvider(create: (_) => serverSettingsBloc, lazy: false),
      BlocProvider(
        create: (_) => createOperationsCubit(
          widget.connection,
          showMessage: getIt<NavigationService>().showSnackBar,
        ),
        lazy: false,
      ),
      BlocProvider(create: (final _) => usersBloc, lazy: false),
      BlocProvider(create: (final _) => groupsBloc, lazy: false),
      BlocProvider(create: (final _) => servicesBloc, lazy: false),
      BlocProvider(create: (final _) => backupsBloc, lazy: false),
      BlocProvider(create: (final _) => dnsRecordsCubit, lazy: false),
      BlocProvider(create: (final _) => recoveryKeyBloc, lazy: false),
      BlocProvider(create: (final _) => devicesBloc, lazy: false),
      BlocProvider(create: (final _) => serverJobsBloc, lazy: false),
      BlocProvider(create: (final _) => serverMetadataBloc, lazy: false),
      BlocProvider(create: (final _) => volumesBloc, lazy: false),
      BlocProvider(
        create: (final _) => createJobsCubit(
          widget.connection,
          resources: getIt<ResourcesModel>(),
          dnsProvider: () => resolveDnsProvider(
            getIt<ResourcesModel>(),
            widget.connection.serverId,
          ),
          showMessage: getIt<NavigationService>().showSnackBar,
        ),
      ),
      BlocProvider(create: (final _) => serverLogsBloc, lazy: false),
      BlocProvider(create: (final _) => outdatedServerCheckerBloc, lazy: false),
    ],
    child: BlocListener<OperationsCubit, OperationsState>(
      listenWhen: (final previous, final next) =>
          previous.focusId != next.focusId && next.focusId != null,
      listener: (final context, _) {
        unawaited(showModalJobsSheet(context: context));
      },
      child: widget.child,
    ),
  );
}
