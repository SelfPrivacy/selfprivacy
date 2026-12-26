part of 'token_details_bloc.dart';

sealed class const TokenDetailsState();

final class const TokenDetailsLoading() extends TokenDetailsState;

final class const TokenDetailsMissing() extends TokenDetailsState;

final class const TokenDetailsRemoved() extends TokenDetailsState;

enum TokenRemovalStatus() {
  idle,
  removing,
  blocked,
  failed,
}

final class const TokenDetailsAvailable({
  required this.provider,
  required this.maskedTokenId,
  required this.status,
  required this.usage,
  this.accounts = const TokenSectionHidden(),
  this.resources = const TokenSectionLoading(),
  this.removal = .idle,
}) extends TokenDetailsState {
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
    TokenStatus? status,
    ProviderCredentialUsage? usage,
    TokenSection? accounts,
    TokenSection? resources,
    TokenRemovalStatus? removal,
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

sealed class const TokenSection();

final class const TokenSectionHidden() extends TokenSection;

final class const TokenSectionLoading() extends TokenSection;

final class TokenSectionLoaded(List<String> values) extends TokenSection {
  this : values = List.unmodifiable(values);

  final List<String> values;
}

final class const TokenSectionFailed(this.failure) extends TokenSection {
  final TokenReadFailure failure;
}

enum TokenReadFailure() {
  accessDenied,
  unavailable,
}
