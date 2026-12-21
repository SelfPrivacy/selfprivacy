import 'package:selfprivacy/logic/models/provider_identity.dart';

abstract interface class StoredProviderCredential {
  String get uuid;
  ProviderIdentity get provider;
  String get maskedTokenId;
}

class ProviderCredentialReservation {
  ProviderCredentialReservation(this.credential, this._release);

  final StoredProviderCredential credential;
  final Future<void> Function() _release;
  Future<void>? _releasing;

  Future<void> release() => _releasing ??= _release();
}

enum ProviderCredentialKind { hosting, dns, backups }

typedef ProviderCredentialRef = ({ProviderCredentialKind kind, String uuid});

class ProviderCredentialUsage {
  const ProviderCredentialUsage({
    this.servers = const [],
    this.installation = false,
    this.recovery = false,
    this.backupInitializations = const [],
    this.uncertain = false,
  });

  final List<String> servers;
  final bool installation;
  final bool recovery;
  final List<String> backupInitializations;
  final bool uncertain;

  bool get canRemove =>
      servers.isEmpty &&
      !installation &&
      !recovery &&
      backupInitializations.isEmpty &&
      !uncertain;
}
