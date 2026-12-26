import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/config/app_controller/inherited_app_controller.dart';
import 'package:selfprivacy/config/connection_observation.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/logic/connection/lifecycle/reachability.dart';
import 'package:selfprivacy/logic/connection/server_connection_hub.dart';
import 'package:selfprivacy/logic/get_it/resources_model.dart';
import 'package:selfprivacy/ui/atoms/list_tiles/section_title.dart';
import 'package:selfprivacy/ui/layouts/brand_hero_screen.dart';
import 'package:selfprivacy/ui/molecules/list_items/token_renewal_subtitle.dart';
import 'package:selfprivacy/ui/router/router.dart';

@RoutePage()
class DeveloperSettingsPage extends StatefulWidget {
  const DeveloperSettingsPage({super.key});

  @override
  State<DeveloperSettingsPage> createState() => _DeveloperSettingsPageState();
}

class _DeveloperSettingsPageState extends State<DeveloperSettingsPage> {
  DeveloperSettingsModel get _settings => getIt<DeveloperSettingsModel>();
  final _hub = getIt<ServerConnectionHub>();
  late final _reachability = observeReachability(_hub);

  String? get _apiHost {
    final String? domain =
        getIt<ResourcesModel>().servers.firstOrNull?.domain.domainName ??
        getIt<WizardDataModel>().serverInstallation?.serverDomain?.domainName;
    return domain == null ? null : 'api.$domain';
  }

  @override
  Widget build(final BuildContext context) => StreamBuilder(
    stream: _hub.changes,
    builder: (final context, _) => _content(context),
  );

  Widget _content(final BuildContext context) => BrandHeroScreen(
    hasBackButton: true,
    hasFlashButton: false,
    heroTitle: context.tr('developer_settings.title'),
    heroSubtitle: context.tr('developer_settings.subtitle'),
    heroIcon: Icons.developer_mode_outlined,
    children: [
      SectionTitle(title: context.tr('developer_settings.server_setup')),
      SwitchListTile.adaptive(
        title: Text(context.tr('developer_settings.use_staging_acme')),
        subtitle: Text(
          context.tr('developer_settings.use_staging_acme_description'),
        ),
        value: _settings.stagingAcme,
        onChanged: (final bool value) async {
          await _settings.setStagingAcme(enabled: value);
          if (mounted) {
            setState(() {});
          }
        },
      ),
      SwitchListTile.adaptive(
        title: Text(context.tr('developer_settings.ignore_tls')),
        subtitle: Text(context.tr('developer_settings.ignore_tls_description')),
        value: _apiHost != null && _settings.unverifiedTlsHost == _apiHost,
        onChanged: _apiHost == null
            ? null
            : (final bool value) => setState(
                () => _settings.unverifiedTlsHost = value ? _apiHost : null,
              ),
      ),
      SwitchListTile.adaptive(
        title: Text(context.tr('developer_settings.allow_ssh_key_at_setup')),
        subtitle: Text(
          context.tr('developer_settings.allow_ssh_key_at_setup_description'),
        ),
        value: _settings.allowCustomSshKeyDuringSetup,
        onChanged: (final bool value) =>
            setState(() => _settings.allowCustomSshKeyDuringSetup = value),
      ),
      SectionTitle(title: context.tr('developer_settings.server_connection')),
      SwitchListTile.adaptive(
        title: Text(context.tr('developer_settings.automatic_token_renewal')),
        subtitle: TokenRenewalSubtitle(resourcesModel: getIt<ResourcesModel>()),
        value: _settings.automaticGraphqlTokenRefresh,
        onChanged: (final bool value) async {
          await _settings.setAutomaticGraphqlTokenRefresh(enabled: value);
          if (mounted) {
            setState(() {});
          }
        },
      ),
      SectionTitle(title: context.tr('troubleshooting.title')),
      ListTile(
        title: Text(context.tr('troubleshooting.configuration_switch_logs')),
        subtitle: Text(
          context.tr('troubleshooting.configuration_switch_logs_description'),
        ),
        enabled: _hub.active != null,
        onTap: () => context.navigateTo(
          RootRoute(
            children: [
              ServerLogsRoute(
                unitId: 'nixos-rebuild-switch-to-configuration.service',
              ),
            ],
          ),
        ),
      ),
      SectionTitle(title: context.tr('developer_settings.routing')),
      ListTile(
        title: Text(context.tr('developer_settings.reset_onboarding')),
        subtitle: Text(
          context.tr('developer_settings.reset_onboarding_description'),
        ),
        enabled: !InheritedAppController.of(context).shouldShowOnboarding,
        onTap: () => InheritedAppController.of(
          context,
        ).setShouldShowOnboarding(shouldOnboard: true),
      ),
      ListTile(
        title: Text(context.tr('storage.start_migration_button')),
        subtitle: Text(context.tr('storage.data_migration_notice')),
        enabled: _hub.active != null,
        onTap: () => context.navigateTo(
          RootRoute(children: [ServicesMigrationRoute(isMigration: true)]),
        ),
      ),
      SectionTitle(title: context.tr('developer_settings.cubit_statuses')),
      StreamBuilder<ReachabilityStatus?>(
        stream: _reachability,
        builder: (final context, final snapshot) => ListTile(
          title: Text(context.tr('developer_settings.connection_reachability')),
          subtitle: Text(snapshot.data?.name ?? '—'),
        ),
      ),
      SectionTitle(title: context.tr('developer_settings.servers')),
      ...getIt<ResourcesModel>().servers.map(
        (final server) => ListTile(
          title: Text(server.domain.domainName),
          subtitle: Text(context.tr('developer_settings.tap_for_more_info')),
          onTap: () async {
            await showModalBottomSheet(
              context: context,
              useRootNavigator: true,
              isScrollControlled: true,
              builder: (final BuildContext context) => DraggableScrollableSheet(
                expand: false,
                maxChildSize: 0.9,
                minChildSize: 0.4,
                initialChildSize: 0.6,
                builder: (final context, final scrollController) => ListView(
                  controller: scrollController,
                  children: [
                    ListTile(
                      title: Text(context.tr('server.server_id')),
                      subtitle: Text(
                        server.hostingDetails.providerId ?? 'manual',
                      ),
                    ),
                    ListTile(
                      title: Text(context.tr('server.location')),
                      subtitle: Text(
                        server.hostingDetails.serverLocation ??
                            context.tr('developer_settings.unknown'),
                      ),
                    ),
                    ListTile(
                      title: Text(context.tr('server.server_provider')),
                      subtitle: Text(
                        server.hostingDetails.provider.displayName,
                      ),
                    ),
                    ListTile(
                      title: Text(context.tr('developer_settings.server_type')),
                      subtitle: Text(
                        server.hostingDetails.serverType ??
                            context.tr('developer_settings.unknown'),
                      ),
                    ),
                    ListTile(
                      title: Text(
                        context.tr('developer_settings.server_volume_name'),
                      ),
                      subtitle: Text(server.hostingDetails.volume.name),
                    ),
                    ListTile(
                      title: Text(
                        context.tr('developer_settings.server_volume_size'),
                      ),
                      subtitle: Text(
                        server.hostingDetails.volume.sizeByte.toString(),
                      ),
                    ),
                    ListTile(
                      title: Text(
                        context.tr('developer_settings.server_volume_location'),
                      ),
                      subtitle: Text(
                        server.hostingDetails.volume.location ??
                            context.tr('developer_settings.unknown'),
                      ),
                    ),
                    ListTile(
                      title: Text(context.tr('developer_settings.server_ip')),
                      subtitle: Text(server.hostingDetails.ip4),
                    ),
                    ListTile(
                      title: Text(
                        context.tr('developer_settings.server_domain'),
                      ),
                      subtitle: Text(server.domain.domainName),
                    ),
                    ListTile(
                      title: Text(context.tr('server.dns_provider')),
                      subtitle: Text(server.domain.provider.displayName),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ],
  );
}
