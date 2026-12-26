import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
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
  Widget wrappedRoute(BuildContext context) => BlocProvider(
    create: (context) =>
        AddProviderTokenBloc.forServer(getIt<ResourcesModel>(), server: server),
    child: this,
  );

  @override
  Widget build(BuildContext context) =>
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
    onSubmit: (token) async {
      context.read<AddProviderTokenBloc>().add(HostingTokenSubmitted(token));
    },
  );

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  Widget _unknownProvider(BuildContext context) => BrandHeroScreen(
    heroTitle: context.tr('tokens.server_provider_unknown'),
    heroSubtitle: context.tr('tokens.server_provider_unknown_description'),
    hasBackButton: true,
    hasFlashButton: false,
    ignoreBreakpoints: true,
    onBackButtonPressed: () {
      Navigator.of(context).popUntil((route) => route.isFirst);
    },
    children: [
      BrandButton.filled(
        title: context.tr('basis.close'),
        onPressed: () =>
            Navigator.of(context).popUntil((route) => route.isFirst),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<AddProviderTokenBloc, AddProviderTokenState>(
        listener: (context, state) {
          if (state is! HostingTokenFormState) {
            return;
          }
          switch (state.submission) {
            case AddProviderTokenSaved():
              Navigator.of(context).popUntil((route) => route.isFirst);
            case AddProviderTokenSaveFailed() || HostingServerLinkFailed():
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(context.tr('tokens.save_failed'))),
              );
            default:
              break;
          }
        },
        builder: (context, state) {
          if (state is! HostingTokenFormState ||
              state.provider == ServerProviderType.unknown) {
            return _unknownProvider(context);
          }
          final submission = state.submission;
          if (submission is HostingServerSelectionState) {
            return HostingServerSelection(
              servers: submission.servers,
              linking: submission is HostingServerLinking,
              onConfirm: (server) => context.read<AddProviderTokenBloc>().add(
                HostingServerConfirmed(server.providerId),
              ),
            );
          }
          return _TokenProviderInput(
            serverProviderForm: _form,
            provider: state.provider,
            serverDomain: widget.serverDomain,
            checkState: state.checkState,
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
  Widget build(BuildContext context) => BrandHeroScreen(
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
      Navigator.of(context).popUntil((route) => route.isFirst);
    },
    children: [
      ServerProviderFormView(
        serverProviderForm: serverProviderForm,
        checkState: checkState,
        onChanged: () {
          if (checkState is CredentialCheckFailed) {
            context.read<AddProviderTokenBloc>().add(
              const ProviderTokenEdited(),
            );
          }
        },
        fieldLabel: context.tr(
          'recovering.provider_connected_placeholder',
          args: [provider.displayName],
        ),
        submitLabel: context.tr('basis.continue'),
      ),
      const Gap(16),
      Builder(
        builder: (context) => BrandButton.text(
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
