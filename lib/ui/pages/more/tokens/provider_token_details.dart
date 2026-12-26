import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/logic/bloc/token_details/token_details_bloc.dart';
import 'package:selfprivacy/logic/bloc/tokens/tokens_bloc.dart';
import 'package:selfprivacy/logic/get_it/resources_model.dart';
import 'package:selfprivacy/logic/models/provider_credential_reference.dart';
import 'package:selfprivacy/ui/atoms/cards/filled_card.dart';
import 'package:selfprivacy/ui/atoms/icons/provider_logo.dart';
import 'package:selfprivacy/ui/layouts/brand_hero_screen.dart';
import 'package:selfprivacy/ui/molecules/list_items/provider_token_list_item.dart';
import 'package:selfprivacy/ui/organisms/modals/tokens/remove_provider_token_dialog.dart';

@RoutePage()
class ProviderTokenDetailsPage extends StatelessWidget
    implements AutoRouteWrapper {
  const ProviderTokenDetailsPage({required this.reference, super.key});

  final ProviderCredentialRef reference;

  @override
  Widget wrappedRoute(final BuildContext context) => BlocProvider(
    create: (final context) => TokenDetailsBloc(
      reference: reference,
      resources: getIt<ResourcesModel>(),
      tokens: context.read<TokensBloc>(),
    ),
    child: this,
  );

  Future<void> _confirmRemoval(
    final BuildContext context,
    final TokenDetailsAvailable state,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (final context) => RemoveProviderTokenDialog(
        providerName: state.providerName,
        maskedTokenId: state.maskedTokenId,
        onCancel: () => Navigator.of(context).pop(false),
        onConfirm: () => Navigator.of(context).pop(true),
      ),
    );
    if (context.mounted && (confirmed ?? false)) {
      context.read<TokenDetailsBloc>().add(const TokenRemovalConfirmed());
    }
  }

  List<String> _usageLabels(
    final BuildContext context,
    final ProviderCredentialUsage usage,
  ) => [
    ...usage.servers,
    if (usage.installation) context.tr('tokens.used_for_installation'),
    if (usage.recovery) context.tr('tokens.used_for_recovery'),
    for (final server in usage.backupInitializations)
      context.tr('tokens.used_for_backup_setup', namedArgs: {'server': server}),
  ];

  List<String> _removalReasons(
    final BuildContext context,
    final ProviderCredentialUsage usage,
  ) {
    final usageLabels = _usageLabels(context, usage);
    return [
      if (usageLabels.isNotEmpty)
        context.tr(
          'tokens.used_by',
          namedArgs: {'servers': usageLabels.join(', ')},
        ),
      if (usage.uncertain) context.tr('tokens.usage_unknown'),
    ];
  }

  Widget _section(final String title, final List<Widget> children) =>
      FilledCard(
        child: Column(
          children: [
            ListTile(title: Text(title)),
            const Divider(height: 0),
            ...children,
          ],
        ),
      );

  Widget _providerSection(
    final BuildContext context,
    final String titleKey,
    final TokenSection section, {
    required final bool optional,
  }) {
    if (section is TokenSectionHidden ||
        (optional && section is TokenSectionLoaded && section.values.isEmpty)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: _section(context.tr(titleKey), [
        switch (section) {
          TokenSectionLoading() => const LinearProgressIndicator(),
          TokenSectionFailed(:final failure) => ListTile(
            title: Text(
              context.tr(
                failure == TokenReadFailure.accessDenied
                    ? 'tokens.provider_access_denied'
                    : 'tokens.provider_details_unavailable',
              ),
            ),
            leading: const Icon(Icons.refresh_outlined),
            onTap: () => context.read<TokenDetailsBloc>().add(
              const TokenDetailsRequested(),
            ),
            subtitle: Text(context.tr('tokens.retry')),
          ),
          TokenSectionLoaded(:final values) when values.isEmpty => ListTile(
            title: Text(context.tr('tokens.no_available_resources')),
          ),
          _ => const SizedBox.shrink(),
        },
        if (section case TokenSectionLoaded(:final values))
          for (final value in values) ListTile(title: Text(value)),
      ]),
    );
  }

  @override
  Widget build(
    final BuildContext context,
  ) => BlocConsumer<TokenDetailsBloc, TokenDetailsState>(
    listenWhen: (final previous, final current) =>
        current is TokenDetailsRemoved ||
        (current is TokenDetailsAvailable &&
            (previous is! TokenDetailsAvailable ||
                previous.removal != current.removal)),
    listener: (final context, final state) {
      switch (state) {
        case TokenDetailsRemoved():
          unawaited(Navigator.of(context).maybePop());
        case TokenDetailsAvailable(
          removal: TokenRemovalStatus.blocked,
          :final usage,
        ):
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_removalReasons(context, usage).join('\n'))),
          );
        case TokenDetailsAvailable(removal: TokenRemovalStatus.failed):
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.tr('tokens.remove_failed'))),
          );
        default:
          break;
      }
    },
    builder: (final context, final state) {
      if (state is! TokenDetailsAvailable) {
        return BrandHeroScreen(
          heroTitle: context.tr('tokens.token_details'),
          heroIcon: Icons.token_outlined,
          ignoreBreakpoints: true,
          children: [
            if (state is TokenDetailsLoading) const LinearProgressIndicator(),
            if (state is TokenDetailsMissing)
              ListTile(title: Text(context.tr('tokens.token_missing'))),
          ],
        );
      }
      final usage = state.usage;
      final usageLabels = _usageLabels(context, usage);
      return BrandHeroScreen(
        heroTitle: context.tr('tokens.token_details'),
        heroIconWidget: ProviderLogo(provider: state.provider),
        ignoreBreakpoints: true,
        children: [
          FilledCard(
            child: ProviderTokenListItem(
              providerName: state.providerName,
              maskedTokenId: state.maskedTokenId,
              status: state.status,
            ),
          ),
          const Gap(16),
          _section(context.tr('tokens.linked_resources'), [
            if (usageLabels.isEmpty && !usage.uncertain)
              ListTile(title: Text(context.tr('tokens.no_linked_resources'))),
            for (final usageLabel in usageLabels)
              ListTile(title: Text(usageLabel)),
            if (usage.uncertain)
              ListTile(title: Text(context.tr('tokens.usage_unknown'))),
          ]),
          const Gap(16),
          ListTile(
            title: Text(context.tr('tokens.remove_token')),
            subtitle: usage.canRemove
                ? null
                : Text(_removalReasons(context, usage).join('\n')),
            leading: const Icon(Icons.delete_outline),
            onTap: state.canRemove
                ? () => _confirmRemoval(context, state)
                : null,
            enabled: state.canRemove,
          ),
          _providerSection(
            context,
            'tokens.provider_account',
            state.accounts,
            optional: true,
          ),
          _providerSection(
            context,
            switch (reference.kind) {
              ProviderCredentialKind.hosting => 'tokens.available_servers',
              ProviderCredentialKind.dns => 'tokens.available_domains',
              ProviderCredentialKind.backups => 'tokens.available_buckets',
            },
            state.resources,
            optional: false,
          ),
        ],
      );
    },
  );
}
