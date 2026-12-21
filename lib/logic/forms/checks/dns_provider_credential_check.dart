import 'package:selfprivacy/logic/api_maps/rest_maps/rest_api_map.dart';
import 'package:selfprivacy/logic/forms/checks/credential_validation_result.dart';
import 'package:selfprivacy/logic/models/hive/dns_provider_credential.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/providers/dns_providers/dns_provider_factory.dart';
import 'package:selfprivacy/logic/providers/provider_settings.dart';

Future<CredentialValidationResult> checkDnsProviderCredential(
  final DnsProviderCredential credential, {
  final RestApiClientFactory? clientFactory,
}) async {
  if (credential.provider == DnsProviderType.unknown) {
    return const CredentialValidationUnavailable();
  }

  final provider = DnsProviderFactory.createDnsProviderInterface(
    DnsProviderSettings(provider: credential.provider),
    clientFactory: clientFactory,
  );
  final result = await provider.tryInitApiByToken(credential);
  return CredentialValidationResult.fromAuthentication(result);
}
