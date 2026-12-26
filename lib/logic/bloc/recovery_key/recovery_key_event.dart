part of 'recovery_key_bloc.dart';

sealed class const RecoveryKeyEvent() extends Equatable;

class const _RecoveryKeyObserved(this.observation) extends RecoveryKeyEvent {
  final CachedValue<RecoveryKeyStatus>? observation;

  @override
  List<Object?> get props => [observation];
}

class const RecoveryKeyStatusRefresh() extends RecoveryKeyEvent {
  @override
  List<Object?> get props => [];
}
