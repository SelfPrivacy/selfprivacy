import 'package:selfprivacy/logic/models/disk_size.dart';
import 'package:selfprivacy/logic/models/hive/server.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/provisioning_request.dart';

import 'credential_fixtures.dart';

ProvisioningRequest aProvisioningRequest() => ProvisioningRequest(
  dnsApiCredential: aDnsProviderCredential(),
  serverDomain: aServerDomain(),
  serverTypeId: 'cpx22',
  serverApiToken: 'installation-token',
  storageSize: DiskSize.fromGibibyte(10),
  customSshKey: null,
  location: 'fsn1',
);

ServerProviderVolume aServerProviderVolume({
  String? id = '1',
  int? legacyId,
  String? legacyUuid,
  String name = '',
  int sizeByte = 0,
  String serverId = '1',
  String linuxDevice = '',
}) => ServerProviderVolume(
  id: id,
  legacyId: legacyId,
  legacyUuid: legacyUuid,
  name: name,
  sizeByte: sizeByte,
  serverId: serverId,
  linuxDevice: linuxDevice,
);

ServerHostingDetails aServerHostingDetails({
  String? providerId = '1',
  String ip4 = '203.0.113.10',
  String apiToken = 'api-token',
  ServerProviderType provider = ServerProviderType.hetzner,
  DateTime? createTime,
  DateTime? startTime,
  DateTime? apiTokenRotatedAt,
  ServerProviderVolume? volume,
}) => ServerHostingDetails(
  providerId: providerId,
  ip4: ip4,
  apiToken: apiToken,
  provider: provider,
  createTime: createTime,
  startTime: startTime,
  apiTokenRotatedAt: apiTokenRotatedAt,
  volume: volume ?? aServerProviderVolume(serverId: providerId ?? ''),
);

ServerDomain aServerDomain({
  String domainName = 'example.org',
  DnsProviderType provider = DnsProviderType.cloudflare,
}) => ServerDomain(domainName: domainName, provider: provider);

Server aServer({
  String uuid = 'server-uuid',
  ServerHostingDetails? hostingDetails,
  ServerDomain? domain,
}) => Server(
  uuid: uuid,
  hostingDetails: hostingDetails ?? aServerHostingDetails(),
  domain: domain ?? aServerDomain(),
);
