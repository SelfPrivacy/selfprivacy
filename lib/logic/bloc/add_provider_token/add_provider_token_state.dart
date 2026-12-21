import 'package:selfprivacy/logic/forms/checks/credential_check_state.dart';
import 'package:selfprivacy/logic/forms/checks/credential_validation_result.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/provider_credential_reference.dart';
import 'package:selfprivacy/logic/models/server_basic_info.dart';

sealed class AddProviderTokenState {
  const AddProviderTokenState();
}

final class AddProviderTokenPicking extends AddProviderTokenState {
  const AddProviderTokenPicking();
}

sealed class AddProviderTokenFormState extends AddProviderTokenState {
  const AddProviderTokenFormState(this.submission);

  final AddProviderTokenSubmission submission;

  CredentialCheckState get checkState => switch (submission) {
    AddProviderTokenSaving() => const CredentialCheckRunning(),
    AddProviderTokenRejected(:final failure) => CredentialCheckFailed(failure),
    _ => const CredentialCheckIdle(),
  };

  AddProviderTokenFormState withSubmission(
    final AddProviderTokenSubmission submission,
  );
}

final class HostingTokenFormState extends AddProviderTokenFormState {
  const HostingTokenFormState(
    this.provider, [
    super.submission = const AddProviderTokenEditing(),
  ]);

  final ServerProviderType provider;

  @override
  HostingTokenFormState withSubmission(
    final AddProviderTokenSubmission submission,
  ) => HostingTokenFormState(provider, submission);
}

final class DnsTokenFormState extends AddProviderTokenFormState {
  const DnsTokenFormState(
    this.provider, [
    super.submission = const AddProviderTokenEditing(),
  ]);

  final DnsProviderType provider;

  @override
  DnsTokenFormState withSubmission(
    final AddProviderTokenSubmission submission,
  ) => DnsTokenFormState(provider, submission);
}

final class BackupsTokenFormState extends AddProviderTokenFormState {
  const BackupsTokenFormState([
    super.submission = const AddProviderTokenEditing(),
  ]);

  @override
  BackupsTokenFormState withSubmission(
    final AddProviderTokenSubmission submission,
  ) => BackupsTokenFormState(submission);
}

sealed class AddProviderTokenSubmission {
  const AddProviderTokenSubmission();
}

final class AddProviderTokenEditing extends AddProviderTokenSubmission {
  const AddProviderTokenEditing();
}

final class AddProviderTokenSaving extends AddProviderTokenSubmission {
  const AddProviderTokenSaving();
}

final class AddProviderTokenRejected extends AddProviderTokenSubmission {
  const AddProviderTokenRejected(this.failure);

  final CredentialValidationFailure failure;
}

final class AddProviderTokenDuplicate extends AddProviderTokenSubmission {
  AddProviderTokenDuplicate(final List<ProviderCredentialRef> references)
    : references = List.unmodifiable(references);

  final List<ProviderCredentialRef> references;
}

final class AddProviderTokenSaveFailed extends AddProviderTokenSubmission {
  const AddProviderTokenSaveFailed();
}

final class AddProviderTokenSaved extends AddProviderTokenSubmission {
  const AddProviderTokenSaved();
}

sealed class HostingServerSelectionState extends AddProviderTokenSubmission {
  HostingServerSelectionState(final List<ServerBasicInfoWithValidators> servers)
    : servers = List.unmodifiable(servers);

  final List<ServerBasicInfoWithValidators> servers;
}

final class HostingServerChoosing extends HostingServerSelectionState {
  HostingServerChoosing(super.servers);
}

final class HostingServerLinking extends HostingServerSelectionState {
  HostingServerLinking(super.servers);
}

final class HostingServerLinkFailed extends HostingServerSelectionState {
  HostingServerLinkFailed(super.servers);
}
