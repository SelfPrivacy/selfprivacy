import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/bloc/tokens/tokens_bloc.dart';
import 'package:selfprivacy/ui/atoms/cards/filled_card.dart';
import 'package:selfprivacy/ui/molecules/list_items/provider_token_list_item.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../catalog_case.dart';
import '../../../fixtures.dart';

@UseCase(
  name: 'Hosting with one server',
  type: ProviderTokenListItem,
  path: '[Molecules]/list_items',
)
Widget hostingTokenWithOneServer(final BuildContext context) => _preview(
  'Hosting with one server',
  ProviderTokenListItem(
    providerName: 'Hetzner Cloud',
    maskedTokenId: 'demo-id...',
    status: TokenStatus.valid,
    associatedServers: [demoServer().domain.domainName],
    onTap: () => catalogActions.record('Opened hosting token details'),
  ),
);

@UseCase(
  name: 'Hosting check in progress',
  type: ProviderTokenListItem,
  path: '[Molecules]/list_items',
)
Widget hostingTokenCheckInProgress(final BuildContext context) => _preview(
  'Hosting check in progress',
  const ProviderTokenListItem(
    providerName: 'Hetzner Cloud',
    maskedTokenId: 'demo-id...',
    status: TokenStatus.loading,
  ),
);

@UseCase(
  name: 'DNS without access to linked servers',
  type: ProviderTokenListItem,
  path: '[Molecules]/list_items',
)
Widget dnsTokenWithoutAccess(final BuildContext context) => _preview(
  'DNS without access to linked servers',
  ProviderTokenListItem(
    providerName: 'Cloudflare',
    maskedTokenId: 'demo-id...',
    status: TokenStatus.noAccess,
    associatedServers: const ['cloud.example.org', 'mail.example.net'],
    onTap: () => catalogActions.record('Opened DNS token details'),
  ),
);

@UseCase(
  name: 'Invalid DNS key with short identifier',
  type: ProviderTokenListItem,
  path: '[Molecules]/list_items',
)
Widget invalidShortDnsToken(final BuildContext context) => _preview(
  'Invalid DNS key with short identifier',
  const ProviderTokenListItem(
    providerName: 'Cloudflare',
    maskedTokenId: '********...',
    status: TokenStatus.invalid,
  ),
);

@UseCase(
  name: 'Valid backup key',
  type: ProviderTokenListItem,
  path: '[Molecules]/list_items',
)
Widget validBackupToken(final BuildContext context) =>
    _backupTokenPreview('Valid backup key', TokenStatus.valid);

@UseCase(
  name: 'Invalid backup key',
  type: ProviderTokenListItem,
  path: '[Molecules]/list_items',
)
Widget invalidBackupToken(final BuildContext context) =>
    _backupTokenPreview('Invalid backup key', TokenStatus.invalid);

@UseCase(
  name: 'Backup key check in progress',
  type: ProviderTokenListItem,
  path: '[Molecules]/list_items',
)
Widget backupTokenCheckInProgress(final BuildContext context) =>
    _backupTokenPreview('Backup key check in progress', TokenStatus.loading);

@UseCase(
  name: 'Backup key status unavailable',
  type: ProviderTokenListItem,
  path: '[Molecules]/list_items',
)
Widget backupTokenStatusUnavailable(final BuildContext context) =>
    _backupTokenPreview(
      'Backup key status unavailable',
      TokenStatus.unavailable,
    );

CatalogCase _backupTokenPreview(
  final String variant,
  final TokenStatus status,
) => _preview(
  variant,
  ProviderTokenListItem(
    providerName: 'backblaze',
    maskedTokenId: '0123…cdef',
    status: status,
    onTap: () => catalogActions.record('Opened backup token details'),
  ),
);

CatalogCase _preview(final String variant, final ProviderTokenListItem row) =>
    CatalogCase(
      key: ValueKey('ProviderTokenListItem/$variant'),
      id: 'ProviderTokenListItem/$variant',
      variant: variant,
      height: 180,
      builder:
          (final context, final fixtures, final controller, final update) =>
              FilledCard(child: row),
    );
