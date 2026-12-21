import 'dart:io';

import 'package:selfprivacy/logic/api_maps/generic_result.dart';

sealed class CredentialValidationResult {
  const CredentialValidationResult();

  factory CredentialValidationResult.fromAuthentication(
    final GenericResult<bool> result,
  ) {
    if (result is InsufficientPermissions<bool> ||
        result.code == HttpStatus.forbidden) {
      return CredentialValidationNoAccess(providerMessage: result.message);
    }
    if (result.code == HttpStatus.unauthorized ||
        (result.success && !result.data)) {
      return CredentialValidationRejected(
        providerMessage: result.message == 'initializing.provider_bad_key_error'
            ? null
            : result.message,
      );
    }
    return result.success
        ? const CredentialValidationValid()
        : CredentialValidationUnavailable(providerMessage: result.message);
  }
}

final class CredentialValidationValid extends CredentialValidationResult {
  const CredentialValidationValid();
}

sealed class CredentialValidationFailure extends CredentialValidationResult {
  const CredentialValidationFailure({this.providerMessage});

  factory CredentialValidationFailure.fromResourceStatus(
    final int? code, {
    final String? message,
  }) => switch (code) {
    HttpStatus.unauthorized || HttpStatus.forbidden =>
      CredentialValidationNoAccess(providerMessage: message),
    _ => CredentialValidationUnavailable(providerMessage: message),
  };

  final String? providerMessage;
}

final class CredentialValidationRejected extends CredentialValidationFailure {
  const CredentialValidationRejected({super.providerMessage});
}

final class CredentialValidationUnavailable
    extends CredentialValidationFailure {
  const CredentialValidationUnavailable({super.providerMessage});
}

final class CredentialValidationNoAccess extends CredentialValidationFailure {
  const CredentialValidationNoAccess({super.providerMessage});
}
