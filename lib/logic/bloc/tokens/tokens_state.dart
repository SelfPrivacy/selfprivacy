part of 'tokens_bloc.dart';

enum TokenStatus { loading, valid, invalid, noAccess, unavailable }

class TokenStatusWrapper<T> extends Equatable {
  const TokenStatusWrapper({required this.data, required this.status});

  final T data;
  final TokenStatus status;

  @override
  List<Object?> get props => [data, status];
}

sealed class TokensState extends Equatable {
  const TokensState._({
    this.servers = const [],
    this.serverProviderCredentials = const [],
    this.dnsProviderCredentials = const [],
    this.backupsCredentials = const [],
  });

  TokensState._snapshot({
    required final List<Server> servers,
    required final List<TokenStatusWrapper<ServerProviderCredential>>
    serverProviderCredentials,
    required final List<TokenStatusWrapper<DnsProviderCredential>>
    dnsProviderCredentials,
    required final List<TokenStatusWrapper<BackupsCredential>>
    backupsCredentials,
  }) : this._(
         servers: List.unmodifiable(servers),
         serverProviderCredentials: List.unmodifiable(
           serverProviderCredentials,
         ),
         dnsProviderCredentials: List.unmodifiable(dnsProviderCredentials),
         backupsCredentials: List.unmodifiable(backupsCredentials),
       );

  final List<Server> servers;
  final List<TokenStatusWrapper<ServerProviderCredential>>
  serverProviderCredentials;
  final List<TokenStatusWrapper<DnsProviderCredential>> dnsProviderCredentials;
  final List<TokenStatusWrapper<BackupsCredential>> backupsCredentials;

  List<Server> get serversWithoutProviderCredentials {
    final associatedUuids = {
      for (final entry in serverProviderCredentials)
        ...entry.data.associatedServerUuids,
    };
    return servers
        .where(
          (final server) =>
              server.hostingDetails.provider != ServerProviderType.unknown &&
              !associatedUuids.contains(server.uuid),
        )
        .toList();
  }

  Server getServerByUuid(final String serverUuid) =>
      servers.firstWhere((final server) => server.uuid == serverUuid);

  @override
  List<Object> get props => [
    servers,
    serverProviderCredentials,
    dnsProviderCredentials,
    backupsCredentials,
  ];
}

final class TokensInitial extends TokensState {
  const TokensInitial() : super._();

  TokensInitial._checking({
    required super.servers,
    required super.serverProviderCredentials,
    required super.dnsProviderCredentials,
    required super.backupsCredentials,
  }) : super._snapshot();
}

final class TokensChecked extends TokensState {
  TokensChecked({
    required super.serverProviderCredentials,
    required super.dnsProviderCredentials,
    required super.backupsCredentials,
    super.servers = const [],
  }) : super._snapshot();
}
