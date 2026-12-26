import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/models/hive/backups_credential.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/ui/atoms/icons/provider_logo.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../catalog_case.dart';

@UseCase(name: 'Picker logos', type: ProviderLogo, path: '[Atoms]/icons')
Widget providerLogoPicker(final BuildContext context) => CatalogCase(
  key: const ValueKey('ProviderLogo/Picker logos'),
  id: 'ProviderLogo/Picker logos',
  variant: 'Picker logos',
  builder: (final context, final fixtures, final controller, final update) =>
      const Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          ProviderLogo(provider: ServerProviderType.hetzner),
          ProviderLogo(provider: ServerProviderType.digitalOcean),
          ProviderLogo(provider: DnsProviderType.desec),
          ProviderLogo(provider: DnsProviderType.cloudflare),
          ProviderLogo(provider: DnsProviderType.digitalOcean),
          ProviderLogo(provider: DnsProviderType.porkbun),
          ProviderLogo(provider: BackupsProviderType.backblaze),
        ],
      ),
);

@UseCase(name: 'Unknown provider', type: ProviderLogo, path: '[Atoms]/icons')
Widget providerLogoUnknown(final BuildContext context) => CatalogCase(
  key: const ValueKey('ProviderLogo/Unknown provider'),
  id: 'ProviderLogo/Unknown provider',
  variant: 'Unknown provider',
  builder: (final context, final fixtures, final controller, final update) =>
      const ProviderLogo(provider: ServerProviderType.unknown),
);
