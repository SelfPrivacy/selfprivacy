import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:gap/gap.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/logic/bloc/add_provider_token/add_provider_token_bloc.dart';
import 'package:selfprivacy/logic/bloc/add_provider_token/add_provider_token_event.dart';
import 'package:selfprivacy/logic/bloc/add_provider_token/add_provider_token_state.dart';
import 'package:selfprivacy/logic/cubit/support_system/support_system_cubit.dart';
import 'package:selfprivacy/logic/forms/checks/credential_check_state.dart';
import 'package:selfprivacy/logic/forms/server_provider_form.dart';
import 'package:selfprivacy/logic/get_it/resources_model.dart';
import 'package:selfprivacy/logic/models/hive/server.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/ui/atoms/buttons/brand_button.dart';
import 'package:selfprivacy/ui/forms/server_provider_form_view.dart';
import 'package:selfprivacy/ui/layouts/brand_hero_screen.dart';
import 'package:selfprivacy/ui/pages/setup/recovering/recovery_confirm_server.dart';

@RoutePage()
class AddServerProviderTokenPage extends StatelessWidget
    implements AutoRouteWrapper {
  const AddServerProviderTokenPage({required this.server, super.key});

  final Server server;

  @override
  Widget wrappedRoute(final BuildContext context) => BlocProvider(
    create: (final context) =>
        AddProviderTokenBloc.forServer(getIt<ResourcesModel>(), server: server),
    child: this,
  );

  @override
  Widget build(final BuildContext context) =>
      _AddServerProviderTokenView(serverDomain: server.domain.domainName);
}

class _AddServerProviderTokenView extends StatefulWidget {
  const _AddServerProviderTokenView({required this.serverDomain});

  final String serverDomain;

  @override
  State<_AddServerProviderTokenView> createState() =>
      _AddServerProviderTokenViewState();
}

class _AddServerProviderTokenViewState
    extends State<_AddServerProviderTokenView> {
  late final ServerProviderForm _form = ServerProviderForm(
    onSubmit: (final token) async {
      context.read<AddProviderTokenBloc>().add(HostingTokenSubmitted(token));
    },
  );

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  Widget _unknownProvider(final BuildContext context) => BrandHeroScreen(
    heroTitle: context.tr('tokens.server_provider_unknown'),
    heroSubtitle: context.tr('tokens.server_provider_unknown_description'),
    hasBackButton: true,
    hasFlashButton: false,
    ignoreBreakpoints: true,
    onBackButtonPressed: () {
      Navigator.of(context).popUntil((final route) => route.isFirst);
    },
    children: [
      BrandButton.filled(
        title: context.tr('basis.close'),
        onPressed: () =>
            Navigator.of(context).popUntil((final route) => route.isFirst),
      ),
    ],
  );

  @override
  Widget build(final BuildContext context) =>
      BlocConsumer<AddProviderTokenBloc, AddProviderTokenState>(
        listener: (final context, final state) {
          if (state is! HostingTokenFormState) {
            return;
          }
          switch (state.submission) {
            case AddProviderTokenSaved():
              Navigator.of(context).popUntil((final route) => route.isFirst);
            case AddProviderTokenSaveFailed() || HostingServerLinkFailed():
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(context.tr('tokens.save_failed'))),
              );
            default:
              break;
          }
        },
        builder: (final context, final state) {
          if (state is! HostingTokenFormState ||
              state.provider == ServerProviderType.unknown) {
            return _unknownProvider(context);
          }
          final submission = state.submission;
          if (submission is HostingServerSelectionState) {
            return HostingServerSelection(
              servers: submission.servers,
              linking: submission is HostingServerLinking,
              onConfirm: (final server) => context
                  .read<AddProviderTokenBloc>()
                  .add(HostingServerConfirmed(server.providerId)),
            );
          }
          final checkState = switch (submission) {
            AddProviderTokenSaving() => const CredentialCheckRunning(),
            AddProviderTokenRejected(:final failure) => CredentialCheckFailed(
              failure,
            ),
            _ => const CredentialCheckIdle(),
          };
          return _TokenProviderInput(
            serverProviderForm: _form,
            provider: state.provider,
            serverDomain: widget.serverDomain,
            checkState: checkState,
          );
        },
      );
}

class _TokenProviderInput extends StatelessWidget {
  const _TokenProviderInput({
    required this.serverProviderForm,
    required this.provider,
    required this.serverDomain,
    required this.checkState,
  });

  final ServerProviderForm serverProviderForm;
  final CredentialCheckState checkState;
  final ServerProviderType provider;
  final String serverDomain;

  @override
  Widget build(final BuildContext context) => BrandHeroScreen(
    heroTitle: context.tr(
      'recovering.provider_connected',
      args: [provider.displayName],
    ),
    heroSubtitle: context.tr(
      'recovering.provider_connected_description',
      args: [serverDomain],
    ),
    hasBackButton: true,
    hasFlashButton: false,
    hasSupportDrawer: true,
    onBackButtonPressed: () {
      Navigator.of(context).popUntil((final route) => route.isFirst);
    },
    children: [
      ServerProviderFormView(
        serverProviderForm: serverProviderForm,
        checkState: checkState,
        fieldLabel: context.tr(
          'recovering.provider_connected_placeholder',
          args: [provider.displayName],
        ),
        submitLabel: context.tr('basis.continue'),
      ),
      const Gap(16),
      Builder(
        builder: (final context) => BrandButton.text(
          title: context.tr('initializing.how'),
          onPressed: () => context.read<SupportSystemCubit>().showArticle(
            article: provider.supportArticle,
            context: context,
          ),
        ),
      ),
    ],
  );
}
