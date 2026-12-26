part of 'metrics_cubit.dart';

abstract class const MetricsState() extends Equatable {
  abstract final Period period;
}

class const MetricsLoading(this.period) extends MetricsState {
  @override
  final Period period;

  @override
  List<Object?> get props => [period];
}

enum MetricsDataSource() {
  server,
  legacy,
}

class const MetricsLoaded({
  required this.period,
  required this.metrics,
  required this.source,
  this.memoryMetrics,
  this.diskMetrics,
}) extends MetricsState {
  @override
  final Period period;

  final ServerMetrics metrics;
  final MemoryMetrics? memoryMetrics;
  final DiskMetrics? diskMetrics;
  final MetricsDataSource source;

  @override
  List<Object?> get props => [
    period,
    metrics,
    memoryMetrics,
    diskMetrics,
    source,
  ];
}

class const MetricsUnsupported(this.period) extends MetricsState {
  @override
  final Period period;

  @override
  List<Object?> get props => [period];
}
