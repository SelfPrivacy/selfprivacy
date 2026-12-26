import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/ui/molecules/charts/memory_chart.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../catalog_case.dart';
import '../../../fixtures.dart';

@UseCase(name: 'Data', type: MemoryChart, path: '[Molecules]/charts')
Widget memoryChartData(BuildContext context) => CatalogCase(
  key: const ValueKey('MemoryChart/Data'),
  id: 'MemoryChart/Data',
  variant: 'Data',
  host: .content,
  width: 640,
  height: 330,
  builder: (context, fixtures, controller, update) => SizedBox(
    height: 240,
    child: MemoryChart(
      data: [demoSeries(flat: false)],
      period: .hour,
      start: referenceTime,
    ),
  ),
);

@UseCase(name: 'Flat', type: MemoryChart, path: '[Molecules]/charts')
Widget memoryChartFlat(BuildContext context) => CatalogCase(
  key: const ValueKey('MemoryChart/Flat'),
  id: 'MemoryChart/Flat',
  variant: 'Flat',
  host: .content,
  width: 640,
  height: 330,
  builder: (context, fixtures, controller, update) => SizedBox(
    height: 240,
    child: MemoryChart(
      data: [demoSeries(flat: true)],
      period: .hour,
      start: referenceTime,
    ),
  ),
);
