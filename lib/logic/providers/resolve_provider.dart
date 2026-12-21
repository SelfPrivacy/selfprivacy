import 'package:selfprivacy/logic/api_maps/rest_maps/rest_api_map.dart';
import 'package:selfprivacy/logic/get_it/resources_model.dart';
import 'package:selfprivacy/logic/models/hive/provider_credentials.dart';
import 'package:selfprivacy/logic/providers/dns_providers/dns_provider.dart';
import 'package:selfprivacy/logic/providers/dns_providers/dns_provider_factory.dart';
import 'package:selfprivacy/logic/providers/provider_settings.dart';
import 'package:selfprivacy/logic/providers/resolve_provider_credentials.dart';
import 'package:selfprivacy/logic/providers/server_providers/server_provider.dart';
import 'package:selfprivacy/logic/providers/server_providers/server_provider_factory.dart';

ServerProvider? resolveServerProvider(
  final ResourcesModel resources,
  final String serverUuid, {
  final RestApiClientFactory? clientFactory,
}) {
  final server = resources.servers
      .where((final server) => server.uuid == serverUuid)
      .firstOrNull;
  if (server == null) {
    return null;
  }
  final credential = hostingCredentialFor(
    server,
    resources.serverProviderCredentials,
  );
  if (credential == null) {
    return null;
  }
  return ServerProviderFactory.createServerProviderInterface(
    ServerProviderSettings(
      provider: credential.provider,
      credentials:
          credential.credentials ??
          BearerTokenCredential(token: credential.bearerToken!),
    ),
    clientFactory: clientFactory,
  );
}

DnsProvider? resolveDnsProvider(
  final ResourcesModel resources,
  final String serverUuid, {
  final RestApiClientFactory? clientFactory,
}) {
  final server = resources.servers
      .where((final server) => server.uuid == serverUuid)
      .firstOrNull;
  if (server == null) {
    return null;
  }
  final credential = dnsCredentialFor(server, resources.dnsProviderCredentials);
  if (credential == null) {
    return null;
  }
  return DnsProviderFactory.createDnsProviderInterface(
    DnsProviderSettings(
      provider: credential.provider,
      token: credential.token,
      tokenId: credential.tokenId,
      url: credential.url,
      tenant: credential.tenant,
      secondaryToken: credential.secondaryToken,
      isAuthorized: true,
    ),
    clientFactory: clientFactory,
  );
}
