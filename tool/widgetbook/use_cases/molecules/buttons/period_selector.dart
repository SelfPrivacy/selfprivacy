import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/ui/molecules/buttons/period_selector.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../catalog_case.dart';
import '../../../fixtures.dart';

@UseCase(name: 'month', type: PeriodSelector, path: '[Molecules]/buttons')
Widget periodSelectorMonth(BuildContext context) {
  Period period = Period.month;
  return CatalogCase(
    key: const ValueKey('PeriodSelector/month'),
    id: 'PeriodSelector/month',
    variant: 'month',
    host: PreviewHost.content,
    width: 560,
    height: 140,
    builder: (context, fixtures, controller, update) => PeriodSelector(
      period: period,
      onChange: (next) => update(() => period = next),
    ),
  );
}

@UseCase(name: 'day', type: PeriodSelector, path: '[Molecules]/buttons')
Widget periodSelectorDay(BuildContext context) {
  Period period = Period.day;
  return CatalogCase(
    key: const ValueKey('PeriodSelector/day'),
    id: 'PeriodSelector/day',
    variant: 'day',
    host: PreviewHost.content,
    width: 560,
    height: 140,
    builder: (context, fixtures, controller, update) => PeriodSelector(
      period: period,
      onChange: (next) => update(() => period = next),
    ),
  );
}

@UseCase(name: 'hour', type: PeriodSelector, path: '[Molecules]/buttons')
Widget periodSelectorHour(BuildContext context) {
  Period period = Period.hour;
  return CatalogCase(
    key: const ValueKey('PeriodSelector/hour'),
    id: 'PeriodSelector/hour',
    variant: 'hour',
    host: PreviewHost.content,
    width: 560,
    height: 140,
    builder: (context, fixtures, controller, update) => PeriodSelector(
      period: period,
      onChange: (next) => update(() => period = next),
    ),
  );
}
