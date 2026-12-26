import 'package:selfprivacy/logic/forms/checks/credential_validation_result.dart';

sealed class const CredentialCheckState();

final class const CredentialCheckIdle() extends CredentialCheckState;

final class const CredentialCheckRunning() extends CredentialCheckState;

final class const CredentialCheckFailed(this.failure)
    extends CredentialCheckState {
  final CredentialValidationFailure failure;
}
