import 'package:selfprivacy/logic/forms/backblaze_form.dart';
import 'package:selfprivacy/logic/models/hive/backups_credential.dart';
import 'package:selfprivacy/logic/models/hive/dns_provider_credential.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';

sealed class const AddProviderTokenEvent();

final class const HostingProviderSelected(this.provider)
    extends AddProviderTokenEvent {
  final ServerProviderType provider;
}

final class const DnsProviderSelected(this.provider)
    extends AddProviderTokenEvent {
  final DnsProviderType provider;
}

final class const BackupsProviderSelected(this.provider)
    extends AddProviderTokenEvent {
  final BackupsProviderType provider;
}

final class const ProviderTokenEdited() extends AddProviderTokenEvent;

final class const HostingTokenSubmitted(this.token)
    extends AddProviderTokenEvent {
  final String token;
}

final class const HostingServerConfirmed(this.providerId)
    extends AddProviderTokenEvent {
  final String providerId;
}

final class const DnsTokenSubmitted(this.credential)
    extends AddProviderTokenEvent {
  final DnsProviderCredential credential;
}

final class const BackupsTokenSubmitted(this.credentials)
    extends AddProviderTokenEvent {
  final BackblazeCredentials credentials;
}
