part of 'volumes_bloc.dart';

sealed class VolumesState extends Equatable {
  VolumesState({
    required this.diskStatus,
    required serverVolumesHashCode,
    List<ServerProviderVolume> providerVolumes = const [],
  }) : providerVolumes = List.unmodifiable(providerVolumes),
       _serverVolumesHashCode = serverVolumesHashCode;

  final DiskStatus diskStatus;

  final List<ServerProviderVolume> providerVolumes;
  List<DiskVolume> get volumes => diskStatus.diskVolumes;
  final int? _serverVolumesHashCode;

  DiskVolume getVolume(String volumeName) => volumes.firstWhere(
    (volume) => volume.name == volumeName,
    orElse: DiskVolume.new,
  );

  String? get location => volumes
      .firstWhereOrNull((volume) => volume.isResizable)
      ?.providerVolume
      ?.location;

  bool get isProviderVolumesLoaded => providerVolumes.isNotEmpty;

  VolumesState copyWith({
    required int? serverVolumesHashCode,
    DiskStatus? diskStatus,
    List<ServerProviderVolume>? providerVolumes,
  });
}

class VolumesInitial extends VolumesState {
  VolumesInitial()
    : super(diskStatus: DiskStatus(), serverVolumesHashCode: null);

  @override
  List<Object?> get props => [providerVolumes, _serverVolumesHashCode];

  @override
  VolumesInitial copyWith({
    required int? serverVolumesHashCode,
    DiskStatus? diskStatus,
    List<ServerProviderVolume>? providerVolumes,
  }) => VolumesInitial();
}

class VolumesUnavailable extends VolumesState {
  VolumesUnavailable({required this.isUnsupported, super.providerVolumes})
    : super(diskStatus: DiskStatus(), serverVolumesHashCode: null);

  final bool isUnsupported;

  @override
  List<Object?> get props => [isUnsupported, providerVolumes];

  @override
  VolumesUnavailable copyWith({
    required int? serverVolumesHashCode,
    DiskStatus? diskStatus,
    List<ServerProviderVolume>? providerVolumes,
  }) => VolumesUnavailable(
    isUnsupported: isUnsupported,
    providerVolumes: providerVolumes ?? this.providerVolumes,
  );
}

class VolumesLoading extends VolumesState {
  VolumesLoading({
    super.serverVolumesHashCode,
    DiskStatus? diskStatus,
    List<ServerProviderVolume>? providerVolumes,
  }) : super(
         diskStatus: diskStatus ?? DiskStatus(),
         providerVolumes: providerVolumes ?? const [],
       );

  @override
  List<Object?> get props => [providerVolumes, _serverVolumesHashCode];

  @override
  VolumesLoading copyWith({
    required int? serverVolumesHashCode,
    DiskStatus? diskStatus,
    List<ServerProviderVolume>? providerVolumes,
  }) => VolumesLoading(
    diskStatus: diskStatus ?? this.diskStatus,
    providerVolumes: providerVolumes ?? this.providerVolumes,
    serverVolumesHashCode: serverVolumesHashCode ?? _serverVolumesHashCode!,
  );
}

class VolumesLoaded extends VolumesState {
  VolumesLoaded({
    required super.serverVolumesHashCode,
    required super.diskStatus,
    List<ServerProviderVolume>? providerVolumes,
  }) : super(providerVolumes: providerVolumes ?? const []);

  @override
  List<Object?> get props => [providerVolumes, _serverVolumesHashCode];

  @override
  VolumesLoaded copyWith({
    DiskStatus? diskStatus,
    List<ServerProviderVolume>? providerVolumes,
    int? serverVolumesHashCode,
  }) => VolumesLoaded(
    diskStatus: diskStatus ?? this.diskStatus,
    providerVolumes: providerVolumes ?? this.providerVolumes,
    serverVolumesHashCode: serverVolumesHashCode ?? _serverVolumesHashCode!,
  );
}

class VolumesResizing extends VolumesState {
  VolumesResizing({
    required super.serverVolumesHashCode,
    required super.diskStatus,
    List<ServerProviderVolume>? providerVolumes,
  }) : super(providerVolumes: providerVolumes ?? const []);

  @override
  List<Object?> get props => [providerVolumes, _serverVolumesHashCode];

  @override
  VolumesResizing copyWith({
    DiskStatus? diskStatus,
    List<ServerProviderVolume>? providerVolumes,
    int? serverVolumesHashCode,
  }) => VolumesResizing(
    diskStatus: diskStatus ?? this.diskStatus,
    providerVolumes: providerVolumes ?? this.providerVolumes,
    serverVolumesHashCode: serverVolumesHashCode ?? _serverVolumesHashCode!,
  );
}
