import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/cubit/server_installation/server_installation_cubit.dart';
import 'package:selfprivacy/logic/cubit/support_system/support_system_cubit.dart';
import 'package:selfprivacy/logic/forms/checks/server_provider_credential_check.dart';
import 'package:selfprivacy/logic/forms/server_provider_form.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/ui/atoms/buttons/outlined_button.dart';
import 'package:selfprivacy/ui/forms/server_provider_form_view.dart';
import 'package:selfprivacy/ui/layouts/responsive_layout_with_infobox.dart';
import 'package:selfprivacy/ui/molecules/cards/provider_selection_card.dart';
import 'package:selfprivacy/ui/molecules/info_box/info_box.dart';

class ServerProviderPicker extends StatefulWidget {
  const ServerProviderPicker({
    required this.serverInstallationCubit,
    super.key,
  });

  final ServerInstallationCubit serverInstallationCubit;

  @override
  State<ServerProviderPicker> createState() => _ServerProviderPickerState();
}

class _ServerProviderPickerState extends State<ServerProviderPicker> {
  late final ServerProviderForm serverProviderForm;
  ServerProviderType selectedProvider = ServerProviderType.unknown;

  @override
  void initState() {
    super.initState();
    serverProviderForm = ServerProviderForm(
      validateCredential: (final credential) =>
          checkServerProviderCredential(selectedProvider, credential),
      onSubmit: widget.serverInstallationCubit.setServerProviderKey,
    );
  }

  @override
  void dispose() {
    serverProviderForm.dispose();
    super.dispose();
  }

  void setProvider(final ServerProviderType provider) {
    setState(() {
      selectedProvider = provider;
    });
  }

  @override
  Widget build(final BuildContext context) {
    switch (selectedProvider) {
      case ServerProviderType.unknown:
        return ProviderSelectionPage(
          serverInstallationCubit: widget.serverInstallationCubit,
          callback: setProvider,
        );

      case ServerProviderType.hetzner:
        return ProviderInputDataPage(
          serverProviderForm: serverProviderForm,
          providerInfo: ProviderPageInfo(
            providerType: ServerProviderType.hetzner,
            pathToHow: 'how_hetzner',
            image: Image.asset('assets/images/logos/hetzner.png', width: 150),
          ),
        );

      case ServerProviderType.digitalOcean:
        return ProviderInputDataPage(
          serverProviderForm: serverProviderForm,
          providerInfo: ProviderPageInfo(
            providerType: ServerProviderType.digitalOcean,
            pathToHow: 'how_digital_ocean',
            image: Image.asset(
              'assets/images/logos/digital_ocean.png',
              width: 150,
            ),
          ),
        );
    }
  }
}

class ProviderPageInfo {
  const ProviderPageInfo({
    required this.providerType,
    required this.pathToHow,
    required this.image,
  });

  final String pathToHow;
  final Image image;
  final ServerProviderType providerType;
}

class ProviderInputDataPage extends StatelessWidget {
  const ProviderInputDataPage({
    required this.providerInfo,
    required this.serverProviderForm,
    super.key,
  });

  final ProviderPageInfo providerInfo;
  final ServerProviderForm serverProviderForm;

  @override
  Widget build(final BuildContext context) => ResponsiveLayoutWithInfobox(
    topChild: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr(
            'initializing.connect_to_server_provider',
            namedArgs: {'provider': providerInfo.providerType.displayName},
          ),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 16),
        Text(
          context.tr('initializing.connect_to_server_provider_text'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    ),
    primaryColumn: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ServerProviderFormView(
          serverProviderForm: serverProviderForm,
          fieldLabel: 'Provider API Token',
          submitLabel: context.tr('basis.connect'),
        ),
        const SizedBox(height: 10),
        BrandOutlinedButton(
          child: Text(context.tr('initializing.how')),
          onPressed: () {
            context.read<SupportSystemCubit>().showArticle(
              article: providerInfo.pathToHow,
              context: context,
            );
          },
        ),
      ],
    ),
  );
}

class ProviderSelectionPage extends StatelessWidget {
  const ProviderSelectionPage({
    required this.callback,
    required this.serverInstallationCubit,
    super.key,
  });

  final Function(ServerProviderType) callback;
  final ServerInstallationCubit serverInstallationCubit;

  @override
  Widget build(final BuildContext context) => SizedBox(
    width: double.infinity,
    child: ResponsiveLayoutWithInfobox(
      topChild: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('initializing.connect_to_server'),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 10),
          Text(
            context.tr('initializing.select_provider'),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
      primaryColumn: Column(
        children: [
          for (final (index, provider)
              in ProviderSelectionCard.hostingProviders.indexed) ...[
            if (index != 0) const SizedBox(height: 16),
            ProviderSelectionCard.hosting(
              provider: provider,
              onSelect: () async {
                await serverInstallationCubit.setServerProviderType(provider);
                callback(provider);
              },
            ),
          ],
        ],
      ),
      secondaryColumn: InfoBox(
        text: context.tr('initializing.select_provider_notice'),
      ),
    ),
  );
}
