import 'package:selfprivacy/logic/forms/backblaze_form.dart';
import 'package:selfprivacy/logic/models/hive/backups_credential.dart';
import 'package:selfprivacy/logic/models/hive/dns_provider_credential.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';

sealed class AddProviderTokenEvent {
  const AddProviderTokenEvent();
}

final class HostingProviderSelected extends AddProviderTokenEvent {
  const HostingProviderSelected(this.provider);

  final ServerProviderType provider;
}

final class DnsProviderSelected extends AddProviderTokenEvent {
  const DnsProviderSelected(this.provider);

  final DnsProviderType provider;
}

final class BackupsProviderSelected extends AddProviderTokenEvent {
  const BackupsProviderSelected(this.provider);

  final BackupsProviderType provider;
}

final class ProviderTokenEdited extends AddProviderTokenEvent {
  const ProviderTokenEdited();
}

final class HostingTokenSubmitted extends AddProviderTokenEvent {
  const HostingTokenSubmitted(this.token);

  final String token;
}

final class HostingServerConfirmed extends AddProviderTokenEvent {
  const HostingServerConfirmed(this.providerId);

  final String providerId;
}

final class DnsTokenSubmitted extends AddProviderTokenEvent {
  const DnsTokenSubmitted(this.credential);

  final DnsProviderCredential credential;
}

final class BackupsTokenSubmitted extends AddProviderTokenEvent {
  const BackupsTokenSubmitted(this.credentials);

  final BackblazeCredentials credentials;
}
