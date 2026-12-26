part of 'server_metadata_bloc.dart';

sealed class ServerMetadataState({
  List<ServerMetadataEntity> metadata = const [],
}) extends Equatable {
  this : metadata = List.unmodifiable(metadata);

  final List<ServerMetadataEntity> metadata;

  @override
  List<Object?> get props => [metadata];
}

final class ServerMetadataLoading({super.metadata}) extends ServerMetadataState;

final class ServerMetadataLoaded({required super.metadata})
    extends ServerMetadataState;

final class ServerMetadataFailed({super.metadata}) extends ServerMetadataState;

final class ServerMetadataDetached() extends ServerMetadataState;
