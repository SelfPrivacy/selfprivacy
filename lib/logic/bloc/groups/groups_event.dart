part of 'groups_bloc.dart';

sealed class const GroupsEvent() extends Equatable;

class const _GroupsObserved(this.observation) extends GroupsEvent {
  final CachedValue<List<String>>? observation;

  @override
  List<Object?> get props => [observation];
}

class const GroupsListRefresh() extends GroupsEvent {
  @override
  List<Object> get props => [];
}
