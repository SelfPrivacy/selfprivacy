part of 'devices_bloc.dart';

sealed class const DevicesEvent() extends Equatable;

class const RotateDeviceToken() extends DevicesEvent {
  @override
  List<Object> get props => [];
}

class const _DevicesObserved(this.observation) extends DevicesEvent {
  final CachedValue<List<ApiToken>>? observation;

  @override
  List<Object?> get props => [observation];
}

class const DeleteDevice(this.device) extends DevicesEvent {
  final ApiToken device;

  @override
  List<Object?> get props => [device];
}
