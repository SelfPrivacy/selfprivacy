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
import 'package:selfprivacy/ui/router/router.dart';

@RoutePage()
class TokensPage extends StatelessWidget {
  const TokensPage({super.key});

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
                children: state.serverProviderCredentials
                    .map(
                      (final serverProviderCredential) =>
                          _ServerProviderListItem(
                            serverProviderCredential: serverProviderCredential,
                          ),
                    )
                    .toList(),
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
                children: state.dnsProviderCredentials
                    .map(
                      (final dnsProviderCredential) => _DnsProviderListItem(
                        dnsProviderCredential: dnsProviderCredential,
                      ),
                    )
                    .toList(),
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
                children: state.backupsCredentials
                    .map(
                      (final backupProviderCredential) =>
                          _BackupProviderListItem(
                            backupProviderCredential: backupProviderCredential,
                          ),
                    )
                    .toList(),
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

class _ServerProviderListItem extends StatelessWidget {
  const _ServerProviderListItem({required this.serverProviderCredential});

  final TokenStatusWrapper<ServerProviderCredential> serverProviderCredential;

  String getSubtitle(final BuildContext context) {
    String subtitle = '';
    subtitle += serverProviderCredential.status.statusText(context);
    if (serverProviderCredential.data.associatedServerUuids.isNotEmpty) {
      final String serverDomains = serverProviderCredential
          .data
          .associatedServerUuids
          .map(
            (final String serverUuid) => context
                .read<TokensBloc>()
                .state
                .getServerByUuid(serverUuid)
                .domain
                .domainName,
          )
          .join(', ');
      subtitle +=
          '. ${context.tr('tokens.used_by', namedArgs: {'servers': serverDomains})}';
    }
    return subtitle;
  }

  @override
  Widget build(final BuildContext context) => Column(
    children: [
      ListTileOnSurfaceVariant(
        title:
            '${serverProviderCredential.data.provider.displayName} (${serverProviderCredential.data.tokenPrefix}...)',
        subtitle: getSubtitle(context),
        leadingIcon: serverProviderCredential.status.icon,
      ),
    ],
  );
}

class _DnsProviderListItem extends StatelessWidget {
  const _DnsProviderListItem({required this.dnsProviderCredential});

  final TokenStatusWrapper<DnsProviderCredential> dnsProviderCredential;

  String getSubtitle(final BuildContext context) {
    String subtitle = '';
    subtitle += dnsProviderCredential.status.statusText(context);
    if (dnsProviderCredential.data.associatedDomainNames.isNotEmpty) {
      final String serverDomains = dnsProviderCredential
          .data
          .associatedDomainNames
          .join(', ');
      subtitle +=
          '. ${context.tr('tokens.used_by', namedArgs: {'servers': serverDomains})}';
    }
    return subtitle;
  }

  @override
  Widget build(final BuildContext context) => Column(
    children: [
      ListTileOnSurfaceVariant(
        title:
            '${dnsProviderCredential.data.provider.displayName} (${dnsProviderCredential.data.tokenPrefix}...)',
        subtitle: getSubtitle(context),
        leadingIcon: dnsProviderCredential.status.icon,
      ),
    ],
  );
}

class _BackupProviderListItem extends StatelessWidget {
  const _BackupProviderListItem({required this.backupProviderCredential});

  final TokenStatusWrapper<BackupsCredential> backupProviderCredential;

  String getSubtitle(final BuildContext context) {
    String subtitle = '';
    return subtitle += backupProviderCredential.status.statusText(context);
  }

  Future _showConfirmationDialog(
    final BuildContext context,
    final BackupsCredential credential,
  ) => showDialog(
    context: context,
    builder: (final context) => AlertDialog(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Icon(Icons.link_off_outlined),
          const SizedBox(height: 16),
          Text(
            context.tr('tokens.remove_backup_token_alert.title'),
            style: Theme.of(context).textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            context.tr(
              'tokens.remove_backup_token_alert.description',
              args: [credential.provider.name],
            ),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          child: Text(context.tr('tokens.remove_backup_token_alert.no')),
          onPressed: () {
            Navigator.of(context).pop();
          },
        ),
        TextButton(
          child: Text(
            context.tr('tokens.remove_backup_token_alert.yes'),
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.error,
            ),
          ),
          onPressed: () {
            context.read<TokensBloc>().add(
              RemoveBackupsProviderCredential(credential),
            );
            Navigator.of(context).pop();
          },
        ),
      ],
    ),
  );

  @override
  Widget build(final BuildContext context) => Column(
    children: [
      ListTileOnSurfaceVariant(
        title:
            '${backupProviderCredential.data.provider.name} (${backupProviderCredential.data.tokenPrefix})',
        subtitle: getSubtitle(context),
        leadingIcon: backupProviderCredential.status.icon,
        onTap: () =>
            _showConfirmationDialog(context, backupProviderCredential.data),
      ),
    ],
  );
}

extension on TokenStatus {
  String statusText(final BuildContext context) {
    switch (this) {
      case TokenStatus.valid:
        return context.tr('tokens.valid');
      case TokenStatus.invalid:
        return context.tr('tokens.invalid');
      case TokenStatus.noAccess:
        return context.tr('tokens.no_access');
      case TokenStatus.loading:
        return context.tr('tokens.loading');
    }
  }

  IconData get icon {
    switch (this) {
      case TokenStatus.valid:
        return Icons.check_circle_outlined;
      case TokenStatus.invalid:
        return Icons.error_outline_outlined;
      case TokenStatus.noAccess:
        return Icons.no_encryption_outlined;
      case TokenStatus.loading:
        return Icons.sync_outlined;
    }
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

extension on BackupsCredential {
  String get tokenPrefix => keyId;
}
