import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/ui/molecules/cards/services_page_card.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../catalog_case.dart';
import '../../../fixtures.dart';

@UseCase(name: 'failed', type: ServicesPageCard, path: '[Molecules]/cards')
Widget servicesPageCardFailed(BuildContext context) => CatalogCase(
  key: const ValueKey('ServicesPageCard/failed'),
  id: 'ServicesPageCard/failed',
  variant: 'failed',
  host: .content,
  width: 560,
  height: 330,
  builder: (context, fixtures, controller, update) => ServicesPageCard(
    service: demoService(
      status: .failed,
      system: false,
      noIcon: false,
      id: 'nextcloud',
    ),
  ),
);

@UseCase(name: 'reloading', type: ServicesPageCard, path: '[Molecules]/cards')
Widget servicesPageCardReloading(BuildContext context) => CatalogCase(
  key: const ValueKey('ServicesPageCard/reloading'),
  id: 'ServicesPageCard/reloading',
  variant: 'reloading',
  host: .content,
  width: 560,
  height: 330,
  builder: (context, fixtures, controller, update) => ServicesPageCard(
    service: demoService(
      status: .reloading,
      system: false,
      noIcon: false,
      id: 'nextcloud',
    ),
  ),
);

@UseCase(name: 'activating', type: ServicesPageCard, path: '[Molecules]/cards')
Widget servicesPageCardActivating(BuildContext context) => CatalogCase(
  key: const ValueKey('ServicesPageCard/activating'),
  id: 'ServicesPageCard/activating',
  variant: 'activating',
  host: .content,
  width: 560,
  height: 330,
  builder: (context, fixtures, controller, update) => ServicesPageCard(
    service: demoService(
      status: .activating,
      system: false,
      noIcon: false,
      id: 'nextcloud',
    ),
  ),
);

@UseCase(name: 'active', type: ServicesPageCard, path: '[Molecules]/cards')
Widget servicesPageCardActive(BuildContext context) => CatalogCase(
  key: const ValueKey('ServicesPageCard/active'),
  id: 'ServicesPageCard/active',
  variant: 'active',
  host: .content,
  width: 560,
  height: 330,
  builder: (context, fixtures, controller, update) => ServicesPageCard(
    service: demoService(
      status: .active,
      system: false,
      noIcon: false,
      id: 'nextcloud',
    ),
  ),
);

@UseCase(
  name: 'deactivating',
  type: ServicesPageCard,
  path: '[Molecules]/cards',
)
Widget servicesPageCardDeactivating(BuildContext context) => CatalogCase(
  key: const ValueKey('ServicesPageCard/deactivating'),
  id: 'ServicesPageCard/deactivating',
  variant: 'deactivating',
  host: .content,
  width: 560,
  height: 330,
  builder: (context, fixtures, controller, update) => ServicesPageCard(
    service: demoService(
      status: .deactivating,
      system: false,
      noIcon: false,
      id: 'nextcloud',
    ),
  ),
);

@UseCase(name: 'inactive', type: ServicesPageCard, path: '[Molecules]/cards')
Widget servicesPageCardInactive(BuildContext context) => CatalogCase(
  key: const ValueKey('ServicesPageCard/inactive'),
  id: 'ServicesPageCard/inactive',
  variant: 'inactive',
  host: .content,
  width: 560,
  height: 330,
  builder: (context, fixtures, controller, update) => ServicesPageCard(
    service: demoService(
      status: .inactive,
      system: false,
      noIcon: false,
      id: 'nextcloud',
    ),
  ),
);

@UseCase(name: 'off', type: ServicesPageCard, path: '[Molecules]/cards')
Widget servicesPageCardOff(BuildContext context) => CatalogCase(
  key: const ValueKey('ServicesPageCard/off'),
  id: 'ServicesPageCard/off',
  variant: 'off',
  host: .content,
  width: 560,
  height: 330,
  builder: (context, fixtures, controller, update) => ServicesPageCard(
    service: demoService(
      status: .off,
      system: false,
      noIcon: false,
      id: 'nextcloud',
    ),
  ),
);

@UseCase(
  name: 'System service',
  type: ServicesPageCard,
  path: '[Molecules]/cards',
)
Widget servicesPageCardSystemService(BuildContext context) => CatalogCase(
  key: const ValueKey('ServicesPageCard/System service'),
  id: 'ServicesPageCard/System service',
  variant: 'System service',
  host: .content,
  width: 560,
  height: 330,
  builder: (context, fixtures, controller, update) => ServicesPageCard(
    service: demoService(
      status: .active,
      system: true,
      noIcon: false,
      id: 'nextcloud',
    ),
  ),
);

@UseCase(name: 'No icon', type: ServicesPageCard, path: '[Molecules]/cards')
Widget servicesPageCardNoIcon(BuildContext context) => CatalogCase(
  key: const ValueKey('ServicesPageCard/No icon'),
  id: 'ServicesPageCard/No icon',
  variant: 'No icon',
  host: .content,
  width: 560,
  height: 330,
  builder: (context, fixtures, controller, update) => ServicesPageCard(
    service: demoService(
      status: .active,
      system: false,
      noIcon: true,
      id: 'nextcloud',
    ),
  ),
);

@UseCase(name: 'Mail', type: ServicesPageCard, path: '[Molecules]/cards')
Widget servicesPageCardMail(BuildContext context) => CatalogCase(
  key: const ValueKey('ServicesPageCard/Mail'),
  id: 'ServicesPageCard/Mail',
  variant: 'Mail',
  host: .content,
  width: 560,
  height: 330,
  builder: (context, fixtures, controller, update) => ServicesPageCard(
    service: demoService(
      status: .active,
      system: false,
      noIcon: false,
      id: 'simple-nixos-mailserver',
    ),
  ),
);

@UseCase(
  name: 'Not configured',
  type: ServicesPageCard,
  path: '[Molecules]/cards',
)
Widget servicesPageCardNotConfigured(BuildContext context) => CatalogCase(
  key: const ValueKey('ServicesPageCard/Not configured'),
  id: 'ServicesPageCard/Not configured',
  variant: 'Not configured',
  host: .content,
  width: 560,
  height: 330,
  builder: (context, fixtures, controller, update) => ServicesPageCard(
    service: demoService(
      status: .active,
      system: false,
      noIcon: false,
      id: 'nextcloud',
    ),
  ),
);
