import 'package:selfprivacy/logic/models/hive/dns_provider_credential.dart';
import 'package:selfprivacy/logic/models/hive/server.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/hive/server_provider_credential.dart';

ServerProviderCredential? hostingCredentialFor(
  final Server server,
  final Iterable<ServerProviderCredential> credentials,
) {
  final details = server.hostingDetails;
  if (!details.provider.isSpecified) {
    return null;
  }
  final legacyId =
      details.legacyProviderId ??
      (details.provider == ServerProviderType.hetzner
          ? int.tryParse(details.providerId ?? '')
          : null);
  final providerKeys = credentials.where(
    (final key) => key.provider == details.provider,
  );
  final linked = providerKeys.where(
    (final key) => key.associatedServerUuids.contains(server.uuid),
  );
  final candidates = linked.isNotEmpty || legacyId == null
      ? linked
      : providerKeys.where(
          (final key) =>
              key.associatedServerUuids.isEmpty &&
              key.legacyAssociatedServerIds.contains(legacyId),
        );
  final credential = candidates.singleOrNull;
  return (credential?.bearerToken?.trim().isNotEmpty ?? false)
      ? credential
      : null;
}

List<String> hostingServerUuids(
  final ServerProviderCredential credential,
  final List<Server> servers,
  final List<ServerProviderCredential> credentials,
) {
  if (credential.associatedServerUuids.isNotEmpty ||
      credential.legacyAssociatedServerIds.isEmpty) {
    return credential.associatedServerUuids;
  }
  return [
    for (final server in servers)
      if (identical(hostingCredentialFor(server, credentials), credential))
        server.uuid,
  ];
}

DnsProviderCredential? dnsCredentialFor(
  final Server server,
  final Iterable<DnsProviderCredential> credentials,
) {
  final domain = server.domain;
  if (!domain.provider.isSpecified) {
    return null;
  }
  final credential = credentials
      .where(
        (final key) =>
            key.provider == domain.provider &&
            key.associatedDomainNames.contains(domain.domainName),
      )
      .singleOrNull;
  if (credential == null ||
      credential.token.trim().isEmpty ||
      (domain.provider.requiredCredentials.requiresTokenId &&
          (credential.tokenId?.trim().isEmpty ?? true))) {
    return null;
  }
  return credential;
}
