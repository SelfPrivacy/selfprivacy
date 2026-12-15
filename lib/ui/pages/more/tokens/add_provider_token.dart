import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/logic/bloc/add_provider_token/add_provider_token_bloc.dart';
import 'package:selfprivacy/logic/bloc/add_provider_token/add_provider_token_event.dart';
import 'package:selfprivacy/logic/bloc/add_provider_token/add_provider_token_state.dart';
import 'package:selfprivacy/logic/cubit/support_system/support_system_cubit.dart';
import 'package:selfprivacy/logic/forms/backblaze_form.dart';
import 'package:selfprivacy/logic/forms/checks/credential_check_state.dart';
import 'package:selfprivacy/logic/forms/dns_provider_form.dart';
import 'package:selfprivacy/logic/forms/server_provider_form.dart';
import 'package:selfprivacy/logic/get_it/resources_model.dart';
import 'package:selfprivacy/logic/models/hive/backups_credential.dart';
import 'package:selfprivacy/logic/models/provider_credential_reference.dart';
import 'package:selfprivacy/ui/atoms/buttons/brand_button.dart';
import 'package:selfprivacy/ui/forms/backblaze_form_view.dart';
import 'package:selfprivacy/ui/forms/dns_provider_form_view.dart';
import 'package:selfprivacy/ui/forms/server_provider_form_view.dart';
import 'package:selfprivacy/ui/layouts/brand_hero_screen.dart';
import 'package:selfprivacy/ui/molecules/cards/provider_selection_card.dart';
import 'package:selfprivacy/ui/router/router.dart';

@RoutePage()
class AddProviderTokenPage extends StatelessWidget implements AutoRouteWrapper {
  const AddProviderTokenPage({required this.kind, super.key});

  final ProviderCredentialKind kind;

  @override
  Widget wrappedRoute(final BuildContext context) => BlocProvider(
    create: (final context) => AddProviderTokenBloc(getIt<ResourcesModel>()),
    child: this,
  );

  Future<void> _onState(
    final BuildContext context,
    final AddProviderTokenState state,
  ) async {
    switch (state) {
      case AddProviderTokenFormState(submission: AddProviderTokenSaved()):
        await Navigator.of(context).maybePop();
      case AddProviderTokenFormState(
        submission: AddProviderTokenDuplicate(:final references),
      ):
        await _showDuplicates(context, references);
      case AddProviderTokenFormState(submission: AddProviderTokenSaveFailed()):
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('tokens.save_failed'))),
        );
      default:
        break;
    }
  }

  Future<void> _showDuplicates(
    final BuildContext context,
    final List<ProviderCredentialRef> duplicates,
  ) async {
    final open = await showDialog<bool>(
      context: context,
      builder: (final dialogContext) => AlertDialog(
        title: Text(dialogContext.tr('tokens.duplicate_token')),
        content: duplicates.length > 1
            ? Text(dialogContext.tr('tokens.duplicate_token_ambiguous'))
            : null,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(dialogContext.tr('basis.cancel')),
          ),
          if (duplicates.length == 1)
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(dialogContext.tr('tokens.open_existing_token')),
            ),
        ],
      ),
    );
    if (context.mounted && (open ?? false)) {
      await context.router.replace(
        ProviderTokenDetailsRoute(reference: duplicates.single),
      );
    }
  }

  @override
  Widget build(final BuildContext context) =>
      BlocConsumer<AddProviderTokenBloc, AddProviderTokenState>(
        listener: _onState,
        builder: (final context, final state) {
          final name = switch (state) {
            HostingTokenFormState(:final provider) => provider.displayName,
            DnsTokenFormState(:final provider) => provider.displayName,
            BackupsTokenFormState() => 'Backblaze',
            AddProviderTokenPicking() => null,
          };
          final checkState = switch (state) {
            AddProviderTokenFormState(submission: AddProviderTokenSaving()) =>
              const CredentialCheckRunning(),
            AddProviderTokenFormState(
              submission: AddProviderTokenRejected(:final failure),
            ) =>
              CredentialCheckFailed(failure),
            _ => const CredentialCheckIdle(),
          };
          final hasBackblazeHelp = state is BackupsTokenFormState;
          return BrandHeroScreen(
            hasSupportDrawer: hasBackblazeHelp,
            heroTitle: context.tr('tokens.add_token'),
            heroSubtitle: name,
            heroIcon: Icons.add_circle_outline,
            ignoreBreakpoints: true,
            children: state is AddProviderTokenFormState
                ? [
                    _ProviderTokenForm(
                      formState: state,
                      checkState: checkState,
                    ),
                    if (hasBackblazeHelp) ...[
                      const SizedBox(height: 16),
                      Builder(
                        builder: (final context) => BrandButton.text(
                          title: context.tr('initializing.how'),
                          onPressed: () {
                            context.read<SupportSystemCubit>().showArticle(
                              article: 'how_backblaze',
                              context: context,
                            );
                            Scaffold.of(context).openEndDrawer();
                          },
                        ),
                      ),
                    ],
                  ]
                : _providerCards(context),
          );
        },
      );

  List<Widget> _providerCards(final BuildContext context) {
    final bloc = context.read<AddProviderTokenBloc>();
    return [
      if (kind == ProviderCredentialKind.hosting)
        for (final (index, provider)
            in ProviderSelectionCard.hostingProviders.indexed) ...[
          if (index != 0) const SizedBox(height: 16),
          ProviderSelectionCard.hosting(
            provider: provider,
            onSelect: () => bloc.add(HostingProviderSelected(provider)),
          ),
        ],
      if (kind == ProviderCredentialKind.dns)
        for (final (index, provider)
            in ProviderSelectionCard.dnsProviders.indexed) ...[
          if (index != 0) const SizedBox(height: 16),
          ProviderSelectionCard.dns(
            provider: provider,
            onSelect: () => bloc.add(DnsProviderSelected(provider)),
          ),
        ],
      if (kind == ProviderCredentialKind.backups)
        ProviderSelectionCard.backblaze(
          onSelect: () => bloc.add(
            const BackupsProviderSelected(BackupsProviderType.backblaze),
          ),
        ),
    ];
  }
}

class _ProviderTokenForm extends StatefulWidget {
  const _ProviderTokenForm({required this.formState, required this.checkState});

  final AddProviderTokenFormState formState;
  final CredentialCheckState checkState;

  @override
  State<_ProviderTokenForm> createState() => _ProviderTokenFormState();
}

class _ProviderTokenFormState extends State<_ProviderTokenForm> {
  late final (VoidCallback, Widget Function()) _form = _createForm();

  (VoidCallback, Widget Function()) _createForm() {
    final bloc = context.read<AddProviderTokenBloc>();
    switch (widget.formState) {
      case HostingTokenFormState():
        final form = ServerProviderForm(
          onSubmit: (final key) async {
            bloc.add(HostingTokenSubmitted(key));
          },
        );
        return (
          form.dispose,
          () => ServerProviderFormView(
            serverProviderForm: form,
            fieldLabel: context.tr('tokens.api_token'),
            submitLabel: context.tr('tokens.save_token'),
            checkState: widget.checkState,
          ),
        );
      case DnsTokenFormState(:final provider):
        final form = DnsProviderForm(
          providerType: provider,
          onSubmit: (final credential) async {
            bloc.add(DnsTokenSubmitted(credential));
          },
        );
        return (
          form.dispose,
          () => DnsProviderFormView(
            dnsProviderForm: form,
            tokenLabel: context.tr('tokens.api_token'),
            submitLabel: context.tr('tokens.save_token'),
            checkState: widget.checkState,
          ),
        );
      case BackupsTokenFormState():
        final form = BackblazeForm(
          onSubmit: (final credentials) async {
            bloc.add(BackupsTokenSubmitted(credentials));
          },
        );
        return (
          form.dispose,
          () => BackblazeFormView(
            backblazeForm: form,
            submitLabel: context.tr('tokens.save_token'),
            checkState: widget.checkState,
          ),
        );
    }
  }

  @override
  void dispose() {
    _form.$1();
    super.dispose();
  }

  @override
  Widget build(final BuildContext context) => _form.$2();
}
