part of 'devices_bloc.dart';

sealed class DevicesState({
  required List<ApiToken> devices,
  this.hasError = false,
  this.isRefreshing = false,
  this.pendingDeviceName,
}) extends Equatable {
  this : devices = List.unmodifiable(devices);

  final List<ApiToken> devices;

  final bool hasError;
  final bool isRefreshing;
  final String? pendingDeviceName;
  bool get isLoaded => this is DevicesLoaded || this is DevicesDeleting;

  ApiToken? get thisDevice =>
      devices.firstWhereOrNull((device) => device.isCaller);

  List<ApiToken> get otherDevices =>
      List.unmodifiable(devices.where((device) => !device.isCaller));

  @override
  List<Object?> get props => [
    devices,
    hasError,
    isRefreshing,
    pendingDeviceName,
  ];
}

class DevicesInitial() extends DevicesState {
  this : super(devices: const []);
}

class DevicesLoaded({
  required super.devices,
  super.hasError,
  super.isRefreshing,
}) extends DevicesState;

class DevicesError() extends DevicesState {
  this : super(devices: const [], hasError: true);
}

class DevicesDeleting({
  required super.devices,
  required super.pendingDeviceName,
  super.hasError,
}) extends DevicesState;
