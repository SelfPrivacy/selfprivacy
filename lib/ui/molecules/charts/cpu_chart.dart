import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/ui/molecules/charts/generic_chart.dart';

class CpuChart extends GenericLineChart {
  const CpuChart({
    required super.data,
    required super.period,
    required super.start,
    super.key,
  });

  @override
  String screenReaderDescription(final BuildContext context) {
    final lastData = data.first.last;
    final lastValue = lastData.value;

    final averageUsage =
        data.first
            .map((final e) => e.value)
            .reduce((final a, final b) => a + b) /
        data.first.length;
    final maxUsage = data.first
        .map((final e) => e.value)
        .reduce((final a, final b) => a > b ? a : b);
    final maxUsageTime = data.first
        .firstWhere((final e) => e.value == maxUsage)
        .time;

    final label = context.tr(
      'resource_chart.cpu_chart_screen_reader_explanation',
      namedArgs: {
        'period': context.tr('resource_chart.${period.name}'),
        'lastValue': lastValue.toStringAsFixed(1),
        'averageUsage': averageUsage.toStringAsFixed(1),
        'maxUsage': maxUsage.toStringAsFixed(1),
        'maxUsageTime': DateFormat(
          'HH:mm dd MMMM',
          context.locale.languageCode,
        ).format(maxUsageTime),
      },
    );

    return label;
  }
}
