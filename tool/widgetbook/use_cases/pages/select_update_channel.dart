import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/bloc/server_settings/server_settings_bloc.dart';
import 'package:selfprivacy/logic/connection/cache/cached_value.dart';
import 'package:selfprivacy/logic/models/job_draft.dart';
import 'package:selfprivacy/ui/pages/server/settings/update_channel/select_update_channel.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../../test/helpers/settings_page_scope.dart';
import '../../catalog_case.dart';
import '../../fixtures/models.dart';

@UseCase(name: 'Current', type: SelectUpdateChannelPage, path: '[Pages]')
Widget updateChannelCurrent(final BuildContext context) => _example('Current');

@UseCase(name: 'Custom', type: SelectUpdateChannelPage, path: '[Pages]')
Widget updateChannelCustom(final BuildContext context) => _example('Custom');

@UseCase(name: 'Empty', type: SelectUpdateChannelPage, path: '[Pages]')
Widget updateChannelEmpty(final BuildContext context) => _example('Empty');

@UseCase(name: 'Loading', type: SelectUpdateChannelPage, path: '[Pages]')
Widget updateChannelLoading(final BuildContext context) => _example('Loading');

@UseCase(name: 'Error', type: SelectUpdateChannelPage, path: '[Pages]')
Widget updateChannelError(final BuildContext context) => _example('Error');

@UseCase(name: 'Stale', type: SelectUpdateChannelPage, path: '[Pages]')
Widget updateChannelStale(final BuildContext context) => _example('Stale');

@UseCase(name: 'Queued', type: SelectUpdateChannelPage, path: '[Pages]')
Widget updateChannelQueued(final BuildContext context) => _example('Queued');

@UseCase(name: 'Applying', type: SelectUpdateChannelPage, path: '[Pages]')
Widget updateChannelApplying(final BuildContext context) =>
    _example('Applying');

CatalogCase _example(final String variant) => CatalogCase(
  id: 'SelectUpdateChannelPage/$variant',
  variant: variant,
  width: 360,
  host: PreviewHost.screen,
  height: 800,
  builder: (final context, final fixtures, final controller, final update) {
    final snapshot = CachedValue(
      support: DomainSupport.supported,
      data: variant == 'Loading' || variant == 'Error'
          ? null
          : demoUpdateChannels(
              custom: variant == 'Custom' || variant == 'Queued',
              empty: variant == 'Empty',
            ),
      isRefreshing: variant == 'Loading',
      freshness: variant == 'Stale' ? Freshness.stale : Freshness.fresh,
      lastError: variant == 'Error' || variant == 'Stale'
          ? StateError('offline')
          : null,
    );
    final makeState = switch (variant) {
      'Applying' => ServerSettingsApplying.new,
      'Loading' => ServerSettingsLoading.new,
      'Error' => ServerSettingsUnavailable.new,
      _ => ServerSettingsReady.new,
    };
    return SettingsPageScope(
      key: ValueKey(variant),
      state: makeState(
        settings: const CachedValue(),
        channels: snapshot,
        draft: [
          if (variant == 'Queued')
            ChangeUpdateChannelJob(
              channelId: 'stable',
              channelName: 'Stable channel',
            ),
        ],
      ),
      onEvent: (final event) => catalogActions.record(
        'Queue channel: ${(event as UpdateChannelSelected).channel.id}',
      ),
      onRefresh: () => catalogActions.record('Refresh channels'),
      child: const SelectUpdateChannelPage(),
    );
  },
);
