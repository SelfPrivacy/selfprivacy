import 'package:selfprivacy/logic/models/hive/server_details.dart';

enum ProvisioningStage() {
  discoverServers,
  createVolume,
  createServer,
  attachVolume,
  awaitIpv4,
  setReverseDns,
}

enum ProvisioningFailureKind() {
  unavailable,
  rejected,
  unreadable,
  indeterminate,
  nameConflict,
  actionFailed,
}

enum ProvisionedResourceKind() {
  server,
  volume,
}

final class ProvisionedResource({
  required this.provider,
  required this.kind,
  required String? id,
}) {
  this : id = id == null || id.trim().isEmpty ? null : id;

  final ServerProviderType provider;
  final ProvisionedResourceKind kind;
  final String? id;
}

sealed class ProvisioningResult({
  required List<ProvisionedResource> resources,
}) {
  this : resources = List.unmodifiable(resources);

  final List<ProvisionedResource> resources;
}

final class ProvisioningCompleted({
  required this.details,
  required super.resources,
}) extends ProvisioningResult {
  final ServerHostingDetails details;
}

final class ProvisioningFailed({
  required this.stage,
  required this.kind,
  required super.resources,
  this.code,
}) extends ProvisioningResult {
  final ProvisioningStage stage;
  final ProvisioningFailureKind kind;
  final int? code;
}
