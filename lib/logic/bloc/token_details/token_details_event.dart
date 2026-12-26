part of 'token_details_bloc.dart';

sealed class const TokenDetailsEvent();

final class const TokenDetailsRequested() extends TokenDetailsEvent;

final class const TokenRemovalConfirmed() extends TokenDetailsEvent;

final class const _TokenDetailsChanged() extends TokenDetailsEvent;
