import 'package:hive_ce/hive.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/provider_credential_reference.dart';
import 'package:selfprivacy/utils/credential_masking.dart';
import 'package:uuid/uuid.dart';

part 'dns_provider_credential.g.dart';

// TODO(inex): Make a constant type.
@HiveType(typeId: 8)
class DnsProviderCredential implements StoredProviderCredential {
  DnsProviderCredential({
    required this.uuid,
    required this.token,
    required this.provider,
    required this.associatedDomainNames,
    this.tokenId,
    this.url,
    this.tenant,
    this.secondaryToken,
  });

  factory DnsProviderCredential.create({
    required final String token,
    required final DnsProviderType provider,
    required final List<String> associatedDomainNames,
    final String? tokenId,
    final String? url,
    final String? tenant,
    final String? secondaryToken,
  }) => DnsProviderCredential(
    uuid: const Uuid().v4(),
    token: token,
    provider: provider,
    associatedDomainNames: associatedDomainNames,
    tokenId: tokenId,
    url: url,
    tenant: tenant,
    secondaryToken: secondaryToken,
  );

  @override
  @HiveField(7, defaultValue: '')
  final String uuid;

  @HiveField(0)
  final String? tokenId;

  @HiveField(1)
  final String token;

  @HiveField(4)
  final String? url;

  @HiveField(5)
  final String? tenant;

  @HiveField(6)
  final String? secondaryToken;

  @override
  @HiveField(2)
  final DnsProviderType provider;

  @HiveField(3)
  final List<String> associatedDomainNames;

  @override
  String get maskedTokenId {
    final id = tokenId;
    if (provider == DnsProviderType.porkbun && id != null && id.isNotEmpty) {
      return abbreviateCredentialId(id);
    }
    return tokenIdOrMaskedPrefix(tokenId: id, token: token);
  }
}
