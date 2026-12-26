import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/ui/molecules/cards/server_text_details_card.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../catalog_case.dart';

@UseCase(name: 'Loaded', type: ServerTextDetailsCard, path: '[Molecules]/cards')
Widget serverTextDetailsCardLoaded(BuildContext context) => CatalogCase(
  key: const ValueKey('ServerTextDetailsCard/Loaded'),
  id: 'ServerTextDetailsCard/Loaded',
  variant: 'Loaded',
  host: PreviewHost.content,
  width: 560,
  height: 850,
  builder: (context, fixtures, controller, update) =>
      const ServerTextDetailsCard(),
);

@UseCase(
  name: 'Loading',
  type: ServerTextDetailsCard,
  path: '[Molecules]/cards',
)
Widget serverTextDetailsCardLoading(BuildContext context) => CatalogCase(
  key: const ValueKey('ServerTextDetailsCard/Loading'),
  id: 'ServerTextDetailsCard/Loading',
  variant: 'Loading',
  host: PreviewHost.content,
  width: 560,
  height: 850,
  builder: (context, fixtures, controller, update) =>
      const ServerTextDetailsCard(),
);

@UseCase(
  name: 'Not ready',
  type: ServerTextDetailsCard,
  path: '[Molecules]/cards',
)
Widget serverTextDetailsCardNotReady(BuildContext context) => CatalogCase(
  key: const ValueKey('ServerTextDetailsCard/Not ready'),
  id: 'ServerTextDetailsCard/Not ready',
  variant: 'Not ready',
  host: PreviewHost.content,
  width: 560,
  height: 850,
  builder: (context, fixtures, controller, update) =>
      const ServerTextDetailsCard(),
);

@UseCase(name: 'Error', type: ServerTextDetailsCard, path: '[Molecules]/cards')
Widget serverTextDetailsCardError(BuildContext context) => CatalogCase(
  key: const ValueKey('ServerTextDetailsCard/Error'),
  id: 'ServerTextDetailsCard/Error',
  variant: 'Error',
  host: PreviewHost.content,
  width: 560,
  height: 850,
  builder: (context, fixtures, controller, update) =>
      const ServerTextDetailsCard(),
);

@UseCase(
  name: 'Settings unsupported',
  type: ServerTextDetailsCard,
  path: '[Molecules]/cards',
)
Widget serverTextDetailsCardSettingsUnsupported(BuildContext context) =>
    CatalogCase(
      key: const ValueKey('ServerTextDetailsCard/Settings unsupported'),
      id: 'ServerTextDetailsCard/Settings unsupported',
      variant: 'Settings unsupported',
      host: PreviewHost.content,
      width: 560,
      height: 850,
      builder: (context, fixtures, controller, update) =>
          const ServerTextDetailsCard(),
    );
