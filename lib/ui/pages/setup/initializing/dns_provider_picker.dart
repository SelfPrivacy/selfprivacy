import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/cubit/server_installation/server_installation_cubit.dart';
import 'package:selfprivacy/logic/cubit/support_system/support_system_cubit.dart';
import 'package:selfprivacy/logic/forms/checks/dns_provider_credential_check.dart';
import 'package:selfprivacy/logic/forms/dns_provider_form.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/ui/atoms/buttons/outlined_button.dart';
import 'package:selfprivacy/ui/forms/dns_provider_form_view.dart';
import 'package:selfprivacy/ui/molecules/cards/provider_selection_card.dart';

class DnsProviderPicker extends StatefulWidget {
  const DnsProviderPicker({required this.serverInstallationCubit, super.key});

  final ServerInstallationCubit serverInstallationCubit;

  @override
  State<DnsProviderPicker> createState() => _DnsProviderPickerState();
}

class _DnsProviderPickerState extends State<DnsProviderPicker> {
  DnsProviderType selectedProvider = DnsProviderType.unknown;

  void setProvider(final DnsProviderType provider) {
    setState(() {
      selectedProvider = provider;
    });
  }

  @override
  Widget build(final BuildContext context) {
    switch (selectedProvider) {
      case DnsProviderType.unknown:
        return ProviderSelectionPage(
          serverInstallationCubit: widget.serverInstallationCubit,
          callback: setProvider,
        );

      case DnsProviderType.cloudflare:
        return ProviderInputDataPage(
          providerInfo: const ProviderPageInfo(
            providerType: DnsProviderType.cloudflare,
            pathToHow: 'how_cloudflare',
          ),
          serverInstallationCubit: widget.serverInstallationCubit,
        );

      case DnsProviderType.digitalOcean:
        return ProviderInputDataPage(
          providerInfo: const ProviderPageInfo(
            providerType: DnsProviderType.digitalOcean,
            pathToHow: 'how_digital_ocean',
          ),
          serverInstallationCubit: widget.serverInstallationCubit,
        );

      case DnsProviderType.desec:
        return ProviderInputDataPage(
          providerInfo: const ProviderPageInfo(
            providerType: DnsProviderType.desec,
            pathToHow: 'how_desec',
          ),
          serverInstallationCubit: widget.serverInstallationCubit,
        );

      case DnsProviderType.porkbun:
        return ProviderInputDataPage(
          providerInfo: const ProviderPageInfo(
            providerType: DnsProviderType.porkbun,
            pathToHow: 'how_porkbun',
          ),
          serverInstallationCubit: widget.serverInstallationCubit,
        );
    }
  }
}

class ProviderPageInfo {
  const ProviderPageInfo({required this.providerType, required this.pathToHow});

  final String pathToHow;
  final DnsProviderType providerType;
}

class ProviderInputDataPage extends StatefulWidget {
  const ProviderInputDataPage({
    required this.providerInfo,
    required this.serverInstallationCubit,
    super.key,
  });

  final ProviderPageInfo providerInfo;
  final ServerInstallationCubit serverInstallationCubit;

  @override
  State<ProviderInputDataPage> createState() => _ProviderInputDataPageState();
}

class _ProviderInputDataPageState extends State<ProviderInputDataPage> {
  late final DnsProviderForm dnsProviderForm;

  @override
  void initState() {
    super.initState();
    dnsProviderForm = DnsProviderForm(
      providerType: widget.providerInfo.providerType,
      validateCredential: checkDnsProviderCredential,
      onSubmit: widget.serverInstallationCubit.setDnsApiCredential,
    );
  }

  @override
  void dispose() {
    dnsProviderForm.dispose();
    super.dispose();
  }

  @override
  Widget build(final BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        context.tr('initializing.connect_to_dns'),
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      const SizedBox(height: 16),
      Text(
        context.tr('initializing.connect_to_server_provider_text'),
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      const SizedBox(height: 32),
      DnsProviderFormView(
        dnsProviderForm: dnsProviderForm,
        tokenLabel: 'Provider API Token',
        submitLabel: context.tr('basis.connect'),
      ),
      const SizedBox(height: 10),
      BrandOutlinedButton(
        child: Text(context.tr('initializing.how')),
        onPressed: () => context.read<SupportSystemCubit>().showArticle(
          article: widget.providerInfo.pathToHow,
          context: context,
        ),
      ),
    ],
  );
}

class ProviderSelectionPage extends StatelessWidget {
  const ProviderSelectionPage({
    required this.callback,
    required this.serverInstallationCubit,
    super.key,
  });

  final Function(DnsProviderType) callback;
  final ServerInstallationCubit serverInstallationCubit;

  @override
  Widget build(final BuildContext context) => SizedBox(
    width: double.infinity,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Text(
          context.tr('initializing.select_dns'),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 10),
        Text(
          context.tr('initializing.select_provider'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 10),
        for (final (index, provider)
            in ProviderSelectionCard.dnsProviders.indexed) ...[
          if (index != 0) const SizedBox(height: 16),
          ProviderSelectionCard.dns(
            provider: provider,
            onSelect: () async {
              await serverInstallationCubit.setDnsProviderType(provider);
              callback(provider);
            },
          ),
        ],
      ],
    ),
  );
}
