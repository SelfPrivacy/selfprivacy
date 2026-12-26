import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/ui/molecules/cards/provider_selection_card.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../catalog_case.dart';

@UseCase(
  name: 'Backblaze',
  type: ProviderSelectionCard,
  path: '[Molecules]/cards',
)
Widget providerSelectionCardBackblaze(final BuildContext context) =>
    CatalogCase(
      key: const ValueKey('ProviderSelectionCard/Backblaze'),
      id: 'ProviderSelectionCard/Backblaze',
      variant: 'Backblaze',
      builder:
          (final context, final fixtures, final controller, final update) =>
              ProviderSelectionCard.backblaze(
                onSelect: () => catalogActions.record('Selected Backblaze'),
                onWebsite: () =>
                    catalogActions.record('Opened Backblaze website'),
              ),
    );

@UseCase(
  name: 'Hetzner Cloud',
  type: ProviderSelectionCard,
  path: '[Molecules]/cards',
)
Widget providerSelectionCardHetzner(final BuildContext context) =>
    _previewHosting(ServerProviderType.hetzner);

@UseCase(
  name: 'Digital Ocean',
  type: ProviderSelectionCard,
  path: '[Molecules]/cards',
)
Widget providerSelectionCardDigitalOcean(final BuildContext context) =>
    _previewHosting(ServerProviderType.digitalOcean);

@UseCase(name: 'deSEC', type: ProviderSelectionCard, path: '[Molecules]/cards')
Widget providerSelectionCardDesec(final BuildContext context) =>
    _previewDns(DnsProviderType.desec);

@UseCase(
  name: 'Cloudflare',
  type: ProviderSelectionCard,
  path: '[Molecules]/cards',
)
Widget providerSelectionCardCloudflare(final BuildContext context) =>
    _previewDns(DnsProviderType.cloudflare);

@UseCase(
  name: 'Digital Ocean DNS',
  type: ProviderSelectionCard,
  path: '[Molecules]/cards',
)
Widget providerSelectionCardDigitalOceanDns(final BuildContext context) =>
    _previewDns(DnsProviderType.digitalOcean);

@UseCase(
  name: 'Porkbun',
  type: ProviderSelectionCard,
  path: '[Molecules]/cards',
)
Widget providerSelectionCardPorkbun(final BuildContext context) =>
    _previewDns(DnsProviderType.porkbun);

CatalogCase _previewHosting(final ServerProviderType provider) => CatalogCase(
  key: ValueKey('ProviderSelectionCard/${provider.displayName}'),
  id: 'ProviderSelectionCard/${provider.displayName}',
  variant: provider.displayName,
  height: 640,
  builder: (final context, final fixtures, final controller, final update) =>
      ProviderSelectionCard.hosting(
        provider: provider,
        onSelect: () =>
            catalogActions.record('Selected ${provider.displayName}'),
        onWebsite: () =>
            catalogActions.record('Opened ${provider.displayName} website'),
      ),
);

CatalogCase _previewDns(final DnsProviderType provider) => CatalogCase(
  key: ValueKey('ProviderSelectionCard/${provider.displayName}'),
  id: 'ProviderSelectionCard/${provider.displayName}',
  variant: provider.displayName,
  builder: (final context, final fixtures, final controller, final update) =>
      ProviderSelectionCard.dns(
        provider: provider,
        onSelect: () =>
            catalogActions.record('Selected ${provider.displayName}'),
        onWebsite: () =>
            catalogActions.record('Opened ${provider.displayName} website'),
      ),
);
