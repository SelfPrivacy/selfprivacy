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
