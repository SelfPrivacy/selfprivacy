import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/models/hive/backups_credential.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/provider_identity.dart';
import 'package:selfprivacy/ui/atoms/buttons/brand_button.dart';
import 'package:selfprivacy/ui/atoms/buttons/outlined_button.dart';
import 'package:selfprivacy/ui/atoms/cards/outlined_card.dart';
import 'package:selfprivacy/ui/atoms/icons/provider_logo.dart';
import 'package:selfprivacy/utils/launch_url.dart';
import 'package:url_launcher/url_launcher_string.dart';

class ProviderSelectionCard extends StatelessWidget {
  factory ProviderSelectionCard.hosting({
    required final ServerProviderType provider,
    required final VoidCallback onSelect,
    final VoidCallback? onWebsite,
    final Key? key,
  }) {
    final (suffix, notice, website) = switch (provider) {
      ServerProviderType.hetzner => (
        'hetzner',
        'initializing.select_provider_email_notice',
        'https://www.hetzner.com/cloud',
      ),
      ServerProviderType.digitalOcean => (
        'do',
        'initializing.server_provider_email_unavailable',
        'https://www.digitalocean.com',
      ),
      ServerProviderType.unknown => throw ArgumentError.value(provider),
    };
    return ProviderSelectionCard._(
      key: key,
      provider: provider,
      title: provider.displayName,
      regionKey: 'initializing.select_provider_countries_text_$suffix',
      priceKey: 'initializing.select_provider_price_text_$suffix',
      paymentKey: 'initializing.select_provider_payment_text_$suffix',
      noticeKey: notice,
      onSelect: onSelect,
      onWebsite: onWebsite ?? () => launchURL(website),
    );
  }

  factory ProviderSelectionCard.dns({
    required final DnsProviderType provider,
    required final VoidCallback onSelect,
    final VoidCallback? onWebsite,
    final Key? key,
  }) {
    final website = switch (provider) {
      DnsProviderType.desec => 'https://desec.io/',
      DnsProviderType.cloudflare => 'https://dash.cloudflare.com/',
      DnsProviderType.digitalOcean => 'https://cloud.digitalocean.com/',
      DnsProviderType.porkbun => 'https://porkbun.com/',
      DnsProviderType.unknown => throw ArgumentError.value(provider),
    };
    return ProviderSelectionCard._(
      key: key,
      provider: provider,
      title: provider == DnsProviderType.digitalOcean
          ? ServerProviderType.digitalOcean.displayName
          : provider.displayName,
      priceKey: provider == DnsProviderType.porkbun
          ? 'initializing.select_provider_price_text_registrar'
          : 'initializing.select_provider_price_free',
      onSelect: onSelect,
      onWebsite: onWebsite ?? () => launchUrlString(website),
    );
  }

  factory ProviderSelectionCard.backblaze({
    required final VoidCallback onSelect,
    final VoidCallback? onWebsite,
    final Key? key,
  }) => ProviderSelectionCard._(
    key: key,
    provider: BackupsProviderType.backblaze,
    title: 'Backblaze',
    onSelect: onSelect,
    onWebsite: onWebsite ?? () => launchURL('https://www.backblaze.com/'),
  );

  const ProviderSelectionCard._({
    required this.provider,
    required this.title,
    required this.onSelect,
    required this.onWebsite,
    this.regionKey,
    this.priceKey,
    this.paymentKey,
    this.noticeKey,
    super.key,
  });

  static const hostingProviders = [
    ServerProviderType.hetzner,
    ServerProviderType.digitalOcean,
  ];

  static const dnsProviders = [
    DnsProviderType.desec,
    DnsProviderType.cloudflare,
    DnsProviderType.digitalOcean,
    DnsProviderType.porkbun,
  ];

  final ProviderIdentity provider;
  final String title;
  final String? regionKey;
  final String? priceKey;
  final String? paymentKey;
  final String? noticeKey;
  final VoidCallback onSelect;
  final VoidCallback onWebsite;

  @override
  Widget build(final BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final region = regionKey;
    final price = priceKey;
    final payment = paymentKey;
    final notice = noticeKey;

    return OutlinedCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ProviderLogo(provider: provider),
                const SizedBox(width: 16),
                Expanded(child: Text(title, style: textTheme.titleMedium)),
              ],
            ),
            if (region != null) ...[
              const SizedBox(height: 16),
              Text(
                context.tr('initializing.select_provider_countries_title'),
                style: textTheme.bodyLarge,
              ),
              Text(context.tr(region), style: textTheme.bodySmall),
            ],
            if (price != null) ...[
              const SizedBox(height: 16),
              Text(
                context.tr('initializing.select_provider_price_title'),
                style: textTheme.bodyLarge,
              ),
              Text(context.tr(price), style: textTheme.bodySmall),
            ],
            if (payment != null) ...[
              const SizedBox(height: 16),
              Text(
                context.tr('initializing.select_provider_payment_title'),
                style: textTheme.bodyLarge,
              ),
              Text(context.tr(payment), style: textTheme.bodySmall),
            ],
            if (notice != null) ...[
              const SizedBox(height: 16),
              Text(context.tr(notice), style: textTheme.bodySmall),
            ],
            const SizedBox(height: 16),
            BrandButton.filled(
              title: context.tr('basis.select'),
              onPressed: onSelect,
            ),
            BrandOutlinedButton(
              onPressed: onWebsite,
              title: context.tr('initializing.select_provider_site_button'),
            ),
          ],
        ),
      ),
    );
  }
}
