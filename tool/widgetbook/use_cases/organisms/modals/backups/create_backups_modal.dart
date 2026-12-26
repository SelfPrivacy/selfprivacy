import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/ui/organisms/modals/backups/create_backups_modal.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../../catalog_case.dart';
import '../../../../fixtures.dart';

import '../../../../preparation.dart';

@UseCase(
  name: 'Selected',
  type: CreateBackupsModal,
  path: '[Organisms]/modals/backups',
)
Widget createBackupsModalSelected(BuildContext context) => CatalogCase(
  key: const ValueKey('CreateBackupsModal/Selected'),
  id: 'CreateBackupsModal/Selected',
  variant: 'Selected',
  host: PreviewHost.sheet,
  width: 560,
  height: 650,
  builder: (context, fixtures, controller, update) => CreateBackupsModal(
    services: [demoService()],
    scrollController: controller,
  ),
);

@UseCase(
  name: 'Empty',
  type: CreateBackupsModal,
  path: '[Organisms]/modals/backups',
)
Widget createBackupsModalEmpty(BuildContext context) => CatalogCase(
  key: const ValueKey('CreateBackupsModal/Empty'),
  id: 'CreateBackupsModal/Empty',
  variant: 'Empty',
  host: PreviewHost.sheet,
  width: 560,
  height: 650,
  builder: (context, fixtures, controller, update) =>
      CreateBackupsModal(services: const [], scrollController: controller),
);

@UseCase(
  name: 'Busy',
  type: CreateBackupsModal,
  path: '[Organisms]/modals/backups',
)
Widget createBackupsModalBusy(BuildContext context) => CatalogCase(
  key: const ValueKey('CreateBackupsModal/Busy'),
  id: 'CreateBackupsModal/Busy',
  variant: 'Busy',
  host: PreviewHost.sheet,
  width: 560,
  height: 650,
  builder: (context, fixtures, controller, update) => CreateBackupsModal(
    services: [demoService()],
    scrollController: controller,
  ),
);

@UseCase(
  name: 'Unselected',
  type: CreateBackupsModal,
  path: '[Organisms]/modals/backups',
)
Widget createBackupsModalUnselected(BuildContext context) => CatalogCase(
  key: const ValueKey('CreateBackupsModal/Unselected'),
  id: 'CreateBackupsModal/Unselected',
  variant: 'Unselected',
  prepare: PreviewAction.deselectBackups,
  host: PreviewHost.sheet,
  width: 560,
  height: 650,
  builder: (context, fixtures, controller, update) => CreateBackupsModal(
    services: [demoService()],
    scrollController: controller,
  ),
);
