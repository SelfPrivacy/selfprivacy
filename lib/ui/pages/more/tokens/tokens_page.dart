import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/bloc/tokens/tokens_bloc.dart';
import 'package:selfprivacy/logic/models/provider_credential_reference.dart';
import 'package:selfprivacy/ui/atoms/cards/filled_card.dart';
import 'package:selfprivacy/ui/atoms/list_tiles/list_tile_on_surface_variant.dart';
import 'package:selfprivacy/ui/layouts/brand_hero_screen.dart';
import 'package:selfprivacy/ui/molecules/list_items/provider_token_list_item.dart';
import 'package:selfprivacy/ui/router/router.dart';

@RoutePage()
class TokensPage extends StatelessWidget {
  const TokensPage({super.key});

  Widget _addToken(
    final BuildContext context,
    final ProviderCredentialKind kind,
  ) => ListTileOnSurfaceVariant(
    title: context.tr('tokens.add_token'),
    leadingIcon: Icons.add_circle_outline,
    onTap: () => context.router.push(AddProviderTokenRoute(kind: kind)),
  );

  Future<void> _openDetails(
    final BuildContext context,
    final ProviderCredentialKind kind,
    final String uuid,
  ) async {
    await context.router.push<void>(
      ProviderTokenDetailsRoute(reference: (kind: kind, uuid: uuid)),
    );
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
                    maskedTokenId: credential.maskedTokenId,
                    status: entry.status,
                    associatedServers: credential.associatedServerUuids
                        .map(
                          (final uuid) =>
                              state.servers
                                  .where((final server) => server.uuid == uuid)
                                  .firstOrNull
                                  ?.domain
                                  .domainName ??
                              uuid,
                        )
                        .toList(),
                    onTap: () => _openDetails(
                      context,
                      ProviderCredentialKind.hosting,
                      credential.uuid,
                    ),
                  );
                }).toList(),
              ),
              _addToken(context, ProviderCredentialKind.hosting),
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
                    maskedTokenId: credential.maskedTokenId,
                    status: entry.status,
                    associatedServers: credential.associatedDomainNames,
                    onTap: () => _openDetails(
                      context,
                      ProviderCredentialKind.dns,
                      credential.uuid,
                    ),
                  );
                }).toList(),
              ),
              _addToken(context, ProviderCredentialKind.dns),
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
                    maskedTokenId: credential.maskedTokenId,
                    status: entry.status,
                    onTap: () => _openDetails(
                      context,
                      ProviderCredentialKind.backups,
                      credential.uuid,
                    ),
                  );
                }).toList(),
              ),
              _addToken(context, ProviderCredentialKind.backups),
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
