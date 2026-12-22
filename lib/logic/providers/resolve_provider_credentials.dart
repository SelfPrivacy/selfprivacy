import 'package:selfprivacy/logic/models/hive/dns_provider_credential.dart';
import 'package:selfprivacy/logic/models/hive/server.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/hive/server_provider_credential.dart';

/// Returns the hosting credential for [server] if exactly one credential matches.
///
/// The app stores the UUID it assigns to [server] in
/// [ServerProviderCredential.associatedServerUuids]. Older versions stored the
/// hosting provider's numeric server ID in
/// [ServerProviderCredential.legacyAssociatedServerIds].
///
/// The lookup first checks credentials for the same provider by server UUID.
/// If none match, it checks the numeric ID only on credentials with no UUIDs.
///
/// Returns `null` if the provider is unspecified, the match is missing or
/// ambiguous, or the bearer token is blank. Use [hasHostingAssociation] to
/// decide whether to offer a new link.
ServerProviderCredential? hostingCredentialFor(
  final Server server,
  final Iterable<ServerProviderCredential> credentials,
) {
  final details = server.hostingDetails;
  if (!details.provider.isSpecified) {
    return null;
  }
  final providerKeys = credentials.where(
    (final key) => key.provider == details.provider,
  );
  final linked = providerKeys.where(
    (final key) => key.associatedServerUuids.contains(server.uuid),
  );
  final candidates = linked.isNotEmpty
      ? linked
      : providerKeys.where((final key) => _matchesLegacyId(server, key));
  final credential = candidates.singleOrNull;
  return (credential?.bearerToken?.trim().isNotEmpty ?? false)
      ? credential
      : null;
}

/// Whether [server] already has a hosting key, even if the key is unusable.
///
/// Each server can have only one hosting key. Several servers can share it.
bool hasHostingAssociation(
  final Server server,
  final Iterable<ServerProviderCredential> credentials,
) => credentials.any(
  (final key) =>
      key.associatedServerUuids.contains(server.uuid) ||
      (key.provider == server.hostingDetails.provider &&
          _matchesLegacyId(server, key)),
);

bool _matchesLegacyId(final Server server, final ServerProviderCredential key) {
  final details = server.hostingDetails;
  final legacyId =
      details.legacyProviderId ??
      (details.provider == ServerProviderType.hetzner
          ? int.tryParse(details.providerId ?? '')
          : null);
  return legacyId != null &&
      key.associatedServerUuids.isEmpty &&
      key.legacyAssociatedServerIds.contains(legacyId);
}

/// Returns the UUIDs of servers linked to [credential] in the SelfPrivacy app.
///
/// Stored UUIDs are included even if the server is absent from [servers].
///
/// For older keys with only numeric provider IDs, the lookup matches
/// [credential] by UUID. An empty or duplicate key UUID yields no matches.
List<String> hostingServerUuids(
  final ServerProviderCredential credential,
  final List<Server> servers,
  final List<ServerProviderCredential> credentials,
) {
  if (credential.associatedServerUuids.isNotEmpty ||
      credential.legacyAssociatedServerIds.isEmpty) {
    return credential.associatedServerUuids;
  }
  final uuid = credential.uuid;
  if (uuid.isEmpty ||
      credentials.where((final key) => key.uuid == uuid).singleOrNull == null) {
    return const [];
  }
  return [
    for (final server in servers)
      if (hostingCredentialFor(server, credentials)?.uuid == uuid) server.uuid,
  ];
}

/// Returns the credential for the DNS provider and domain of [server].
///
/// Returns `null` if the provider is unspecified, the match is missing or
/// ambiguous, or the token or a required token ID is blank.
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
