import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/ui/molecules/cards/status_card.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../catalog_case.dart';

@UseCase(name: 'Stale', type: StatusCard, path: '[Molecules]/cards')
Widget statusStale(BuildContext context) => _example('Stale');

@UseCase(name: 'Applying', type: StatusCard, path: '[Molecules]/cards')
Widget statusApplying(BuildContext context) => _example('Applying');

@UseCase(name: 'Error', type: StatusCard, path: '[Molecules]/cards')
Widget statusError(BuildContext context) => _example('Error');

@UseCase(name: 'Retrying', type: StatusCard, path: '[Molecules]/cards')
Widget statusRetrying(BuildContext context) => _example('Retrying');

CatalogCase _example(String variant) => CatalogCase(
  id: 'StatusCard/$variant',
  variant: variant,
  width: 360,
  builder: (context, fixtures, controller, update) => switch (variant) {
    'Applying' => StatusCard(
      icon: Icons.pending_actions_outlined,
      message: context.tr('data_status.applying'),
      onTap: () => catalogActions.record('Show operation'),
      isNavigation: true,
    ),
    'Error' || 'Retrying' => StatusCard.loadError(
      context: context,
      title: context.tr('data_status.load_error'),
      onRetry: () => catalogActions.record('Refresh'),
      retrying: variant == 'Retrying',
    ),
    _ => StatusCard.stale(
      context: context,
      onRefresh: () => catalogActions.record('Refresh'),
    ),
  },
);
