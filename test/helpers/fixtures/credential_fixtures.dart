import 'package:selfprivacy/logic/models/hive/backups_credential.dart';
import 'package:selfprivacy/logic/models/hive/dns_provider_credential.dart';
import 'package:selfprivacy/logic/models/hive/provider_credentials.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/hive/server_provider_credential.dart';

ServerProviderCredential aServerProviderCredential({
  String uuid = 'server-credential-uuid',
  String token = 'srv-token',
  ServerProviderType provider = ServerProviderType.hetzner,
  String? tokenId,
  List<String> associatedServerUuids = const [],
  List<int> legacyAssociatedServerIds = const [],
}) => ServerProviderCredential(
  uuid: uuid,
  tokenId: tokenId,
  credentials: BearerTokenCredential(token: token),
  provider: provider,
  associatedServerUuids: [...associatedServerUuids],
  legacyAssociatedServerIds: [...legacyAssociatedServerIds],
);

DnsProviderCredential aDnsProviderCredential({
  String uuid = 'dns-credential-uuid',
  String token = 'dns-token',
  DnsProviderType provider = DnsProviderType.cloudflare,
  String? tokenId,
  List<String> associatedDomainNames = const [],
}) => DnsProviderCredential(
  uuid: uuid,
  token: token,
  provider: provider,
  tokenId: tokenId,
  associatedDomainNames: [...associatedDomainNames],
);

BackupsCredential aBackupsCredential({
  String uuid = 'backups-credential-uuid',
  String keyId = 'key-id',
  String applicationKey = 'application-key',
  BackupsProviderType provider = BackupsProviderType.backblaze,
}) => BackupsCredential(
  uuid: uuid,
  keyId: keyId,
  applicationKey: applicationKey,
  provider: provider,
);
