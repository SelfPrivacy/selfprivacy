part of 'server_metadata_bloc.dart';

sealed class const ServerMetadataEvent();

class const ServerMetadataRequested() extends ServerMetadataEvent;

class const _MetadataDetached() extends ServerMetadataEvent;
