import 'package:selfprivacy/logic/models/telemetry_settings.dart';

TelemetrySettings aTelemetrySettings({
  bool enable = false,
  String? endpoint = 'https://collector.example.org:4317',
  bool logs = true,
  bool metrics = true,
  List<String> headerNames = const ['authorization', 'obsolete'],
  bool memoryTracingEnabled = false,
}) => TelemetrySettings(
  enable: enable,
  endpoint: endpoint,
  uploadSystemLogs: logs,
  uploadSystemMetrics: metrics,
  headerNames: headerNames,
  memoryTracingEnabled: memoryTracingEnabled,
);

TelemetryUpdate aTelemetryUpdate({
  bool enable = true,
  String? endpoint = 'https://collector.example.org:4317',
  bool logs = false,
  bool metrics = true,
  Map<String, String?> headers = const {
    'authorization': 'input-secret',
    'obsolete': null,
  },
}) => TelemetryUpdate(
  enable: enable,
  endpoint: endpoint,
  uploadSystemLogs: logs,
  uploadSystemMetrics: metrics,
  headers: headers,
);
