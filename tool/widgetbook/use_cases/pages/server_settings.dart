import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/bloc/server_settings/server_settings_bloc.dart';
import 'package:selfprivacy/logic/connection/cache/cached_value.dart';
import 'package:selfprivacy/logic/models/credential_policy.dart';
import 'package:selfprivacy/logic/models/job_draft.dart';
import 'package:selfprivacy/ui/pages/server/settings/server_settings.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../../test/helpers/fixtures/system_settings_fixtures.dart';
import '../../../../test/helpers/fixtures/telemetry_fixtures.dart';
import '../../../../test/helpers/settings_page_scope.dart';
import '../../catalog_case.dart';
import '../../fixtures/models.dart';

@UseCase(name: 'Current', type: ServerSettingsPage, path: '[Pages]')
Widget settingsCurrent(final BuildContext context) => _example('Current');

@UseCase(name: 'Auto upgrade off', type: ServerSettingsPage, path: '[Pages]')
Widget settingsAutoUpgradeOff(final BuildContext context) =>
    _example('Auto upgrade off');

@UseCase(name: 'Modified', type: ServerSettingsPage, path: '[Pages]')
Widget settingsModified(final BuildContext context) => _example('Modified');

@UseCase(name: 'Applying', type: ServerSettingsPage, path: '[Pages]')
Widget settingsApplying(final BuildContext context) => _example('Applying');

@UseCase(name: 'Loading', type: ServerSettingsPage, path: '[Pages]')
Widget settingsLoading(final BuildContext context) => _example('Loading');

@UseCase(name: 'Stale', type: ServerSettingsPage, path: '[Pages]')
Widget settingsStale(final BuildContext context) => _example('Stale');

@UseCase(name: 'Partial', type: ServerSettingsPage, path: '[Pages]')
Widget settingsPartial(final BuildContext context) => _example('Partial');

@UseCase(name: 'Unsupported', type: ServerSettingsPage, path: '[Pages]')
Widget settingsUnsupported(final BuildContext context) =>
    _example('Unsupported');

@UseCase(name: 'Wide', type: ServerSettingsPage, path: '[Pages]')
Widget settingsWide(final BuildContext context) => _example('Wide');

CatalogCase _example(final String variant) => CatalogCase(
  id: 'ServerSettingsPage/$variant',
  variant: variant,
  width: variant == 'Wide' ? 800 : 360,
  host: PreviewHost.screen,
  height: 1280,
  builder: (final context, final fixtures, final controller, final update) {
    final createState = switch (variant) {
      'Loading' => ServerSettingsLoading.new,
      'Applying' => ServerSettingsApplying.new,
      _ => ServerSettingsReady.new,
    };
    return SettingsPageScope(
      state: createState(
        settings: CachedValue(
          support: DomainSupport.supported,
          data: variant == 'Loading' || variant == 'Partial'
              ? null
              : aSystemSettings(
                  autoUpgrade: variant != 'Auto upgrade off',
                  allowReboot: variant == 'Auto upgrade off',
                ),
          freshness: variant == 'Stale' ? Freshness.stale : Freshness.fresh,
          isRefreshing: variant == 'Loading',
          lastError: variant == 'Partial' || variant == 'Stale'
              ? StateError('offline')
              : null,
        ),
        channels: CachedValue(
          support: variant == 'Unsupported'
              ? DomainSupport.unsupported
              : DomainSupport.supported,
          data: variant == 'Loading' || variant == 'Unsupported'
              ? null
              : demoUpdateChannels(),
          freshness: variant == 'Stale' ? Freshness.stale : Freshness.fresh,
          isRefreshing: variant == 'Loading',
        ),
        policy: CachedValue(
          support: variant == 'Unsupported'
              ? DomainSupport.unsupported
              : DomainSupport.supported,
          data: variant == 'Loading' || variant == 'Unsupported'
              ? null
              : CredentialPolicy.any,
          freshness: variant == 'Stale' ? Freshness.stale : Freshness.fresh,
          isRefreshing: variant == 'Loading',
        ),
        telemetry: CachedValue(
          support: variant == 'Unsupported'
              ? DomainSupport.unsupported
              : DomainSupport.supported,
          data: variant == 'Loading' || variant == 'Unsupported'
              ? null
              : aTelemetrySettings(),
          freshness: variant == 'Stale' ? Freshness.stale : Freshness.fresh,
          isRefreshing: variant == 'Loading',
        ),
        draft: [
          if (variant == 'Modified')
            ChangeTelemetrySettingsJob(
              settings: aTelemetryUpdate(),
              id: 'telemetry',
            ),
          if (variant == 'Modified') ...[
            ChangeSshSettingsJob(enable: false, id: 'ssh'),
            ChangeServerTimezoneJob(timezone: 'UTC', id: 'timezone'),
            ChangeCredentialPolicyJob(
              policy: CredentialPolicy.mfa,
              id: 'policy',
            ),
          ],
        ],
      ),
      onEvent: (final event) =>
          catalogActions.record(event.runtimeType.toString()),
      onRefresh: () => catalogActions.record('Refresh settings'),
      child: const ServerSettingsPage(),
    );
  },
);
