import 'dart:io';

import 'package:selfprivacy/logic/api_maps/generic_result.dart';

sealed class const CredentialValidationResult() {
  factory CredentialValidationResult.fromAuthentication(
    GenericResult<bool> result,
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

final class const CredentialValidationValid()
    extends CredentialValidationResult;

sealed class const CredentialValidationFailure({this.providerMessage})
    extends CredentialValidationResult {
  factory CredentialValidationFailure.fromResourceStatus(
    int? code, {
    String? message,
  }) => switch (code) {
    HttpStatus.unauthorized || HttpStatus.forbidden =>
      CredentialValidationNoAccess(providerMessage: message),
    _ => CredentialValidationUnavailable(providerMessage: message),
  };

  final String? providerMessage;
}

final class const CredentialValidationRejected({super.providerMessage})
    extends CredentialValidationFailure;

final class const CredentialValidationUnavailable({super.providerMessage})
    extends CredentialValidationFailure;

final class const CredentialValidationNoAccess({super.providerMessage})
    extends CredentialValidationFailure;
