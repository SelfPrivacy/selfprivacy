import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/ui/atoms/chart_elements/colored_circle.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../catalog_case.dart';

@UseCase(name: 'Primary', type: ColoredCircle, path: '[Atoms]/chart_elements')
Widget coloredCirclePrimary(BuildContext context) => CatalogCase(
  key: const ValueKey('ColoredCircle/Primary'),
  id: 'ColoredCircle/Primary',
  variant: 'Primary',
  host: PreviewHost.content,
  width: 560,
  height: 100,
  builder: (context, fixtures, controller, update) =>
      ColoredCircle(color: Theme.of(context).colorScheme.primary),
);

@UseCase(name: 'Error', type: ColoredCircle, path: '[Atoms]/chart_elements')
Widget coloredCircleError(BuildContext context) => CatalogCase(
  key: const ValueKey('ColoredCircle/Error'),
  id: 'ColoredCircle/Error',
  variant: 'Error',
  host: PreviewHost.content,
  width: 560,
  height: 100,
  builder: (context, fixtures, controller, update) =>
      ColoredCircle(color: Theme.of(context).colorScheme.error),
);
