import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/bloc/server_settings/server_settings_bloc.dart';
import 'package:selfprivacy/logic/connection/cache/cached_value.dart';
import 'package:selfprivacy/logic/models/job_draft.dart';
import 'package:selfprivacy/ui/atoms/list_tiles/section_title.dart';
import 'package:selfprivacy/ui/atoms/not_applied_label.dart';
import 'package:selfprivacy/ui/layouts/brand_hero_screen.dart';
import 'package:selfprivacy/ui/molecules/cards/status_card.dart';
import 'package:selfprivacy/ui/molecules/timezone_selection_tile.dart';
import 'package:selfprivacy/ui/router/router.dart';
import 'package:selfprivacy/utils/extensions/duration.dart';
import 'package:selfprivacy/utils/show_jobs_modal.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:timezone/timezone.dart';

part 'timezone/select_timezone.dart';

@RoutePage()
class ServerSettingsPage extends StatelessWidget {
  const ServerSettingsPage({super.key});

  @override
  Widget build(final BuildContext context) {
    final bloc = context.watch<ServerSettingsBloc>();
    final state = bloc.state;
    final data = state.settings.data;
    final staleSnapshots =
        <CachedValue<Object>>[
          state.settings,
          state.channels,
          state.policy,
          state.telemetry,
        ].where(
          (final snapshot) =>
              snapshot.support != DomainSupport.unsupported &&
              snapshot.data != null &&
              (snapshot.freshness == Freshness.stale ||
                  snapshot.lastError != null),
        );
    Widget subtitle(final String text, {required final bool modified}) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Text(text), if (modified) const NotAppliedLabel()],
        );
    Widget settingsRow(final Widget child) => Skeletonizer(
      enabled:
          data == null &&
          state.settings.lastError == null &&
          state.settings.support != DomainSupport.unsupported,
      child: child,
    );
    Widget toggle({
      required final String title,
      required final String hint,
      required final bool? value,
      required final bool modified,
      required final ValueChanged<bool> onChanged,
      final bool enabled = true,
    }) => settingsRow(
      value == null
          ? ListTile(
              title: Text(title.tr(context: context)),
              subtitle: Text(hint.tr(context: context)),
              trailing: Text(context.tr('basis.no_data')),
              enabled: false,
            )
          : SwitchListTile.adaptive(
              value: value,
              title: Text(title.tr(context: context)),
              subtitle: subtitle(hint.tr(context: context), modified: modified),
              onChanged: state.canEditSettings && enabled ? onChanged : null,
            ),
    );
    Widget section(final String key) =>
        SectionTitle(title: key.tr(context: context));
    final scrollBehavior = ScrollConfiguration.of(context);
    return RefreshIndicator(
      onRefresh: bloc.refresh,
      child: ScrollConfiguration(
        behavior: scrollBehavior.copyWith(
          physics: AlwaysScrollableScrollPhysics(
            parent: scrollBehavior.getScrollPhysics(context),
          ),
        ),
        child: BrandHeroScreen(
          hasFlashButton: true,
          heroIcon: Icons.settings_outlined,
          heroTitle: context.tr('server.settings'),
          children: state is ServerSettingsDetached
              ? [Text(context.tr('basis.no_data'))]
              : [
                  if (state is ServerSettingsApplying)
                    StatusCard(
                      icon: Icons.pending_actions_outlined,
                      message: context.tr('data_status.applying'),
                      onTap: () =>
                          unawaited(showModalJobsSheet(context: context)),
                      isNavigation: true,
                    ),
                  if (staleSnapshots.isNotEmpty)
                    StatusCard.stale(
                      context: context,
                      onRefresh: bloc.refresh,
                      refreshing: staleSnapshots.any(
                        (final snapshot) => snapshot.isRefreshing,
                      ),
                    ),
                  _SettingsStatus(
                    snapshot: state.settings,
                    title: context.tr('server.settings'),
                    errorTitle: context.tr('server.settings_status.load_error'),
                    onRefresh: bloc.refresh,
                  ),
                  section('server.settings_sections.updates'),
                  if (state.channels.support != DomainSupport.unsupported) ...[
                    Skeletonizer(
                      enabled:
                          state.channels.data == null &&
                          state.channels.lastError == null,
                      child: ListTile(
                        title: Text(context.tr('server.update_channel.title')),
                        subtitle: subtitle(
                          state.channelName ?? context.tr('basis.no_data'),
                          modified:
                              state.pending<ChangeUpdateChannelJob>() != null,
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        enabled: state.canEditChannels,
                        onTap: () => unawaited(
                          context.pushRoute(const SelectUpdateChannelRoute()),
                        ),
                      ),
                    ),
                    _SettingsStatus(
                      snapshot: state.channels,
                      title: context.tr('server.update_channel.title'),
                      errorTitle: context.tr('server.update_channel.error'),
                      onRefresh: bloc.refresh,
                    ),
                  ],
                  toggle(
                    title: 'server.allow_autoupgrade',
                    hint: 'server.allow_autoupgrade_hint',
                    value: state.autoUpgrade,
                    modified:
                        state.pending<ChangeAutoUpgradeSettingsJob>() != null &&
                        state.autoUpgrade != data?.autoUpgradeSettings.enable,
                    onChanged: (final value) =>
                        bloc.add(AutoUpgradeChanged(enabled: value)),
                  ),
                  toggle(
                    title: 'server.reboot_after_upgrade',
                    hint: 'server.reboot_after_upgrade_hint',
                    value: state.allowReboot,
                    enabled: state.autoUpgrade ?? false,
                    modified:
                        state.pending<ChangeAutoUpgradeSettingsJob>() != null &&
                        state.allowReboot !=
                            data?.autoUpgradeSettings.allowReboot,
                    onChanged: (final value) =>
                        bloc.add(RebootAfterUpgradeChanged(enabled: value)),
                  ),
                  section('server.settings_sections.access'),
                  if (state.policy.support != DomainSupport.unsupported) ...[
                    Skeletonizer(
                      enabled:
                          state.policy.data == null &&
                          state.policy.lastError == null,
                      child: ListTile(
                        title: Text(
                          context.tr('server.credential_policy.title'),
                        ),
                        subtitle: subtitle(
                          state.credentialPolicy?.translationKey.tr(
                                context: context,
                              ) ??
                              context.tr('basis.no_data'),
                          modified:
                              state.pending<ChangeCredentialPolicyJob>() !=
                              null,
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        enabled: state.canEditPolicy,
                        onTap: () => unawaited(
                          context.pushRoute(const CredentialPolicyRoute()),
                        ),
                      ),
                    ),
                    _SettingsStatus(
                      snapshot: state.policy,
                      title: context.tr('server.credential_policy.title'),
                      errorTitle: context.tr('server.credential_policy.error'),
                      onRefresh: bloc.refresh,
                    ),
                  ],
                  toggle(
                    title: 'server.enable_ssh',
                    hint: 'server.enable_ssh_hint',
                    value: state.sshEnabled,
                    modified: state.pending<ChangeSshSettingsJob>() != null,
                    onChanged: (final value) =>
                        bloc.add(SshSettingChanged(enabled: value)),
                  ),
                  section('server.settings_sections.system'),
                  settingsRow(
                    ListTile(
                      title: Text(context.tr('server.server_timezone')),
                      subtitle: subtitle(
                        state.timezone ?? context.tr('basis.no_data'),
                        modified:
                            state.pending<ChangeServerTimezoneJob>() != null,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      enabled: state.canEditSettings,
                      onTap: () => unawaited(
                        context.pushRoute(const SelectTimezoneRoute()),
                      ),
                    ),
                  ),
                  if (state.telemetry.support != DomainSupport.unsupported) ...[
                    section('server.settings_sections.diagnostics'),
                    Skeletonizer(
                      enabled:
                          state.telemetry.data == null &&
                          state.telemetry.lastError == null,
                      child: ListTile(
                        title: Text(context.tr('server.telemetry.title')),
                        subtitle: subtitle(
                          state.telemetry.data == null
                              ? context.tr('basis.no_data')
                              : ((state
                                                .pending<
                                                  ChangeTelemetrySettingsJob
                                                >()
                                                ?.settings
                                                .enable ??
                                            state.telemetry.data!.enable)
                                        ? 'server.telemetry.status.enabled'
                                        : 'server.telemetry.status.disabled')
                                    .tr(context: context),
                          modified:
                              state.pending<ChangeTelemetrySettingsJob>() !=
                              null,
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        enabled: state.canEditTelemetry,
                        onTap: () => unawaited(
                          context.pushRoute(const TelemetryRoute()),
                        ),
                      ),
                    ),
                    _SettingsStatus(
                      snapshot: state.telemetry,
                      title: context.tr('server.telemetry.title'),
                      errorTitle: context.tr('server.telemetry.error'),
                      onRefresh: bloc.refresh,
                    ),
                  ],
                ],
        ),
      ),
    );
  }
}

class _SettingsStatus extends StatelessWidget {
  const _SettingsStatus({
    required this.snapshot,
    required this.title,
    required this.errorTitle,
    required this.onRefresh,
  });
  final CachedValue<Object> snapshot;
  final String title;
  final String errorTitle;
  final VoidCallback onRefresh;

  @override
  Widget build(final BuildContext context) {
    if (snapshot.support == DomainSupport.unsupported) {
      return StatusCard(
        icon: Icons.info_outline,
        title: title,
        message: context.tr('basis.feature_unsupported'),
      );
    }
    if (snapshot.data == null && snapshot.lastError != null) {
      return StatusCard.loadError(
        context: context,
        title: errorTitle,
        onRetry: onRefresh,
        retrying: snapshot.isRefreshing,
      );
    }
    return const SizedBox.shrink();
  }
}
