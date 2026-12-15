import 'package:hive_ce/hive.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/schema/schema.graphql.dart';
import 'package:selfprivacy/logic/models/provider_identity.dart';

part 'server_details.g.dart';

@HiveType(typeId: 2)
class ServerHostingDetails {
  ServerHostingDetails({
    required this.ip4,
    required this.providerId,
    required this.createTime,
    required this.volume,
    required this.apiToken,
    required this.provider,
    this.legacyProviderId,
    this.serverLocation,
    this.serverType,
    this.startTime,
    this.apiTokenRotatedAt,
  });

  @HiveField(0)
  final String ip4;

  @HiveField(1)
  final int? legacyProviderId;

  // TODO(inex): Check if it is still needed
  @HiveField(2)
  final DateTime? startTime;

  @HiveField(3)
  final DateTime? createTime;

  // TODO(inex): Check if it is still needed
  @HiveField(4)
  final ServerProviderVolume volume;

  @HiveField(5)
  final String apiToken;

  @HiveField(6, defaultValue: ServerProviderType.hetzner)
  final ServerProviderType provider;

  @HiveField(7)
  final String? serverLocation;

  @HiveField(8)
  final String? serverType;

  @HiveField(9)
  final DateTime? apiTokenRotatedAt;

  @HiveField(10, defaultValue: null)
  final String? providerId;

  ServerHostingDetails copyWith({
    final String? ip4,
    final String? providerId,
    final DateTime? startTime,
    final DateTime? createTime,
    final ServerProviderVolume? volume,
    final ServerProviderType? provider,
    final String? serverLocation,
    final String? serverType,
    final String? apiToken,
    final DateTime? apiTokenRotatedAt,
  }) => ServerHostingDetails(
    startTime: startTime ?? this.startTime,
    serverLocation: serverLocation ?? this.serverLocation,
    serverType: serverType ?? this.serverType,
    apiToken: apiToken ?? this.apiToken,
    apiTokenRotatedAt: apiTokenRotatedAt ?? this.apiTokenRotatedAt,
    createTime: createTime ?? this.createTime,
    providerId: providerId ?? this.providerId,
    legacyProviderId: legacyProviderId,
    ip4: ip4 ?? this.ip4,
    volume: volume ?? this.volume,
    provider: provider ?? this.provider,
  );

  @override
  String toString() => providerId ?? '';
}

@HiveType(typeId: 5)
class ServerProviderVolume {
  ServerProviderVolume({
    required this.id,
    required this.name,
    required this.sizeByte,
    required this.serverId,
    required this.linuxDevice,
    this.legacyId,
    this.legacyServerId,
    this.legacyUuid,
    this.location,
  });

  @HiveField(1)
  int? legacyId;
  @HiveField(2)
  String name;
  @HiveField(3, defaultValue: 10737418240) // 10 Gb
  int sizeByte;
  @HiveField(4, defaultValue: null)
  int? legacyServerId;
  @HiveField(5, defaultValue: null)
  String? linuxDevice;
  @HiveField(6, defaultValue: null)
  String? legacyUuid;
  @HiveField(7, defaultValue: null)
  String? location;
  @HiveField(8, defaultValue: null)
  String? serverId;
  @HiveField(9, defaultValue: null)
  String? id;
}

@HiveType(typeId: 101)
enum ServerProviderType implements ProviderIdentity {
  @HiveField(0)
  unknown,
  @HiveField(1)
  hetzner,
  @HiveField(2)
  digitalOcean;

  factory ServerProviderType.fromGraphQL(final Enum$ServerProvider provider) {
    switch (provider) {
      case Enum$ServerProvider.HETZNER:
        return hetzner;
      case Enum$ServerProvider.DIGITALOCEAN:
        return digitalOcean;
      case Enum$ServerProvider.OTHER:
      case Enum$ServerProvider.$unknown:
        return unknown;
    }
  }

  @override
  String get displayName => switch (this) {
    digitalOcean => 'Digital Ocean',
    hetzner => 'Hetzner Cloud',
    unknown => 'Unknown',
  };

  String get supportArticle => switch (this) {
    digitalOcean => 'how_digital_ocean',
    hetzner => 'how_hetzner',
    unknown => '',
  };
}

extension ServerProviderTypeIsSpecified on ServerProviderType? {
  bool get isSpecified => this != null && this != ServerProviderType.unknown;
}
