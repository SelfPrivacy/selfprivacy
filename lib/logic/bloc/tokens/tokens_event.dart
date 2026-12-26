part of 'tokens_bloc.dart';

sealed class const TokensEvent() extends Equatable;

class const RevalidateTokens() extends TokensEvent {
  @override
  List<Object> get props => [];
}
