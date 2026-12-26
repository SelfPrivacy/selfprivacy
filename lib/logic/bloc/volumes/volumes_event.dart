part of 'volumes_bloc.dart';

sealed class const VolumesEvent() extends Equatable;

class const _VolumesObserved(this.observation) extends VolumesEvent {
  final CachedValue<List<ServerDiskVolume>>? observation;
  @override
  List<Object?> get props => [observation];
}

class const _LoadProviderVolumes() extends VolumesEvent {
  @override
  List<Object> get props => [];
}

class const VolumeResize(this.volume, this.newSize) extends VolumesEvent {
  final DiskVolume volume;
  final DiskSize newSize;
  @override
  List<Object?> get props => [volume, newSize];
}
