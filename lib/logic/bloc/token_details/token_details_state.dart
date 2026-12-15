part of 'token_details_bloc.dart';

sealed class TokenDetailsState {
  const TokenDetailsState();
}

final class TokenDetailsLoading extends TokenDetailsState {
  const TokenDetailsLoading();
}

final class TokenDetailsMissing extends TokenDetailsState {
  const TokenDetailsMissing();
}

final class TokenDetailsRemoved extends TokenDetailsState {
  const TokenDetailsRemoved();
}

enum TokenRemovalStatus { idle, removing, blocked, failed }

final class TokenDetailsAvailable extends TokenDetailsState {
  const TokenDetailsAvailable({
    required this.provider,
    required this.maskedTokenId,
    required this.status,
    required this.usage,
    this.accounts = const TokenSectionHidden(),
    this.resources = const TokenSectionLoading(),
    this.removal = TokenRemovalStatus.idle,
  });

  final ProviderIdentity provider;
  final String maskedTokenId;
  final TokenStatus status;
  final ProviderCredentialUsage usage;
  final TokenSection accounts;
  final TokenSection resources;
  final TokenRemovalStatus removal;

  String get providerName => provider.displayName;

  bool get canRemove =>
      usage.canRemove && removal != TokenRemovalStatus.removing;

  TokenDetailsAvailable copyWith({
    final TokenStatus? status,
    final ProviderCredentialUsage? usage,
    final TokenSection? accounts,
    final TokenSection? resources,
    final TokenRemovalStatus? removal,
  }) => TokenDetailsAvailable(
    provider: provider,
    maskedTokenId: maskedTokenId,
    status: status ?? this.status,
    usage: usage ?? this.usage,
    accounts: accounts ?? this.accounts,
    resources: resources ?? this.resources,
    removal: removal ?? this.removal,
  );
}

sealed class TokenSection {
  const TokenSection();
}

final class TokenSectionHidden extends TokenSection {
  const TokenSectionHidden();
}

final class TokenSectionLoading extends TokenSection {
  const TokenSectionLoading();
}

final class TokenSectionLoaded extends TokenSection {
  TokenSectionLoaded(final List<String> values)
    : values = List.unmodifiable(values);

  final List<String> values;
}

final class TokenSectionFailed extends TokenSection {
  const TokenSectionFailed(this.failure);

  final TokenReadFailure failure;
}

enum TokenReadFailure { accessDenied, unavailable }
