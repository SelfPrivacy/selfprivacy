part of 'outdated_server_checker_bloc.dart';

sealed class const OutdatedServerCheckerEvent() extends Equatable;

class const _ServerApiVersionObserved(this.observation)
    extends OutdatedServerCheckerEvent {
  final CachedValue<Version>? observation;

  @override
  List<Object?> get props => [observation];
}
