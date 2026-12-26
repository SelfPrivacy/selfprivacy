import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/logic/forms/checks/credential_validation_result.dart';
import 'package:selfprivacy/logic/get_it/resources_model.dart';
import 'package:selfprivacy/logic/models/hive/backups_credential.dart';
import 'package:selfprivacy/logic/models/hive/dns_provider_credential.dart';
import 'package:selfprivacy/logic/models/hive/provider_credentials.dart';
import 'package:selfprivacy/logic/models/hive/server.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/hive/server_provider_credential.dart';
import 'package:selfprivacy/logic/providers/backups_providers/backups_provider_factory.dart';
import 'package:selfprivacy/logic/providers/dns_providers/dns_provider.dart';
import 'package:selfprivacy/logic/providers/dns_providers/dns_provider_factory.dart';
import 'package:selfprivacy/logic/providers/provider_settings.dart';
import 'package:selfprivacy/logic/providers/resolve_provider_credentials.dart';
import 'package:selfprivacy/logic/providers/server_providers/server_provider.dart';
import 'package:selfprivacy/logic/providers/server_providers/server_provider_factory.dart';

part 'tokens_event.dart';
part 'tokens_state.dart';

class TokensBloc extends Bloc<TokensEvent, TokensState> {
  TokensBloc({
    ServerProvider Function(ServerProviderSettings)? createServerProvider,
    DnsProvider Function(DnsProviderSettings)? createDnsProvider,
  }) : _resources = getIt<ResourcesModel>(),
       _createServerProvider =
           createServerProvider ??
           ServerProviderFactory.createServerProviderInterface,
       _createDnsProvider =
           createDnsProvider ?? DnsProviderFactory.createDnsProviderInterface,
       super(const TokensInitial()) {
    on<RevalidateTokens>(_validateTokens, transformer: restartable());

    _resourcesModelSubscription = _resources.statusStream.listen((event) {
      if (event is! ChangedProviderCredentialUsage) {
        add(const RevalidateTokens());
      }
    });
    add(const RevalidateTokens());
  }

  final ResourcesModel _resources;
  final ServerProvider Function(ServerProviderSettings) _createServerProvider;
  final DnsProvider Function(DnsProviderSettings) _createDnsProvider;
  late final StreamSubscription<ResourcesModelEvent>
  _resourcesModelSubscription;

  Future<void> _validateTokens(
    RevalidateTokens event,
    Emitter<TokensState> emit,
  ) async {
    final servers = List<Server>.of(_resources.servers);
    final serverIds = {
      for (final server in servers)
        server.uuid: server.hostingDetails.providerId,
    };
    final hostingKeys = _resources.serverProviderCredentials;
    final hosting = _withPreviousStatuses(
      hostingKeys.map(
        (key) => _snapshotHostingCredential(
          key,
          hostingServerUuids(key, servers, hostingKeys),
        ),
      ),
      state.serverProviderCredentials,
      (credential) => credential.uuid,
    );
    final dns = _withPreviousStatuses(
      _resources.dnsProviderCredentials.map(_snapshotDnsCredential),
      state.dnsProviderCredentials,
      (credential) => credential.uuid,
    );
    final backups = _withPreviousStatuses(
      _resources.backupsCredentials,
      state.backupsCredentials,
      (credential) => credential.uuid,
    );

    void publishChecking() => emit(
      TokensInitial._checking(
        servers: servers,
        serverProviderCredentials: hosting,
        dnsProviderCredentials: dns,
        backupsCredentials: backups,
      ),
    );

    Future<void> check<T>(
      List<TokenStatusWrapper<T>> entries,
      int index,
      Future<TokenStatus> Function(T) validate,
    ) async {
      final current = entries[index];
      TokenStatus status;
      try {
        status = await validate(current.data)
            .timeout(const Duration(seconds: 30));
      } catch (_) {
        status = TokenStatus.unavailable;
      }
      if (!emit.isDone && current.status != status) {
        entries[index] = TokenStatusWrapper(data: current.data, status: status);
        publishChecking();
      }
    }

    publishChecking();
    await Future.wait([
      for (var index = 0; index < hosting.length; index++)
        check(
          hosting,
          index,
          (credential) => _validateServerProviderToken(credential, serverIds),
        ),
      for (var index = 0; index < dns.length; index++)
        check(dns, index, _validateDnsProviderToken),
      for (var index = 0; index < backups.length; index++)
        check(backups, index, _validateBackupsToken),
    ]);
    if (!emit.isDone) {
      emit(
        TokensChecked(
          servers: servers,
          serverProviderCredentials: hosting,
          dnsProviderCredentials: dns,
          backupsCredentials: backups,
        ),
      );
    }
  }

  List<TokenStatusWrapper<T>> _withPreviousStatuses<T>(
    Iterable<T> credentials,
    List<TokenStatusWrapper<T>> previous,
    String Function(T) uuid,
  ) {
    final statuses = {
      for (final entry in previous) uuid(entry.data): entry.status,
    };
    return [
      for (final credential in credentials)
        TokenStatusWrapper(
          data: credential,
          status: statuses[uuid(credential)] ?? TokenStatus.loading,
        ),
    ];
  }

  ServerProviderCredential _snapshotHostingCredential(
    ServerProviderCredential credential,
    List<String> serverUuids,
  ) => ServerProviderCredential(
    uuid: credential.uuid,
    tokenId: credential.tokenId,
    credentials: credential.credentials,
    provider: credential.provider,
    associatedServerUuids: List.unmodifiable(serverUuids),
    legacyToken: credential.legacyToken,
    legacyAssociatedServerIds: List.unmodifiable(
      credential.legacyAssociatedServerIds,
    ),
  );

  DnsProviderCredential _snapshotDnsCredential(
    DnsProviderCredential credential,
  ) => DnsProviderCredential(
    uuid: credential.uuid,
    token: credential.token,
    provider: credential.provider,
    associatedDomainNames: List.unmodifiable(credential.associatedDomainNames),
    tokenId: credential.tokenId,
    url: credential.url,
    tenant: credential.tenant,
    secondaryToken: credential.secondaryToken,
  );

  TokenStatus _authenticationStatus(GenericResult<bool> result) =>
      _validationStatus(CredentialValidationResult.fromAuthentication(result));

  TokenStatus _validationStatus(CredentialValidationResult result) =>
      switch (result) {
        CredentialValidationValid() => TokenStatus.valid,
        CredentialValidationRejected() => TokenStatus.invalid,
        CredentialValidationNoAccess() => TokenStatus.noAccess,
        CredentialValidationUnavailable() => TokenStatus.unavailable,
      };

  TokenStatus _resourceAccess<T>(
    GenericResult<List<T>> result,
    Iterable<String?> associatedIds,
    String Function(T) resourceId,
  ) {
    if (!result.success) {
      return _validationStatus(
        CredentialValidationFailure.fromResourceStatus(result.code),
      );
    }
    final availableIds = result.data.map(resourceId).toSet();
    return associatedIds.every(availableIds.contains)
        ? TokenStatus.valid
        : TokenStatus.noAccess;
  }

  Future<TokenStatus> _validateServerProviderToken(
    ServerProviderCredential credential,
    Map<String, String?> serverIds,
  ) async {
    final bearerToken = credential.bearerToken;
    if (bearerToken == null || bearerToken.isEmpty) {
      return TokenStatus.invalid;
    }
    final serverProvider = _createServerProvider(
      ServerProviderSettings(
        provider: credential.provider,
        credentials:
            credential.credentials ?? BearerTokenCredential(token: bearerToken),
      ),
    );
    final authStatus = _authenticationStatus(
      await serverProvider.tryInitApiByToken(bearerToken),
    );
    if (authStatus != TokenStatus.valid ||
        credential.associatedServerUuids.isEmpty) {
      return authStatus;
    }

    return _resourceAccess(
      await serverProvider.getServers(),
      credential.associatedServerUuids.map((uuid) => serverIds[uuid]),
      (server) => server.providerId,
    );
  }

  Future<TokenStatus> _validateDnsProviderToken(
    DnsProviderCredential credential,
  ) async {
    if (credential.token.isEmpty ||
        (credential.provider.requiredCredentials.requiresTokenId &&
            (credential.tokenId?.isEmpty ?? true))) {
      return TokenStatus.invalid;
    }
    final dnsProvider = _createDnsProvider(
      DnsProviderSettings(
        provider: credential.provider,
        token: credential.token,
        tokenId: credential.tokenId,
        url: credential.url,
        tenant: credential.tenant,
        secondaryToken: credential.secondaryToken,
        isAuthorized: true,
      ),
    );
    final authStatus = _authenticationStatus(
      await dnsProvider.tryInitApiByToken(credential),
    );
    if (authStatus != TokenStatus.valid ||
        credential.associatedDomainNames.isEmpty) {
      return authStatus;
    }

    if (credential.provider == DnsProviderType.porkbun) {
      return _resourceAccess(
        await dnsProvider.getCredentialDetails().resources,
        credential.associatedDomainNames,
        (domain) => domain,
      );
    }
    return _resourceAccess(
      await dnsProvider.domainList(),
      credential.associatedDomainNames,
      (domain) => domain.domainName,
    );
  }

  Future<TokenStatus> _validateBackupsToken(
    BackupsCredential credential,
  ) async {
    if (credential.keyId.isEmpty || credential.applicationKey.isEmpty) {
      return TokenStatus.invalid;
    }
    final backupsProvider =
        BackupsProviderFactory.createBackupsProviderInterface(
          BackupsProviderSettings(
            provider: credential.provider,
            token: credential.applicationKey,
            tokenId: credential.keyId,
            isAuthorized: true,
          ),
        );
    return _authenticationStatus(
      await backupsProvider.tryInitApiByToken(credential.encodedApiKey),
    );
  }

  @override
  Future<void> close() async {
    await _resourcesModelSubscription.cancel();
    return super.close();
  }
}
