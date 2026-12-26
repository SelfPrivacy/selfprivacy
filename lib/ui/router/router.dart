import 'package:animations/animations.dart';
import 'package:auto_route/auto_route.dart';
import 'package:collection/collection.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/models/disk_status.dart';
import 'package:selfprivacy/logic/models/hive/server.dart';
import 'package:selfprivacy/logic/models/hive/user.dart';
import 'package:selfprivacy/logic/models/provider_credential_reference.dart';
import 'package:selfprivacy/logic/models/service.dart';
import 'package:selfprivacy/ui/pages/backups/backup_details.dart';
import 'package:selfprivacy/ui/pages/backups/backups_list.dart';
import 'package:selfprivacy/ui/pages/devices/devices.dart';
import 'package:selfprivacy/ui/pages/devices/new_device.dart';
import 'package:selfprivacy/ui/pages/dns_details/dns_details.dart';
import 'package:selfprivacy/ui/pages/more/about_application.dart';
import 'package:selfprivacy/ui/pages/more/app_settings/app_settings.dart';
import 'package:selfprivacy/ui/pages/more/app_settings/developer_settings.dart';
import 'package:selfprivacy/ui/pages/more/console/console_page.dart';
import 'package:selfprivacy/ui/pages/more/more.dart';
import 'package:selfprivacy/ui/pages/more/tokens/add_provider_token.dart';
import 'package:selfprivacy/ui/pages/more/tokens/add_server_provider_token.dart';
import 'package:selfprivacy/ui/pages/more/tokens/provider_token_details.dart';
import 'package:selfprivacy/ui/pages/more/tokens/tokens_page.dart';
import 'package:selfprivacy/ui/pages/onboarding/onboarding.dart';
import 'package:selfprivacy/ui/pages/providers/providers.dart';
import 'package:selfprivacy/ui/pages/recovery_key/recovery_key.dart';
import 'package:selfprivacy/ui/pages/root/main_shell.dart';
import 'package:selfprivacy/ui/pages/root/root_route.dart';
import 'package:selfprivacy/ui/pages/server/logs.dart';
import 'package:selfprivacy/ui/pages/server/memory_usage_by_service.dart';
import 'package:selfprivacy/ui/pages/server/server_details.dart';
import 'package:selfprivacy/ui/pages/server/settings/credential_policy/credential_policy.dart';
import 'package:selfprivacy/ui/pages/server/settings/server_settings.dart';
import 'package:selfprivacy/ui/pages/server/settings/telemetry/telemetry.dart';
import 'package:selfprivacy/ui/pages/server/settings/update_channel/select_update_channel.dart';
import 'package:selfprivacy/ui/pages/server_storage/binds_migration/services_migration.dart';
import 'package:selfprivacy/ui/pages/server_storage/extending_volume.dart';
import 'package:selfprivacy/ui/pages/server_storage/server_storage.dart';
import 'package:selfprivacy/ui/pages/services/service.dart';
import 'package:selfprivacy/ui/pages/services/service_settings.dart';
import 'package:selfprivacy/ui/pages/services/services.dart';
import 'package:selfprivacy/ui/pages/services/services_catalog.dart';
import 'package:selfprivacy/ui/pages/setup/initializing/initializing.dart';
import 'package:selfprivacy/ui/pages/setup/recovering/recovery_routing.dart';
import 'package:selfprivacy/ui/pages/users/new_user.dart';
import 'package:selfprivacy/ui/pages/users/reset_password/reset_password_page.dart';
import 'package:selfprivacy/ui/pages/users/user_details_page/user_details.dart';
import 'package:selfprivacy/ui/pages/users/users.dart';

part 'router.gr.dart';

Widget fadeThroughTransition(
  final BuildContext context,
  final Animation<double> animation,
  final Animation<double> secondaryAnimation,
  final Widget child,
) => SharedAxisTransition(
  key: UniqueKey(),
  animation: animation,
  secondaryAnimation: secondaryAnimation,
  transitionType: SharedAxisTransitionType.vertical,
  child: child,
);

@AutoRouterConfig(
  // transitionsBuilder: fadeThroughTransition,
  replaceInRouteName: 'Page|Screen,Route',
)
class RootRouter extends RootStackRouter {
  RootRouter(final GlobalKey<NavigatorState> navigatorKey)
    : super(navigatorKey: navigatorKey);

  @override
  RouteType get defaultRouteType => const RouteType.material();

  DeepLink buildDeepLink(final PlatformDeepLink link) {
    final shell = link.matches.lastOrNull;
    final children = shell?.children;
    if (!link.initial ||
        shell?.name != MainShellRoute.name ||
        children == null ||
        children.isEmpty ||
        children.any((final child) => child.name == RootRoute.name)) {
      return link;
    }

    return DeepLink([
      MainShellRoute(
        children: [const RootRoute(), ...children.map(PageRouteInfo.fromMatch)],
      ),
    ]);
  }

  @override
  final List<AutoRoute> routes = [
    AutoRoute(page: OnboardingRoute.page),
    AutoRoute(page: InitializingRoute.page),
    AutoRoute(page: RecoveryRoutingRoute.page),
    AutoRoute(
      page: MainShellRoute.page,
      path: '/',
      children: [
        AutoRoute(
          page: RootRoute.page,
          path: '',
          children: [
            CustomRoute(
              page: ProvidersRoute.page,
              usesPathAsKey: true,
              path: '',
              transitionsBuilder: fadeThroughTransition,
              duration: const Duration(milliseconds: 400),
            ),
            CustomRoute(
              page: ServicesRoute.page,
              usesPathAsKey: true,
              transitionsBuilder: fadeThroughTransition,
              duration: const Duration(milliseconds: 400),
            ),
            CustomRoute(
              page: UsersRoute.page,
              usesPathAsKey: true,
              transitionsBuilder: fadeThroughTransition,
              duration: const Duration(milliseconds: 400),
            ),
            CustomRoute(
              page: MoreRoute.page,
              usesPathAsKey: true,
              transitionsBuilder: fadeThroughTransition,
              duration: const Duration(milliseconds: 400),
            ),
            AutoRoute(page: UserDetailsRoute.page),
            AutoRoute(page: NewUserRoute.page),
            AutoRoute(page: ResetPasswordRoute.page),
            AutoRoute(page: RecoveryKeyRoute.page),
            AutoRoute(page: DevicesRoute.page),
            AutoRoute(page: NewDeviceRoute.page),
            AutoRoute(page: ServiceRoute.page),
            AutoRoute(page: ServiceSettingsRoute.page),
            AutoRoute(page: ServicesCatalogRoute.page),
            AutoRoute(page: ServerDetailsRoute.page),
            AutoRoute(page: SelectTimezoneRoute.page),
            AutoRoute(page: SelectUpdateChannelRoute.page),
            AutoRoute(page: CredentialPolicyRoute.page),
            AutoRoute(page: TelemetryRoute.page),
            AutoRoute(page: DnsDetailsRoute.page),
            AutoRoute(page: BackupDetailsRoute.page),
            AutoRoute(page: BackupsListRoute.page),
            AutoRoute(page: ServerStorageRoute.page),
            AutoRoute(page: ExtendingVolumeRoute.page),
            AutoRoute(page: ServerSettingsRoute.page),
            AutoRoute(page: ServerLogsRoute.page),
            AutoRoute(page: MemoryUsageByServiceRoute.page),
            AutoRoute(page: ServicesMigrationRoute.page),
          ],
        ),
        AutoRoute(page: AppSettingsRoute.page),
        AutoRoute(page: AboutApplicationRoute.page),
        AutoRoute(page: DeveloperSettingsRoute.page),
        AutoRoute(page: TokensRoute.page),
        AutoRoute(page: AddProviderTokenRoute.page),
        AutoRoute(page: ProviderTokenDetailsRoute.page),
        AutoRoute(page: AddServerProviderTokenRoute.page),
      ],
    ),
    AutoRoute(page: ConsoleRoute.page),
  ];
}

// Function to map route names to route titles
String getRouteTitle(final String routeName) {
  switch (routeName) {
    case 'MainShellRoute':
    case 'RootRoute':
      return 'basis.app_name';
    case 'ProvidersRoute':
      return 'basis.providers_title';
    case 'ServicesRoute':
    case 'ServiceRoute':
      return 'basis.services';
    case 'ServiceSettingsRoute':
      return 'service_page.settings';
    case 'ServicesCatalogRoute':
      return 'services_catalog.title';
    case 'UsersRoute':
      return 'basis.users';
    case 'MoreRoute':
      return 'basis.more';
    case 'AppSettingsRoute':
      return 'application_settings.title';
    case 'UserDetailsRoute':
      return 'users.details_title';
    case 'NewUserRoute':
      return 'users.new_user';
    case 'ResetPasswordRoute':
      return 'users.reset_password';
    case 'RecoveryKeyRoute':
      return 'recovery_key.key_main_header';
    case 'DevicesRoute':
      return 'devices.main_screen.header';
    case 'AboutApplicationRoute':
      return 'about_application_page.title';
    case 'ConsoleRoute':
      return 'console_page.title';
    case 'DeveloperSettingsRoute':
      return 'developer_settings.title';
    case 'DnsDetailsRoute':
      return 'domain.screen_title';
    case 'ServerDetailsRoute':
      return 'server.card_title';
    case 'ServerSettingsRoute':
      return 'server.settings';
    case 'SelectUpdateChannelRoute':
      return 'server.update_channel.title';
    case 'CredentialPolicyRoute':
      return 'server.credential_policy.title';
    case 'TelemetryRoute':
      return 'server.telemetry.title';
    case 'SelectTimezoneRoute':
      return 'server.select_timezone';
    case 'ServerLogsRoute':
      return 'server.logs';
    case 'BackupDetailsRoute':
      return 'backup.card_title';
    case 'BackupsListRoute':
      return 'backup.snapshots_title';
    case 'ServerStorageRoute':
      return 'storage.card_title';
    case 'ServicesMigrationRoute':
      return 'storage.data_migration_title';
    case 'ExtendingVolumeRoute':
      return 'storage.extending_volume_title';
    case 'TokensRoute':
      return 'tokens.title';
    case 'MemoryUsageByServiceRoute':
      return 'resource_chart.memory';
    case 'AddServerProviderTokenRoute':
      return 'tokens.add_server_provider_token';
    case 'AddProviderTokenRoute':
      return 'tokens.add_token';
    case 'ProviderTokenDetailsRoute':
      return 'tokens.token_details';
    default:
      return routeName;
  }
}
