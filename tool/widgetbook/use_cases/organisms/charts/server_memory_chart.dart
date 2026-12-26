import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/ui/organisms/charts/server_charts.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../catalog_case.dart';
import '../../../fixtures.dart';

@UseCase(name: 'Data', type: ServerMemoryChart, path: '[Organisms]/charts')
Widget serverMemoryChartData(BuildContext context) => CatalogCase(
  key: const ValueKey('ServerMemoryChart/Data'),
  id: 'ServerMemoryChart/Data',
  variant: 'Data',
  host: PreviewHost.content,
  width: 640,
  height: 300,
  builder: (context, fixtures, controller, update) =>
      ServerMemoryChart(state: demoMetrics()),
);

@UseCase(name: 'No data', type: ServerMemoryChart, path: '[Organisms]/charts')
Widget serverMemoryChartNoData(BuildContext context) => CatalogCase(
  key: const ValueKey('ServerMemoryChart/No data'),
  id: 'ServerMemoryChart/No data',
  variant: 'No data',
  host: PreviewHost.content,
  width: 640,
  height: 300,
  builder: (context, fixtures, controller, update) =>
      const ServerMemoryChart(state: null),
);
