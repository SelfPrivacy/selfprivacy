import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/config/brand_theme.dart';
import 'package:selfprivacy/logic/cubit/app_readiness/app_readiness_cubit.dart';
import 'package:selfprivacy/logic/cubit/server_installation/server_installation_cubit.dart';
import 'package:selfprivacy/ui/atoms/icons/brand_icons.dart';
import 'package:selfprivacy/ui/molecules/list_items/more_menu_item.dart';
import 'package:selfprivacy/ui/organisms/headers/brand_header.dart';
import 'package:selfprivacy/ui/router/router.dart';
import 'package:selfprivacy/utils/breakpoints.dart';

@RoutePage()
class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(final BuildContext context) {
    final bool isReady =
        context.watch<AppReadinessCubit>().state is ServerConfigured;

    return Scaffold(
      appBar: Breakpoints.small.isActive(context)
          ? BrandHeader(title: context.tr('basis.more'))
          : null,
      body: ListView(
        children: [
          Padding(
            padding: paddingH16V0,
            child: Column(
              children: [
                if (!isReady)
                  MoreMenuItem(
                    title: context.tr('more_page.configuration_wizard'),
                    iconData: Icons.change_history_outlined,
                    goTo: () => const InitializingRoute(),
                    subtitle: context.tr('not_ready_card.in_menu'),
                    accent: true,
                  ),
                if (isReady)
                  MoreMenuItem(
                    title: context.tr('more_page.create_ssh_key'),
                    iconData: Icons.key_outlined,
                    goTo: () => UserDetailsRoute(login: 'root'),
                  ),
                if (isReady)
                  MoreMenuItem(
                    iconData: Icons.password_outlined,
                    goTo: () => const RecoveryKeyRoute(),
                    title: context.tr('recovery_key.key_main_header'),
                  ),
                if (isReady)
                  MoreMenuItem(
                    iconData: Icons.devices_outlined,
                    goTo: () => const DevicesRoute(),
                    title: context.tr('devices.main_screen.header'),
                  ),
                MoreMenuItem(
                  iconData: Icons.token_outlined,
                  title: context.tr('tokens.title'),
                  goTo: () => const TokensRoute(),
                ),
                MoreMenuItem(
                  title: context.tr('application_settings.title'),
                  iconData: Icons.settings_outlined,
                  goTo: () => const AppSettingsRoute(),
                ),
                MoreMenuItem(
                  title: context.tr('about_application_page.title'),
                  iconData: Icons.info_outline,
                  goTo: () => const AboutApplicationRoute(),
                  longGoTo: const DeveloperSettingsRoute(),
                ),
                if (!isReady)
                  MoreMenuItem(
                    title: context.tr('more_page.onboarding'),
                    iconData: Icons.play_circle_outlined,
                    goTo: () => const OnboardingRoute(),
                  ),
                MoreMenuItem(
                  title: context.tr('console_page.title'),
                  iconData: BrandIcons.terminal,
                  goTo: () => const ConsoleRoute(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
