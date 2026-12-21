import 'dart:convert';

import 'package:hive_ce/hive.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/schema/schema.graphql.dart';
import 'package:selfprivacy/logic/models/provider_credential_reference.dart';
import 'package:selfprivacy/logic/models/provider_identity.dart';
import 'package:selfprivacy/utils/credential_masking.dart';
import 'package:uuid/uuid.dart';

part 'backups_credential.g.dart';

// TODO(inex): Make a constant type.
@HiveType(typeId: 4)
class BackupsCredential implements StoredProviderCredential {
  BackupsCredential({
    required this.uuid,
    required this.keyId,
    required this.applicationKey,
    required this.provider,
  });

  factory BackupsCredential.create({
    required final String keyId,
    required final String applicationKey,
    required final BackupsProviderType provider,
  }) => BackupsCredential(
    uuid: const Uuid().v4(),
    keyId: keyId,
    applicationKey: applicationKey,
    provider: provider,
  );

  @override
  @HiveField(3, defaultValue: '')
  final String uuid;

  @HiveField(0)
  final String keyId;

  @HiveField(1)
  final String applicationKey;

  @override
  @HiveField(2, defaultValue: BackupsProviderType.backblaze)
  final BackupsProviderType provider;

  String get encodedApiKey => encodedBackblazeKey(keyId, applicationKey);

  @override
  String get maskedTokenId =>
      keyId.length > 8 ? abbreviateCredentialId(keyId) : '********...';

  @override
  String toString() => 'BackupsCredential';
}

String encodedBackblazeKey(final String? keyId, final String? applicationKey) {
  final String apiKey = '$keyId:$applicationKey';
  final String encodedApiKey = base64.encode(utf8.encode(apiKey));
  return encodedApiKey;
}

@HiveType(typeId: 103)
enum BackupsProviderType implements ProviderIdentity {
  @HiveField(0)
  none,
  @HiveField(1)
  memory,
  @HiveField(2)
  file,
  @HiveField(3)
  backblaze;

  factory BackupsProviderType.fromGraphQL(final Enum$BackupProvider provider) =>
      switch (provider) {
        Enum$BackupProvider.NONE => none,
        Enum$BackupProvider.MEMORY => memory,
        Enum$BackupProvider.FILE => file,
        Enum$BackupProvider.BACKBLAZE => backblaze,
        Enum$BackupProvider.$unknown => none,
      };

  @override
  String get displayName => name;

  Enum$BackupProvider toGraphQL() => switch (this) {
    none => Enum$BackupProvider.NONE,
    memory => Enum$BackupProvider.MEMORY,
    file => Enum$BackupProvider.FILE,
    backblaze => Enum$BackupProvider.BACKBLAZE,
  };
}
