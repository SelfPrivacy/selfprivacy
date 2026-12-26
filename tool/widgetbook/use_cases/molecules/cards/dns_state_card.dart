import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/ui/molecules/cards/dns_state_card.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../catalog_case.dart';

@UseCase(name: 'uninitialized', type: DnsStateCard, path: '[Molecules]/cards')
Widget dnsStateCardUninitialized(BuildContext context) => CatalogCase(
  key: const ValueKey('DnsStateCard/uninitialized'),
  id: 'DnsStateCard/uninitialized',
  variant: 'uninitialized',
  host: .content,
  width: 560,
  height: 250,
  builder: (context, fixtures, controller, update) => DnsStateCard(
    dnsState: .uninitialized,
    fixCallback: () => catalogActions.record('Fix DNS'),
  ),
);

@UseCase(name: 'refreshing', type: DnsStateCard, path: '[Molecules]/cards')
Widget dnsStateCardRefreshing(BuildContext context) => CatalogCase(
  key: const ValueKey('DnsStateCard/refreshing'),
  id: 'DnsStateCard/refreshing',
  variant: 'refreshing',
  host: .content,
  width: 560,
  height: 250,
  builder: (context, fixtures, controller, update) => DnsStateCard(
    dnsState: .refreshing,
    fixCallback: () => catalogActions.record('Fix DNS'),
  ),
);

@UseCase(name: 'good', type: DnsStateCard, path: '[Molecules]/cards')
Widget dnsStateCardGood(BuildContext context) => CatalogCase(
  key: const ValueKey('DnsStateCard/good'),
  id: 'DnsStateCard/good',
  variant: 'good',
  host: .content,
  width: 560,
  height: 250,
  builder: (context, fixtures, controller, update) => DnsStateCard(
    dnsState: .good,
    fixCallback: () => catalogActions.record('Fix DNS'),
  ),
);

@UseCase(name: 'error', type: DnsStateCard, path: '[Molecules]/cards')
Widget dnsStateCardError(BuildContext context) => CatalogCase(
  key: const ValueKey('DnsStateCard/error'),
  id: 'DnsStateCard/error',
  variant: 'error',
  host: .content,
  width: 560,
  height: 250,
  builder: (context, fixtures, controller, update) => DnsStateCard(
    dnsState: .error,
    fixCallback: () => catalogActions.record('Fix DNS'),
  ),
);
