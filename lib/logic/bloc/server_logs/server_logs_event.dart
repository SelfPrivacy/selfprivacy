part of 'server_logs_bloc.dart';

sealed class const ServerLogsEvent() extends Equatable;

final class const ServerLogsFetch({this.serviceId, this.unitId})
    extends ServerLogsEvent {
  final String? serviceId;
  final String? unitId;

  @override
  List<Object> get props => [];
}

final class ServerLogsFetchMore() extends ServerLogsEvent {
  @override
  List<Object> get props => [];
}

final class const _LogReceived(this.entry, this.view) extends ServerLogsEvent {
  final ServerLogEntry entry;
  final Object view;

  @override
  List<Object> get props => [entry, view];
}

final class const _ReadLogs(this.event, this.view) extends ServerLogsEvent {
  final ServerLogsEvent event;

  final Object view;
  @override
  List<Object?> get props => [event, view];
}

final class const _ResetLogs(this.view) extends ServerLogsEvent {
  final Object view;
  @override
  List<Object> get props => [view];
}

final class ServerLogsDisconnect() extends ServerLogsEvent {
  @override
  List<Object> get props => [];
}
