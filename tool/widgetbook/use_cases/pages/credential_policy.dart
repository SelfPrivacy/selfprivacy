import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/bloc/server_settings/server_settings_bloc.dart';
import 'package:selfprivacy/logic/connection/cache/cached_value.dart';
import 'package:selfprivacy/logic/models/credential_policy.dart';
import 'package:selfprivacy/logic/models/job_draft.dart';
import 'package:selfprivacy/ui/pages/server/settings/credential_policy/credential_policy.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../../test/helpers/settings_page_scope.dart';
import '../../catalog_case.dart';

@UseCase(name: 'Current', type: CredentialPolicyPage, path: '[Pages]')
Widget policyCurrent(BuildContext context) => _example('Current');

@UseCase(name: 'Attested passkey', type: CredentialPolicyPage, path: '[Pages]')
Widget policyAttested(BuildContext context) => _example('Attested passkey');

@UseCase(name: 'Unknown', type: CredentialPolicyPage, path: '[Pages]')
Widget policyUnknown(BuildContext context) => _example('Unknown');

@UseCase(name: 'Loading', type: CredentialPolicyPage, path: '[Pages]')
Widget policyLoading(BuildContext context) => _example('Loading');

@UseCase(name: 'Error', type: CredentialPolicyPage, path: '[Pages]')
Widget policyError(BuildContext context) => _example('Error');

@UseCase(name: 'Stale', type: CredentialPolicyPage, path: '[Pages]')
Widget policyStale(BuildContext context) => _example('Stale');

@UseCase(name: 'Queued', type: CredentialPolicyPage, path: '[Pages]')
Widget policyQueued(BuildContext context) => _example('Queued');

@UseCase(name: 'Applying', type: CredentialPolicyPage, path: '[Pages]')
Widget policyApplying(BuildContext context) => _example('Applying');

@UseCase(name: 'Unsupported', type: CredentialPolicyPage, path: '[Pages]')
Widget policyUnsupported(BuildContext context) => _example('Unsupported');

@UseCase(name: 'Wide', type: CredentialPolicyPage, path: '[Pages]')
Widget policyWide(BuildContext context) => _example('Wide');

CatalogCase _example(String variant) => CatalogCase(
  id: 'CredentialPolicyPage/$variant',
  variant: variant,
  width: variant == 'Wide' ? 640 : 360,
  host: PreviewHost.screen,
  height: 1040,
  builder: (context, fixtures, controller, update) {
    final snapshot = CachedValue(
      data: switch (variant) {
        'Loading' || 'Error' || 'Unsupported' => null,
        'Unknown' => CredentialPolicy.unknown,
        'Attested passkey' => CredentialPolicy.attestedPasskey,
        _ => CredentialPolicy.any,
      },
      support: variant == 'Unsupported'
          ? DomainSupport.unsupported
          : DomainSupport.supported,
      freshness: variant == 'Stale' ? Freshness.stale : Freshness.fresh,
      isRefreshing: variant == 'Loading',
      lastError: variant == 'Error' ? StateError('offline') : null,
    );
    final makeState = switch (variant) {
      'Applying' => ServerSettingsApplying.new,
      'Loading' => ServerSettingsLoading.new,
      'Error' || 'Unsupported' => ServerSettingsUnavailable.new,
      _ => ServerSettingsReady.new,
    };
    return SettingsPageScope(
      key: ValueKey(variant),
      state: makeState(
        settings: const CachedValue(),
        channels: const CachedValue(),
        policy: snapshot,
        draft: [
          if (variant == 'Queued')
            ChangeCredentialPolicyJob(policy: CredentialPolicy.mfa),
        ],
      ),
      onEvent: (event) => catalogActions.record(
        'Queue credential policy: ${(event as CredentialPolicySelected).policy.name}',
      ),
      onRefresh: () => catalogActions.record('Refresh credential policy'),
      child: const CredentialPolicyPage(),
    );
  },
);
