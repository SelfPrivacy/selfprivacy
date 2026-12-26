part of 'users_bloc.dart';

sealed class const UsersEvent() extends Equatable;

class const _UsersObserved(this.observation) extends UsersEvent {
  final CachedValue<List<User>>? observation;

  @override
  List<Object?> get props => [observation];
}

class const UsersListRefresh() extends UsersEvent {
  @override
  List<Object> get props => [];
}
