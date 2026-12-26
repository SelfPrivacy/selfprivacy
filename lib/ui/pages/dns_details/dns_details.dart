import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/dns_providers/desired_dns_record.dart';
import 'package:selfprivacy/logic/cubit/app_readiness/app_readiness_cubit.dart';
import 'package:selfprivacy/logic/cubit/dns_records/dns_records_cubit.dart';
import 'package:selfprivacy/logic/cubit/server_installation/server_installation_cubit.dart';
import 'package:selfprivacy/ui/atoms/icons/brand_icons.dart';
import 'package:selfprivacy/ui/atoms/list_tiles/section_headline.dart';
import 'package:selfprivacy/ui/layouts/brand_hero_screen.dart';
import 'package:selfprivacy/ui/molecules/cards/dns_state_card.dart';
import 'package:selfprivacy/ui/molecules/list_items/dns_record_item.dart';
import 'package:selfprivacy/utils/fake_data.dart';
import 'package:skeletonizer/skeletonizer.dart';

@RoutePage()
class DnsDetailsPage extends StatefulWidget {
  const DnsDetailsPage({super.key});

  @override
  State<DnsDetailsPage> createState() => _DnsDetailsPageState();
}

class _DnsDetailsPageState extends State<DnsDetailsPage> {
  @override
  Widget build(final BuildContext context) {
    final AppReadinessState appReadinessState = context
        .watch<AppReadinessCubit>()
        .state;
    final bool isReady = appReadinessState is ServerConfigured;
    final String domain = appReadinessState.domain;
    if (!isReady) {
      return BrandHeroScreen(
        hasBackButton: true,
        heroIcon: BrandIcons.globe,
        heroTitle: context.tr('domain.screen_title'),
        heroSubtitle: context.tr('not_ready_card.in_menu'),
        children: const [],
      );
    }

    final cubit = context.watch<DnsRecordsCubit>();
    final state = cubit.state;
    final dnsRecords = state.dnsRecords;
    final recordsToShow = dnsRecords.isEmpty
        ? FakeSelfPrivacyData.desiredDnsRecords
        : dnsRecords;
    final checking = state.dnsState == DnsRecordsStatus.refreshing;
    final refreshing = checking || dnsRecords.isEmpty;

    List<Widget> recordsSection(
      final String title,
      final String subtitle,
      final DnsRecordsCategory category,
    ) => [
      SectionHeadline(title: title, subtitle: subtitle),
      ...recordsToShow
          .where((final dnsRecord) => dnsRecord.category == category)
          .map(
            (final dnsRecord) => Skeletonizer(
              enabled: refreshing,
              enableSwitchAnimation: true,
              child: DnsRecordItem(
                dnsRecord: dnsRecord,
                refreshing: refreshing,
              ),
            ),
          ),
    ];

    final screen = BrandHeroScreen(
      hasBackButton: true,
      heroSubtitle: domain,
      heroIcon: BrandIcons.globe,
      heroTitle: context.tr('domain.screen_title'),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh),
          tooltip: MaterialLocalizations.of(
            context,
          ).refreshIndicatorSemanticLabel,
          onPressed: checking ? null : cubit.refresh,
        ),
      ],
      children: <Widget>[
        DnsStateCard(dnsState: state.dnsState, fixCallback: cubit.fix),
        const Gap(8),
        ...recordsSection(
          context.tr('domain.services_title'),
          context.tr('domain.services_subtitle'),
          DnsRecordsCategory.services,
        ),
        const Gap(8),
        ...recordsSection(
          context.tr('domain.email_title'),
          context.tr('domain.email_subtitle'),
          DnsRecordsCategory.email,
        ),
        const Gap(8),
        ...recordsSection(
          context.tr('domain.other_title'),
          context.tr('domain.other_subtitle'),
          DnsRecordsCategory.other,
        ),
      ],
    );
    final scrollBehavior = ScrollConfiguration.of(context);
    return RefreshIndicator(
      onRefresh: cubit.refresh,
      child: ScrollConfiguration(
        behavior: scrollBehavior.copyWith(
          physics: AlwaysScrollableScrollPhysics(
            parent: scrollBehavior.getScrollPhysics(context),
          ),
        ),
        child: screen,
      ),
    );
  }
}
