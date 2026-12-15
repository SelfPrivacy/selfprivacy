part of 'token_details_bloc.dart';

sealed class TokenDetailsEvent {
  const TokenDetailsEvent();
}

final class TokenDetailsRequested extends TokenDetailsEvent {
  const TokenDetailsRequested();
}

final class TokenRemovalConfirmed extends TokenDetailsEvent {
  const TokenRemovalConfirmed();
}

final class _TokenDetailsChanged extends TokenDetailsEvent {
  const _TokenDetailsChanged();
}
