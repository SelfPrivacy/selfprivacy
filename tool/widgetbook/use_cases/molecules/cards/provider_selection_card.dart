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
Widget providerSelectionCardBackblaze(BuildContext context) => CatalogCase(
  key: const ValueKey('ProviderSelectionCard/Backblaze'),
  id: 'ProviderSelectionCard/Backblaze',
  variant: 'Backblaze',
  builder: (context, fixtures, controller, update) =>
      ProviderSelectionCard.backblaze(
        onSelect: () => catalogActions.record('Selected Backblaze'),
        onWebsite: () => catalogActions.record('Opened Backblaze website'),
      ),
);

@UseCase(
  name: 'Hetzner Cloud',
  type: ProviderSelectionCard,
  path: '[Molecules]/cards',
)
Widget providerSelectionCardHetzner(BuildContext context) =>
    _previewHosting(ServerProviderType.hetzner);

@UseCase(
  name: 'Digital Ocean',
  type: ProviderSelectionCard,
  path: '[Molecules]/cards',
)
Widget providerSelectionCardDigitalOcean(BuildContext context) =>
    _previewHosting(ServerProviderType.digitalOcean);

@UseCase(name: 'deSEC', type: ProviderSelectionCard, path: '[Molecules]/cards')
Widget providerSelectionCardDesec(BuildContext context) =>
    _previewDns(DnsProviderType.desec);

@UseCase(
  name: 'Cloudflare',
  type: ProviderSelectionCard,
  path: '[Molecules]/cards',
)
Widget providerSelectionCardCloudflare(BuildContext context) =>
    _previewDns(DnsProviderType.cloudflare);

@UseCase(
  name: 'Digital Ocean DNS',
  type: ProviderSelectionCard,
  path: '[Molecules]/cards',
)
Widget providerSelectionCardDigitalOceanDns(BuildContext context) =>
    _previewDns(DnsProviderType.digitalOcean);

@UseCase(
  name: 'Porkbun',
  type: ProviderSelectionCard,
  path: '[Molecules]/cards',
)
Widget providerSelectionCardPorkbun(BuildContext context) =>
    _previewDns(DnsProviderType.porkbun);

CatalogCase _previewHosting(ServerProviderType provider) => CatalogCase(
  key: ValueKey('ProviderSelectionCard/${provider.displayName}'),
  id: 'ProviderSelectionCard/${provider.displayName}',
  variant: provider.displayName,
  height: 640,
  builder: (context, fixtures, controller, update) =>
      ProviderSelectionCard.hosting(
        provider: provider,
        onSelect: () =>
            catalogActions.record('Selected ${provider.displayName}'),
        onWebsite: () =>
            catalogActions.record('Opened ${provider.displayName} website'),
      ),
);

CatalogCase _previewDns(DnsProviderType provider) => CatalogCase(
  key: ValueKey('ProviderSelectionCard/${provider.displayName}'),
  id: 'ProviderSelectionCard/${provider.displayName}',
  variant: provider.displayName,
  builder: (context, fixtures, controller, update) => ProviderSelectionCard.dns(
    provider: provider,
    onSelect: () => catalogActions.record('Selected ${provider.displayName}'),
    onWebsite: () =>
        catalogActions.record('Opened ${provider.displayName} website'),
  ),
);
