import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/bloc/server_settings/server_settings_bloc.dart';
import 'package:selfprivacy/logic/connection/cache/cached_value.dart';
import 'package:selfprivacy/logic/models/job_draft.dart';
import 'package:selfprivacy/ui/pages/server/settings/telemetry/telemetry.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../../test/helpers/fixtures/telemetry_fixtures.dart';
import '../../../../test/helpers/settings_page_scope.dart';
import '../../catalog_case.dart';
import '../../preparation.dart';

@UseCase(name: 'Disabled', type: TelemetryPage, path: '[Pages]')
Widget telemetryDisabled(final BuildContext context) => _example('Disabled');

@UseCase(name: 'Enabled', type: TelemetryPage, path: '[Pages]')
Widget telemetryEnabled(final BuildContext context) => _example('Enabled');

@UseCase(name: 'No headers', type: TelemetryPage, path: '[Pages]')
Widget telemetryNoHeaders(final BuildContext context) => _example('No headers');

@UseCase(name: 'Memory tracing', type: TelemetryPage, path: '[Pages]')
Widget telemetryMemoryTracing(final BuildContext context) =>
    _example('Memory tracing');

@UseCase(name: 'Invalid endpoint', type: TelemetryPage, path: '[Pages]')
Widget telemetryInvalidEndpoint(final BuildContext context) =>
    _example('Invalid endpoint');

@UseCase(name: 'Header replacement', type: TelemetryPage, path: '[Pages]')
Widget telemetryHeaderreplacement(final BuildContext context) =>
    _example('Header replacement');

@UseCase(name: 'Header removal', type: TelemetryPage, path: '[Pages]')
Widget telemetryHeaderRemoval(final BuildContext context) =>
    _example('Header removal');

@UseCase(name: 'Queued', type: TelemetryPage, path: '[Pages]')
Widget telemetryQueued(final BuildContext context) => _example('Queued');

@UseCase(name: 'Applying', type: TelemetryPage, path: '[Pages]')
Widget telemetryApplying(final BuildContext context) => _example('Applying');

@UseCase(name: 'Loading', type: TelemetryPage, path: '[Pages]')
Widget telemetryLoading(final BuildContext context) => _example('Loading');

@UseCase(name: 'Error', type: TelemetryPage, path: '[Pages]')
Widget telemetryError(final BuildContext context) => _example('Error');

@UseCase(name: 'Stale', type: TelemetryPage, path: '[Pages]')
Widget telemetryStale(final BuildContext context) => _example('Stale');

@UseCase(name: 'Unsupported', type: TelemetryPage, path: '[Pages]')
Widget telemetryUnsupported(final BuildContext context) =>
    _example('Unsupported');

@UseCase(name: 'Wide', type: TelemetryPage, path: '[Pages]')
Widget telemetryWide(final BuildContext context) => _example('Wide');

CatalogCase _example(final String variant) => CatalogCase(
  id: 'TelemetryPage/$variant',
  variant: variant,
  width: variant == 'Wide' ? 640 : 360,
  height: ['Loading', 'Error', 'Unsupported'].contains(variant) ? 800 : 1760,
  host: PreviewHost.screen,
  prepare: switch (variant) {
    'Invalid endpoint' => PreviewAction.invalidTelemetryEndpoint,
    'Header replacement' => PreviewAction.replaceTelemetryHeader,
    'Header removal' => PreviewAction.removeTelemetryHeader,
    _ => null,
  },
  builder: (final context, final fixtures, final controller, final update) {
    final settings = aTelemetrySettings(
      enable: variant != 'Disabled',
      headerNames: variant == 'No headers'
          ? const []
          : const ['authorization', 'obsolete'],
      memoryTracingEnabled: variant == 'Memory tracing',
    );
    final loaded = !['Loading', 'Error', 'Unsupported'].contains(variant);
    final snapshot = CachedValue(
      data: loaded ? settings : null,
      support: variant == 'Unsupported'
          ? DomainSupport.unsupported
          : DomainSupport.supported,
      freshness: variant == 'Stale' ? Freshness.stale : Freshness.fresh,
      lastError: variant == 'Error' ? StateError('offline') : null,
      isRefreshing: variant == 'Loading',
    );
    final state = switch (variant) {
      'Applying' => ServerSettingsApplying(
        settings: const CachedValue(),
        channels: const CachedValue(),
        telemetry: snapshot,
      ),
      'Loading' => ServerSettingsLoading(
        settings: const CachedValue(),
        channels: const CachedValue(),
        telemetry: snapshot,
      ),
      'Error' || 'Unsupported' => ServerSettingsUnavailable(
        settings: const CachedValue(),
        channels: const CachedValue(),
        telemetry: snapshot,
      ),
      _ => ServerSettingsReady(
        settings: const CachedValue(),
        channels: const CachedValue(),
        telemetry: snapshot,
        draft: [
          if (variant == 'Queued')
            ChangeTelemetrySettingsJob(settings: aTelemetryUpdate()),
        ],
      ),
    };
    return SettingsPageScope(
      key: ValueKey(variant),
      state: state,
      onEvent: (_) => catalogActions.record('Queue telemetry settings'),
      onRefresh: () => catalogActions.record('Refresh telemetry settings'),
      child: const TelemetryPage(),
    );
  },
);
