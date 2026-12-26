import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/ui/organisms/charts/server_charts.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../catalog_case.dart';
import '../../../fixtures.dart';

@UseCase(name: 'Data', type: ServerCpuChart, path: '[Organisms]/charts')
Widget serverCpuChartData(BuildContext context) => CatalogCase(
  key: const ValueKey('ServerCpuChart/Data'),
  id: 'ServerCpuChart/Data',
  variant: 'Data',
  host: PreviewHost.content,
  width: 640,
  height: 300,
  builder: (context, fixtures, controller, update) =>
      ServerCpuChart(state: demoMetrics()),
);

@UseCase(name: 'No data', type: ServerCpuChart, path: '[Organisms]/charts')
Widget serverCpuChartNoData(BuildContext context) => CatalogCase(
  key: const ValueKey('ServerCpuChart/No data'),
  id: 'ServerCpuChart/No data',
  variant: 'No data',
  host: PreviewHost.content,
  width: 640,
  height: 300,
  builder: (context, fixtures, controller, update) =>
      const ServerCpuChart(state: null),
);
