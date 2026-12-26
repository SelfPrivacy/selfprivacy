part of 'app_readiness_cubit.dart';

sealed class const AppReadinessState() extends Equatable {
  String get domain => switch (this) {
    ServerConfigured(:final server) => server.domain.domainName,
    NoServer() => '',
  };
}

final class NoServer() extends AppReadinessState {
  @override
  List<Object> get props => [];
}

final class const ServerConfigured(this.server) extends AppReadinessState {
  final Server server;

  @override
  List<Object> get props => [server];
}
