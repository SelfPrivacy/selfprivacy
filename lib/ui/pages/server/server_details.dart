import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/config/connection_blocs.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/logic/bloc/volumes/volumes_bloc.dart';
import 'package:selfprivacy/logic/connection/server_connection.dart';
import 'package:selfprivacy/logic/cubit/app_readiness/app_readiness_cubit.dart';
import 'package:selfprivacy/logic/get_it/resources_model.dart';
import 'package:selfprivacy/ui/atoms/icons/brand_icons.dart';
import 'package:selfprivacy/ui/atoms/list_tiles/section_headline.dart';
import 'package:selfprivacy/ui/layouts/brand_hero_screen.dart';
import 'package:selfprivacy/ui/molecules/cards/server_text_details_card.dart';
import 'package:selfprivacy/ui/molecules/cards/storage_card.dart';
import 'package:selfprivacy/ui/organisms/charts/server_charts.dart';
import 'package:selfprivacy/ui/router/router.dart';

var navigatorKey = GlobalKey<NavigatorState>();

@RoutePage()
class ServerDetailsPage extends StatefulWidget {
  const ServerDetailsPage({super.key});

  @override
  State<ServerDetailsPage> createState() => _ServerDetailsPageState();
}

class _ServerDetailsPageState extends State<ServerDetailsPage>
    with SingleTickerProviderStateMixin {
  late TabController tabController;

  @override
  void dispose() {
    tabController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    tabController = TabController(length: 2, vsync: this);
    tabController.addListener(() {
      setState(() {});
    });
    super.initState();
  }

  @override
  Widget build(final BuildContext context) {
    final bool isReady =
        context.watch<AppReadinessCubit>().state is ServerConfigured;

    if (!isReady) {
      return BrandHeroScreen(
        heroIcon: BrandIcons.server,
        heroTitle: context.tr('server.card_title'),
        heroSubtitle: context.tr('not_ready_card.in_menu'),
        children: const [],
      );
    }

    return BrandHeroScreen(
      hasFlashButton: true,
      heroIcon: BrandIcons.server,
      heroTitle: context.tr('server.card_title'),
      heroSubtitle: context.tr('server.description'),
      children: [
        if (context.watch<VolumesBloc>().state case VolumesUnavailable(
          :final isUnsupported,
        ))
          Text(
            (isUnsupported
                    ? 'basis.feature_unsupported'
                    : 'basis.network_error')
                .tr(context: context),
          )
        else
          StorageCard(
            diskStatus: context.watch<VolumesBloc>().state.diskStatus,
          ),
        const SizedBox(height: 16),
        ListTile(
          title: Text(context.tr('server.settings')),
          leading: const Icon(Icons.settings_outlined),
          onTap: () => context.pushRoute(const ServerSettingsRoute()),
        ),
        ListTile(
          title: Text(context.tr('server.logs')),
          leading: const Icon(Icons.manage_search_outlined),
          onTap: () => context.pushRoute(ServerLogsRoute()),
        ),
        const Divider(height: 32),
        SectionHeadline(title: context.tr('server.resource_usage')),
        const SizedBox(height: 8),
        BlocProvider(
          create: (final context) => createMetricsCubit(
            context.read<ServerConnection>(),
            resources: getIt<ResourcesModel>(),
          ),
          child: const ServerCharts(),
        ),
        const SizedBox(height: 8),
        const ServerTextDetailsCard(),
      ],
    );
  }
}
