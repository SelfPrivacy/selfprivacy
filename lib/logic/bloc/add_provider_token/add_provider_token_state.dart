import 'package:selfprivacy/logic/forms/checks/credential_check_state.dart';
import 'package:selfprivacy/logic/forms/checks/credential_validation_result.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/provider_credential_reference.dart';
import 'package:selfprivacy/logic/models/server_basic_info.dart';

sealed class const AddProviderTokenState();

final class const AddProviderTokenPicking() extends AddProviderTokenState;

sealed class const AddProviderTokenFormState(this.submission)
    extends AddProviderTokenState {
  final AddProviderTokenSubmission submission;

  CredentialCheckState get checkState => switch (submission) {
    AddProviderTokenSaving() => const CredentialCheckRunning(),
    AddProviderTokenRejected(:final failure) => CredentialCheckFailed(failure),
    _ => const CredentialCheckIdle(),
  };

  AddProviderTokenFormState withSubmission(
    AddProviderTokenSubmission submission,
  );
}

final class const HostingTokenFormState(
  this.provider, [
  super.submission = const AddProviderTokenEditing(),
]) extends AddProviderTokenFormState {
  final ServerProviderType provider;

  @override
  HostingTokenFormState withSubmission(AddProviderTokenSubmission submission) =>
      HostingTokenFormState(provider, submission);
}

final class const DnsTokenFormState(
  this.provider, [
  super.submission = const AddProviderTokenEditing(),
]) extends AddProviderTokenFormState {
  final DnsProviderType provider;

  @override
  DnsTokenFormState withSubmission(AddProviderTokenSubmission submission) =>
      DnsTokenFormState(provider, submission);
}

final class const BackupsTokenFormState([
  super.submission = const AddProviderTokenEditing(),
]) extends AddProviderTokenFormState {
  @override
  BackupsTokenFormState withSubmission(AddProviderTokenSubmission submission) =>
      BackupsTokenFormState(submission);
}

sealed class const AddProviderTokenSubmission();

final class const AddProviderTokenEditing() extends AddProviderTokenSubmission;

final class const AddProviderTokenSaving() extends AddProviderTokenSubmission;

final class const AddProviderTokenRejected(this.failure)
    extends AddProviderTokenSubmission {
  final CredentialValidationFailure failure;
}

final class AddProviderTokenDuplicate(List<ProviderCredentialRef> references)
    extends AddProviderTokenSubmission {
  this : references = List.unmodifiable(references);

  final List<ProviderCredentialRef> references;
}

final class const AddProviderTokenSaveFailed()
    extends AddProviderTokenSubmission;

final class const AddProviderTokenSaved() extends AddProviderTokenSubmission;

sealed class HostingServerSelectionState(
  List<ServerBasicInfoWithValidators> servers,
) extends AddProviderTokenSubmission {
  this : servers = List.unmodifiable(servers);

  final List<ServerBasicInfoWithValidators> servers;
}

final class HostingServerChoosing(super.servers)
    extends HostingServerSelectionState;

final class HostingServerLinking(super.servers)
    extends HostingServerSelectionState;

final class HostingServerLinkFailed(super.servers)
    extends HostingServerSelectionState;
