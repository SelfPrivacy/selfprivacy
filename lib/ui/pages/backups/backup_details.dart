import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/bloc/backups/backups_bloc.dart';
import 'package:selfprivacy/logic/bloc/server_jobs/server_jobs_bloc.dart';
import 'package:selfprivacy/logic/bloc/services/services_bloc.dart';
import 'package:selfprivacy/logic/bloc/tokens/tokens_bloc.dart';
import 'package:selfprivacy/logic/cubit/app_readiness/app_readiness_cubit.dart';
import 'package:selfprivacy/logic/models/backup.dart';
import 'package:selfprivacy/logic/models/hive/backups_credential.dart';
import 'package:selfprivacy/logic/models/json/server_job.dart';
import 'package:selfprivacy/logic/models/provider_credential_reference.dart';
import 'package:selfprivacy/logic/models/service.dart';
import 'package:selfprivacy/logic/models/state_types.dart';
import 'package:selfprivacy/ui/atoms/buttons/brand_button.dart';
import 'package:selfprivacy/ui/atoms/icons/brand_icons.dart';
import 'package:selfprivacy/ui/atoms/list_tiles/section_headline.dart';
import 'package:selfprivacy/ui/helpers/modals.dart';
import 'package:selfprivacy/ui/layouts/brand_hero_screen.dart';
import 'package:selfprivacy/ui/molecules/cards/server_job_card.dart';
import 'package:selfprivacy/ui/molecules/list_items/snapshot_item.dart';
import 'package:selfprivacy/ui/organisms/modals/backups/change_period_modal.dart';
import 'package:selfprivacy/ui/organisms/modals/backups/change_rotation_quotas_modal.dart';
import 'package:selfprivacy/ui/organisms/modals/backups/copy_encryption_key_modal.dart';
import 'package:selfprivacy/ui/organisms/modals/backups/create_backups_modal.dart';
import 'package:selfprivacy/ui/router/router.dart';
import 'package:selfprivacy/utils/extensions/duration.dart';

@RoutePage()
class BackupDetailsPage extends StatelessWidget {
  const BackupDetailsPage({super.key});

  Future<void> _setUpBackupStorage(final BuildContext context) async {
    final server = context.read<AppReadinessCubit>().state;
    final backups = context.read<BackupsBloc>();
    final state = backups.state;
    if (server is! ServerConfigured ||
        state is! BackupsUninitialized ||
        backups.isClosed) {
      return;
    }

    if (state.backblazeBucket != null) {
      backups.add(const InitializeBackupsRepository());
      return;
    }

    final credentials = context.read<TokensBloc>().state.backupsCredentials;
    if (credentials.isEmpty) {
      await context.pushRoute<void>(
        AddProviderTokenRoute(kind: ProviderCredentialKind.backups),
      );
      return;
    }

    final credential = credentials.length == 1
        ? credentials.single.data
        : await showDialog<BackupsCredential>(
            context: context,
            useRootNavigator: false,
            builder: (final context) => SimpleDialog(
              title: Text(context.tr('backup.select_credential')),
              children: [
                for (final entry in credentials)
                  SimpleDialogOption(
                    onPressed: () => Navigator.of(context).pop(entry.data),
                    child: Text(entry.data.maskedTokenId),
                  ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(context.tr('basis.cancel')),
                  ),
                ),
              ],
            ),
          );
    if (credential == null || !context.mounted || backups.isClosed) {
      return;
    }

    final activeServer = context.read<AppReadinessCubit>().state;
    final currentState = backups.state;
    if (activeServer is! ServerConfigured ||
        activeServer.server.uuid != server.server.uuid ||
        !identical(context.read<BackupsBloc>(), backups) ||
        currentState is! BackupsUninitialized ||
        currentState.backblazeBucket != null ||
        !context.read<TokensBloc>().state.backupsCredentials.any(
          (final entry) => identical(entry.data, credential),
        )) {
      return;
    }

    backups.add(InitializeBackupsRepository(credential));
  }

  @override
  Widget build(final BuildContext context) {
    final bool isReady =
        context.watch<AppReadinessCubit>().state is ServerConfigured;
    final BackupsState backupsState = context.watch<BackupsBloc>().state;
    final bool isBackupInitialized = backupsState.isInitialized;
    final StateType providerState = isReady && isBackupInitialized
        ? StateType.stable
        : StateType.uninitialized;
    final bool preventActions = backupsState.preventActions;
    final List<Backup> backups = backupsState.backups;
    final List<Service> services = context
        .watch<ServicesBloc>()
        .state
        .servicesThatCanBeBackedUp
        .where((final service) => service.isEnabled)
        .toList();
    final Duration? autobackupPeriod = backupsState.autobackupPeriod;
    final List<ServerJob> backupJobs = context
        .watch<ServerJobsBloc>()
        .state
        .backupJobList
        .where((final job) => job.status != JobStatusEnum.finished)
        .toList();

    final TokensState tokensState = context.watch<TokensBloc>().state;

    if (!isReady) {
      return BrandHeroScreen(
        heroIcon: BrandIcons.save,
        heroTitle: context.tr('backup.card_title'),
        heroSubtitle: context.tr('not_ready_card.in_menu'),
        children: const [],
      );
    }

    if (backupsState is BackupsUnavailable) {
      return BrandHeroScreen(
        heroIcon: BrandIcons.save,
        heroTitle: context.tr('backup.card_title'),
        children: [
          Text(
            (backupsState.isUnsupported
                    ? 'basis.feature_unsupported'
                    : 'basis.network_error')
                .tr(context: context),
          ),
        ],
      );
    }

    if (!isBackupInitialized) {
      return BrandHeroScreen(
        heroIcon: BrandIcons.save,
        heroTitle: context.tr('backup.card_title'),
        heroSubtitle: context.tr('backup.description'),
        children: [
          if (preventActions)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator.adaptive(),
              ),
            ),
          if (!preventActions)
            BrandButton.filled(
              onPressed: () => _setUpBackupStorage(context),
              title: switch (backupsState.backblazeBucket) {
                null when tokensState.backupsCredentials.isEmpty => context.tr(
                  'tokens.add_backups_token',
                ),
                null => context.tr('backup.initialize'),
                _ => context.tr('backup.retry_initialization'),
              },
            ),
        ],
      );
    }

    final Color? overrideColor = preventActions
        ? Theme.of(context).colorScheme.secondary
        : null;

    return BrandHeroScreen(
      heroIcon: BrandIcons.save,
      heroTitle: context.tr('backup.card_title'),
      heroSubtitle: context.tr('backup.description'),
      children: [
        ListTile(
          onTap: preventActions
              ? null
              : () async {
                  await showModalBottomSheet(
                    useRootNavigator: false,
                    context: context,
                    isScrollControlled: true,
                    builder: (final BuildContext context) =>
                        DraggableScrollableSheet(
                          expand: false,
                          maxChildSize: 0.9,
                          minChildSize: 0.4,
                          initialChildSize: 0.6,
                          builder: (final context, final scrollController) =>
                              CreateBackupsModal(
                                services: services,
                                scrollController: scrollController,
                              ),
                        ),
                  );
                },
          leading: Icon(Icons.add_circle_outline_rounded, color: overrideColor),
          title: Text(
            context.tr('backup.create_new'),
            style: TextStyle(color: overrideColor),
          ),
        ),
        ListTile(
          onTap: preventActions
              ? null
              : () async {
                  await showModalBottomSheet(
                    useRootNavigator: false,
                    context: context,
                    isScrollControlled: true,
                    builder: (final BuildContext context) =>
                        DraggableScrollableSheet(
                          expand: false,
                          maxChildSize: 0.9,
                          minChildSize: 0.4,
                          initialChildSize: 0.6,
                          builder: (final context, final scrollController) =>
                              ChangeAutobackupsPeriodModal(
                                scrollController: scrollController,
                              ),
                        ),
                  );
                },
          leading: Icon(Icons.manage_history_outlined, color: overrideColor),
          title: Text(
            context.tr('backup.autobackup_period_title'),
            style: TextStyle(color: overrideColor),
          ),
          subtitle: Text(
            style: TextStyle(color: overrideColor),
            autobackupPeriod != null
                ? context.tr(
                    'backup.autobackup_period_subtitle',
                    namedArgs: {
                      'period': autobackupPeriod.toPrettyString(context.locale),
                    },
                  )
                : context.tr('backup.autobackup_period_never'),
          ),
        ),
        ListTile(
          onTap: preventActions
              ? null
              : () async {
                  await showModalBottomSheet(
                    useRootNavigator: false,
                    context: context,
                    isScrollControlled: true,
                    builder: (final BuildContext context) =>
                        DraggableScrollableSheet(
                          expand: false,
                          maxChildSize: 0.9,
                          minChildSize: 0.4,
                          initialChildSize: 0.6,
                          builder: (final context, final scrollController) =>
                              ChangeRotationQuotasModal(
                                scrollController: scrollController,
                              ),
                        ),
                  );
                },
          leading: Icon(Icons.auto_delete_outlined, color: overrideColor),
          title: Text(
            context.tr('backup.rotation_quotas_title'),
            style: TextStyle(color: overrideColor),
          ),
        ),
        ListTile(
          onTap: preventActions
              ? null
              : () async {
                  await showModalBottomSheet(
                    useRootNavigator: false,
                    context: context,
                    isScrollControlled: true,
                    builder: (final BuildContext context) =>
                        DraggableScrollableSheet(
                          expand: false,
                          maxChildSize: 0.9,
                          minChildSize: 0.5,
                          initialChildSize: 0.7,
                          builder: (final context, final scrollController) =>
                              CopyEncryptionKeyModal(
                                scrollController: scrollController,
                              ),
                        ),
                  );
                },
          leading: Icon(Icons.key_outlined, color: overrideColor),
          title: Text(
            context.tr('backup.backups_encryption_key'),
            style: TextStyle(color: overrideColor),
          ),
          subtitle: Text(
            context.tr('backup.backups_encryption_key_subtitle'),
            style: TextStyle(color: overrideColor),
          ),
        ),
        const SizedBox(height: 8),
        const Divider(),
        const SizedBox(height: 8),
        if (backupJobs.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeadline(title: context.tr('backup.pending_jobs')),
              for (final job in backupJobs)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ServerJobCard(serverJob: job),
                ),
            ],
          ),
        if (isBackupInitialized)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeadline(
                title: context.tr('backup.latest_snapshots'),
                subtitle: context.tr('backup.latest_snapshots_subtitle'),
              ),
              if (backups.isEmpty)
                ListTile(
                  leading: Icon(Icons.error_outline, color: overrideColor),
                  title: Text(
                    context.tr('backup.no_backups'),
                    style: TextStyle(color: overrideColor),
                  ),
                ),
              if (backups.isNotEmpty)
                Column(
                  children: backups
                      .take(15)
                      .map(
                        (final Backup backup) => SnapshotItem(
                          backup: backup,
                          preventActions: preventActions,
                          overrideColor: overrideColor,
                        ),
                      )
                      .toList(),
                ),
              if (backups.isNotEmpty && backups.length > 15)
                ListTile(
                  title: Text(context.tr('backup.show_more')),
                  leading: const Icon(Icons.arrow_drop_down),
                  onTap: () =>
                      context.pushRoute(BackupsListRoute(service: null)),
                ),
            ],
          ),
        const SizedBox(height: 8),
        const Divider(),
        const SizedBox(height: 8),
        if (providerState != StateType.uninitialized)
          Column(
            children: [
              ListTile(
                title: Text(
                  context.tr('backup.refetch_backups'),
                  style: TextStyle(color: overrideColor),
                ),
                subtitle: Text(
                  context.tr('backup.refetch_backups_subtitle'),
                  style: TextStyle(color: overrideColor),
                ),
                leading: Icon(Icons.cached_outlined, color: overrideColor),
                isThreeLine: true,
                onTap: preventActions
                    ? null
                    : () => context.read<BackupsBloc>().add(
                        const ForceSnapshotListUpdate(),
                      ),
              ),
              ListTile(
                title: Text(
                  context.tr('backup.detach_repository'),
                  style: TextStyle(
                    color: preventActions
                        ? Theme.of(context).colorScheme.secondary
                        : Theme.of(context).colorScheme.error,
                  ),
                ),
                subtitle: Text(
                  context.tr('backup.detach_repository_subtitle'),
                  style: TextStyle(color: overrideColor),
                ),
                leading: Icon(
                  Icons.link_off_outlined,
                  color: preventActions
                      ? Theme.of(context).colorScheme.secondary
                      : Theme.of(context).colorScheme.error,
                ),
                isThreeLine: true,
                onTap: preventActions
                    ? null
                    : () {
                        showPopUpAlert(
                          context: context,
                          alertTitle: context.tr('backup.detach_repository'),
                          description: context.tr(
                            'backup.detach_repository_confirm',
                          ),
                          actionButtonTitle: context.tr(
                            'backup.detach_repository_button',
                          ),
                          actionButtonOnPressed: () {
                            context.read<BackupsBloc>().add(
                              const RemoveBackupsRepository(),
                            );
                          },
                        );
                      },
              ),
            ],
          ),
      ],
    );
  }
}
