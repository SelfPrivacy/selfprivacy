import 'package:easy_localization/easy_localization.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/cubit/server_installation/server_installation_cubit.dart';
import 'package:selfprivacy/logic/cubit/support_system/support_system_cubit.dart';
import 'package:selfprivacy/logic/forms/checks/server_provider_credential_check.dart';
import 'package:selfprivacy/logic/forms/server_provider_form.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/ui/atoms/buttons/brand_button.dart';
import 'package:selfprivacy/ui/forms/server_provider_form_view.dart';
import 'package:selfprivacy/ui/layouts/brand_hero_screen.dart';

class RecoveryServerProviderConnected extends StatefulWidget {
  const RecoveryServerProviderConnected({super.key});

  @override
  State<RecoveryServerProviderConnected> createState() =>
      _RecoveryServerProviderConnectedState();
}

class _RecoveryServerProviderConnectedState
    extends State<RecoveryServerProviderConnected> {
  late final ServerProviderForm serverProviderForm;

  @override
  void initState() {
    super.initState();
    final providerType = context
        .read<ServerInstallationCubit>()
        .state
        .serverDetails
        ?.provider;
    serverProviderForm = ServerProviderForm(
      validateCredential: (final credential) => checkServerProviderCredential(
        providerType ?? ServerProviderType.unknown,
        credential,
      ),
      onSubmit: context.read<ServerInstallationCubit>().setServerProviderKey,
    );
  }

  @override
  void dispose() {
    serverProviderForm.dispose();
    super.dispose();
  }

  @override
  Widget build(final BuildContext context) {
    final ServerInstallationCubit appConfig = context
        .watch<ServerInstallationCubit>();

    final displayName =
        appConfig.state.serverDetails?.provider.displayName ??
        'Server Provider';

    final supportArticle =
        appConfig.state.serverDetails?.provider.supportArticle ?? '';

    if (appConfig.state.serverDetails?.provider == ServerProviderType.unknown) {
      return BrandHeroScreen(
        heroTitle: context.tr('recovering.server_provider_unknown'),
        heroSubtitle: context.tr(
          'recovering.server_provider_unknown_description',
        ),
        hasBackButton: true,
        hasFlashButton: false,
        ignoreBreakpoints: true,
        onBackButtonPressed: () {
          Navigator.of(context).popUntil((final route) => route.isFirst);
        },
        children: [
          BrandButton.filled(
            title: context.tr('basis.continue'),
            onPressed: () => context
                .read<ServerInstallationCubit>()
                .skipSettingServerProviderKey(),
          ),
        ],
      );
    }

    return BrandHeroScreen(
      heroTitle: context.tr(
        'recovering.provider_connected',
        args: [displayName],
      ),
      heroSubtitle: context.tr(
        'recovering.provider_connected_description',
        args: [appConfig.state.serverDomain?.domainName ?? 'your domain'],
      ),
      hasBackButton: true,
      hasFlashButton: false,
      ignoreBreakpoints: true,
      hasSupportDrawer: true,
      onBackButtonPressed: () {
        Navigator.of(context).popUntil((final route) => route.isFirst);
      },
      children: [
        ServerProviderFormView(
          serverProviderForm: serverProviderForm,
          fieldLabel: context.tr(
            'recovering.provider_connected_placeholder',
            args: [displayName],
          ),
          submitLabel: context.tr('basis.continue'),
        ),
        const Gap(16),
        Builder(
          builder: (final context) => BrandButton.text(
            title: context.tr('initializing.how'),
            onPressed: () => context.read<SupportSystemCubit>().showArticle(
              article: supportArticle,
              context: context,
            ),
          ),
        ),
        const Gap(16),
        BrandButton.text(
          title: context.tr('recovering.login_later'),
          onPressed: () => context
              .read<ServerInstallationCubit>()
              .skipSettingServerProviderKey(),
        ),
      ],
    );
  }
}
