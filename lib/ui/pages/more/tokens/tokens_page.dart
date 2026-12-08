import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:gap/gap.dart';
import 'package:selfprivacy/logic/bloc/tokens/tokens_bloc.dart';
import 'package:selfprivacy/logic/models/hive/backups_credential.dart';
import 'package:selfprivacy/logic/models/hive/dns_provider_credential.dart';
import 'package:selfprivacy/logic/models/hive/provider_credentials.dart';
import 'package:selfprivacy/logic/models/hive/server_provider_credential.dart';
import 'package:selfprivacy/ui/atoms/cards/filled_card.dart';
import 'package:selfprivacy/ui/atoms/list_tiles/list_tile_on_surface_variant.dart';
import 'package:selfprivacy/ui/layouts/brand_hero_screen.dart';
import 'package:selfprivacy/ui/molecules/list_items/provider_token_list_item.dart';
import 'package:selfprivacy/ui/organisms/modals/tokens/remove_backup_token_dialog.dart';
import 'package:selfprivacy/ui/router/router.dart';

@RoutePage()
class TokensPage extends StatelessWidget {
  const TokensPage({super.key});

  Future<void> _confirmBackupTokenRemoval(
    final BuildContext context,
    final BackupsCredential credential,
  ) async {
    final tokensBloc = context.read<TokensBloc>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (final dialogContext) => RemoveBackupTokenDialog(
        providerName: credential.provider.name,
        onCancel: () => Navigator.of(dialogContext).pop(false),
        onConfirm: () => Navigator.of(dialogContext).pop(true),
      ),
    );
    if (confirmed ?? false) {
      tokensBloc.add(RemoveBackupsProviderCredential(credential));
    }
  }

  @override
  Widget build(final BuildContext context) {
    final TokensState state = context.watch<TokensBloc>().state;
    return BrandHeroScreen(
      heroTitle: context.tr('tokens.title'),
      heroSubtitle: context.tr('tokens.description'),
      heroIcon: Icons.token_outlined,
      children: [
        FilledCard(
          child: Column(
            children: [
              ListTileOnSurfaceVariant(
                title: context.tr('tokens.server_provider_tokens'),
              ),
              const Divider(height: 0),
              if (state.serverProviderCredentials.isEmpty)
                ListTileOnSurfaceVariant(
                  title: context.tr('tokens.no_tokens'),
                  leadingIcon: Icons.warning_amber_outlined,
                ),
              Column(
                children: state.serverProviderCredentials.map((final entry) {
                  final credential = entry.data;
                  return ProviderTokenListItem(
                    providerName: credential.provider.displayName,
                    maskedTokenId: '${credential.tokenPrefix}...',
                    status: entry.status,
                    associatedServers: credential.associatedServerUuids
                        .map(
                          (final uuid) =>
                              state.getServerByUuid(uuid).domain.domainName,
                        )
                        .toList(),
                  );
                }).toList(),
              ),
              if (state.serversWithoutProviderCredentials.isNotEmpty)
                Column(
                  children: [
                    const Divider(height: 0),
                    Column(
                      children: state.serversWithoutProviderCredentials
                          .map(
                            (final server) => ListTileOnSurfaceVariant(
                              title: context.tr(
                                'tokens.server_without_token',
                                namedArgs: {
                                  'server_domain': server.domain.domainName,
                                  'provider': server
                                      .hostingDetails
                                      .provider
                                      .displayName,
                                },
                              ),
                              subtitle: context.tr('tokens.tap_to_add_token'),
                              leadingIcon: Icons.add_circle_outline,
                              onTap: () => context.router.push(
                                AddServerProviderTokenRoute(server: server),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
            ],
          ),
        ),
        const Gap(16),
        FilledCard(
          child: Column(
            children: [
              ListTileOnSurfaceVariant(
                title: context.tr('tokens.dns_provider_tokens'),
              ),
              const Divider(height: 0),
              if (state.dnsProviderCredentials.isEmpty)
                ListTileOnSurfaceVariant(
                  title: context.tr('tokens.no_tokens'),
                  leadingIcon: Icons.warning_amber_outlined,
                ),
              Column(
                children: state.dnsProviderCredentials.map((final entry) {
                  final credential = entry.data;
                  return ProviderTokenListItem(
                    providerName: credential.provider.displayName,
                    maskedTokenId: '${credential.tokenPrefix}...',
                    status: entry.status,
                    associatedServers: credential.associatedDomainNames,
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const Gap(16),
        FilledCard(
          child: Column(
            children: [
              ListTileOnSurfaceVariant(
                title: context.tr('tokens.backup_provider_tokens'),
              ),
              const Divider(height: 0),
              if (state.backupsCredentials.isEmpty)
                ListTileOnSurfaceVariant(
                  title: context.tr('tokens.no_tokens'),
                  leadingIcon: Icons.warning_amber_outlined,
                ),
              Column(
                children: state.backupsCredentials.map((final entry) {
                  final credential = entry.data;
                  return ProviderTokenListItem(
                    providerName: credential.provider.name,
                    maskedTokenId: credential.keyId,
                    status: entry.status,
                    onTap: () =>
                        _confirmBackupTokenRemoval(context, credential),
                  );
                }).toList(),
              ),
              if (state.backupsCredentials.isEmpty)
                ListTileOnSurfaceVariant(
                  title: context.tr('tokens.tap_to_add_token'),
                  leadingIcon: Icons.add_circle_outline,
                  onTap: () =>
                      context.router.push(const AddBackupsTokenRoute()),
                ),
            ],
          ),
        ),
        const Gap(16),
        ListTile(
          title: Text(context.tr('tokens.check_again')),
          onTap: (state is TokensInitial)
              ? null
              : () => context.read<TokensBloc>().add(const RevalidateTokens()),
          leading: const Icon(Icons.refresh_outlined),
          enabled: state is! TokensInitial,
        ),
      ],
    );
  }
}

extension on ServerProviderCredential {
  String get tokenPrefix =>
      tokenId ??
      switch (credentials) {
        BearerTokenCredential(:final token) => token.safeTokenPrefix,
        null => legacyToken?.safeTokenPrefix ?? '********',
      };
}

extension on String {
  String get safeTokenPrefix => length > 8 ? substring(0, 8) : '********';
}

extension on DnsProviderCredential {
  String get tokenPrefix => tokenId ?? token.safeTokenPrefix;
}
