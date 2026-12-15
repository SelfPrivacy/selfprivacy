String tokenIdOrMaskedPrefix({
  required final String? tokenId,
  required final String? token,
}) {
  final prefix =
      tokenId ??
      (token != null && token.length > 8 ? token.substring(0, 8) : '********');
  return '$prefix...';
}

String abbreviateCredentialId(final String id) =>
    id.length > 8 ? '${id.substring(0, 4)}…${id.substring(id.length - 4)}' : id;
