import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/rest_api_map.dart';
import 'package:selfprivacy/logic/bloc/add_provider_token/add_provider_token_event.dart';
import 'package:selfprivacy/logic/bloc/add_provider_token/add_provider_token_state.dart';
import 'package:selfprivacy/logic/forms/checks/backblaze_credential_check.dart';
import 'package:selfprivacy/logic/forms/checks/credential_validation_result.dart';
import 'package:selfprivacy/logic/forms/checks/dns_provider_credential_check.dart';
import 'package:selfprivacy/logic/forms/checks/server_provider_credential_check.dart';
import 'package:selfprivacy/logic/get_it/resources_model.dart';
import 'package:selfprivacy/logic/models/hive/backups_credential.dart';
import 'package:selfprivacy/logic/models/hive/provider_credentials.dart';
import 'package:selfprivacy/logic/models/hive/server.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/hive/server_provider_credential.dart';
import 'package:selfprivacy/logic/models/provider_credential_reference.dart';
import 'package:selfprivacy/logic/models/server_basic_info.dart';
import 'package:selfprivacy/logic/providers/provider_settings.dart';
import 'package:selfprivacy/logic/providers/server_providers/server_provider.dart';
import 'package:selfprivacy/logic/providers/server_providers/server_provider_factory.dart';

class AddProviderTokenBloc
    extends Bloc<AddProviderTokenEvent, AddProviderTokenState> {
  AddProviderTokenBloc(
    final ResourcesModel resources, {
    final RestApiClientFactory? clientFactory,
  }) : this._(resources, clientFactory: clientFactory);

  AddProviderTokenBloc.forServer(
    final ResourcesModel resources, {
    required final Server server,
    final ServerProvider Function(ServerProviderSettings) createProvider =
        ServerProviderFactory.createServerProviderInterface,
  }) : this._(resources, server: server, createProvider: createProvider);

  AddProviderTokenBloc._(
    this._resources, {
    final Server? server,
    final RestApiClientFactory? clientFactory,
    final ServerProvider Function(ServerProviderSettings) createProvider =
        ServerProviderFactory.createServerProviderInterface,
  }) : _server = server,
       _clientFactory = clientFactory,
       _createProvider = createProvider,
       super(
         server == null
             ? const AddProviderTokenPicking()
             : HostingTokenFormState(server.hostingDetails.provider),
       ) {
    on<HostingProviderSelected>(_selectHostingProvider);
    on<DnsProviderSelected>(_selectDnsProvider);
    on<BackupsProviderSelected>(_selectBackupsProvider);
    on<ProviderTokenEdited>(_editToken);
    on<HostingTokenSubmitted>(_submitHostingToken, transformer: droppable());
    on<HostingServerConfirmed>(_attachHostingToken, transformer: droppable());
    on<DnsTokenSubmitted>(_submitDnsToken, transformer: droppable());
    on<BackupsTokenSubmitted>(_submitBackupsToken, transformer: droppable());
  }

  final ResourcesModel _resources;
  final RestApiClientFactory? _clientFactory;
  final Server? _server;
  final ServerProvider Function(ServerProviderSettings) _createProvider;

  ProviderCredentialReservation? _reservation;
  Future<void>? _link;

  void _selectHostingProvider(
    final HostingProviderSelected event,
    final Emitter<AddProviderTokenState> emit,
  ) {
    if (state is AddProviderTokenPicking &&
        event.provider != ServerProviderType.unknown) {
      emit(HostingTokenFormState(event.provider));
    }
  }

  void _selectDnsProvider(
    final DnsProviderSelected event,
    final Emitter<AddProviderTokenState> emit,
  ) {
    if (state is AddProviderTokenPicking &&
        event.provider != DnsProviderType.unknown) {
      emit(DnsTokenFormState(event.provider));
    }
  }

  void _selectBackupsProvider(
    final BackupsProviderSelected event,
    final Emitter<AddProviderTokenState> emit,
  ) {
    if (state is AddProviderTokenPicking &&
        event.provider == BackupsProviderType.backblaze) {
      emit(const BackupsTokenFormState());
    }
  }

  void _editToken(
    final ProviderTokenEdited event,
    final Emitter<AddProviderTokenState> emit,
  ) {
    final current = state;
    if (current is AddProviderTokenFormState &&
        current.submission is AddProviderTokenRejected) {
      emit(current.withSubmission(const AddProviderTokenEditing()));
    }
  }

  Future<void> _submitHostingToken(
    final HostingTokenSubmitted event,
    final Emitter<AddProviderTokenState> emit,
  ) async {
    final current = state;
    if (current is! HostingTokenFormState ||
        current.provider == ServerProviderType.unknown ||
        current.submission is AddProviderTokenSaved ||
        current.submission is HostingServerSelectionState) {
      return;
    }
    final credential = ServerProviderCredential.create(
      tokenId: null,
      credentials: BearerTokenCredential(token: event.token),
      provider: current.provider,
      associatedServerUuids: [],
    );
    if (_server case final server?) {
      await _prepareAttachment(current, server, credential, emit);
      return;
    }

    await _saveToken(
      current,
      emit,
      credential: credential,
      validate: () => checkServerProviderCredential(
        current.provider,
        event.token,
        clientFactory: _clientFactory,
      ),
    );
  }

  Future<void> _prepareAttachment(
    final HostingTokenFormState current,
    final Server server,
    final ServerProviderCredential candidate,
    final Emitter<AddProviderTokenState> emit,
  ) async {
    const unavailable = AddProviderTokenRejected(
      CredentialValidationUnavailable(),
    );
    final token = candidate.bearerToken;
    if (token == null) {
      emit(current.withSubmission(unavailable));
      return;
    }
    emit(current.withSubmission(const AddProviderTokenSaving()));

    final List<ServerBasicInfoWithValidators> servers;
    try {
      final provider = _createProvider(
        ServerProviderSettings(
          provider: current.provider,
          credentials: candidate.credentials,
        ),
      );
      final validation = CredentialValidationResult.fromAuthentication(
        await provider
            .tryInitApiByToken(token)
            .timeout(const Duration(seconds: 30)),
      );
      if (validation is CredentialValidationFailure) {
        emit(current.withSubmission(AddProviderTokenRejected(validation)));
        return;
      }
      if (emit.isDone) {
        return;
      }

      final result = await provider.getServers().timeout(
        const Duration(seconds: 30),
      );
      if (!result.success) {
        final failure = CredentialValidationFailure.fromResourceStatus(
          result.code,
          message: result.message,
        );
        emit(current.withSubmission(AddProviderTokenRejected(failure)));
        return;
      }

      servers = [
        for (final instance in result.data)
          ServerBasicInfoWithValidators.fromServerBasicInfo(
            serverBasicInfo: instance,
            expectedIp: server.hostingDetails.ip4,
            expectedDomain: server.domain.domainName,
          ),
      ];
    } catch (_) {
      emit(current.withSubmission(unavailable));
      return;
    }
    if (emit.isDone) {
      return;
    }

    try {
      final duplicates = await _resources.saveProviderCredential(candidate);
      if (emit.isDone) {
        return;
      }
      final reference =
          duplicates.firstOrNull ??
          (kind: ProviderCredentialKind.hosting, uuid: candidate.uuid);
      final reservation = await _resources.reserveProviderCredential(
        reference,
        server.domain.domainName,
      );
      if (emit.isDone) {
        await reservation?.release();
        return;
      }
      if (reservation == null) {
        emit(current.withSubmission(const AddProviderTokenSaveFailed()));
        return;
      }
      _reservation = reservation;
    } catch (_) {
      emit(current.withSubmission(const AddProviderTokenSaveFailed()));
      return;
    }
    emit(current.withSubmission(HostingServerChoosing(servers)));
  }

  Future<void> _attachHostingToken(
    final HostingServerConfirmed event,
    final Emitter<AddProviderTokenState> emit,
  ) async {
    final current = state;
    final server = _server;
    final credential = _reservation?.credential;
    if (current is! HostingTokenFormState ||
        server == null ||
        credential is! ServerProviderCredential) {
      return;
    }
    final selection = current.submission;
    if (selection is! HostingServerSelectionState) {
      return;
    }
    final selectedServer = selection.servers
        .where((final server) => server.providerId == event.providerId)
        .firstOrNull;
    if (selectedServer == null) {
      return;
    }

    emit(current.withSubmission(HostingServerLinking(selection.servers)));
    try {
      final link = _resources.attachServerProviderCredential(
        server: server,
        credential: credential,
        selectedServer: selectedServer,
      );
      _link = link;
      await link;
    } catch (_) {
      emit(current.withSubmission(HostingServerLinkFailed(selection.servers)));
      return;
    } finally {
      _link = null;
    }
    await _reservation?.release();
    emit(current.withSubmission(const AddProviderTokenSaved()));
  }

  Future<void> _submitDnsToken(
    final DnsTokenSubmitted event,
    final Emitter<AddProviderTokenState> emit,
  ) async {
    final current = state;
    final credential = event.credential;
    if (current is! DnsTokenFormState ||
        current.provider != credential.provider) {
      return;
    }
    await _saveToken(
      current,
      emit,
      credential: credential,
      validate: () =>
          checkDnsProviderCredential(credential, clientFactory: _clientFactory),
    );
  }

  Future<void> _submitBackupsToken(
    final BackupsTokenSubmitted event,
    final Emitter<AddProviderTokenState> emit,
  ) async {
    final current = state;
    if (current is! BackupsTokenFormState) {
      return;
    }
    final credentials = event.credentials;
    final credential = BackupsCredential.create(
      keyId: credentials.keyId,
      applicationKey: credentials.applicationKey,
      provider: BackupsProviderType.backblaze,
    );
    await _saveToken(
      current,
      emit,
      credential: credential,
      validate: () =>
          checkBackblazeCredentials(credentials, clientFactory: _clientFactory),
    );
  }

  Future<void> _saveToken(
    final AddProviderTokenFormState current,
    final Emitter<AddProviderTokenState> emit, {
    required final StoredProviderCredential credential,
    required final Future<CredentialValidationResult> Function() validate,
  }) async {
    if (current.submission is AddProviderTokenSaved) {
      return;
    }
    emit(current.withSubmission(const AddProviderTokenSaving()));

    final duplicates = _resources.matchingProviderCredentials(credential);
    if (duplicates.isNotEmpty) {
      emit(current.withSubmission(AddProviderTokenDuplicate(duplicates)));
      return;
    }

    final CredentialValidationResult validation;
    try {
      validation = await validate().timeout(const Duration(seconds: 30));
    } catch (_) {
      emit(
        current.withSubmission(
          const AddProviderTokenRejected(CredentialValidationUnavailable()),
        ),
      );
      return;
    }
    if (validation is CredentialValidationFailure) {
      emit(current.withSubmission(AddProviderTokenRejected(validation)));
      return;
    }
    if (emit.isDone) {
      return;
    }

    try {
      final duplicates = await _resources.saveProviderCredential(credential);
      if (duplicates.isNotEmpty) {
        emit(current.withSubmission(AddProviderTokenDuplicate(duplicates)));
      } else {
        emit(current.withSubmission(const AddProviderTokenSaved()));
      }
    } catch (_) {
      emit(current.withSubmission(const AddProviderTokenSaveFailed()));
    }
  }

  @override
  Future<void> close() async {
    await super.close();
    try {
      await _link;
    } catch (_) {
      // The event handler owns the outcome of the write.
    } finally {
      await _reservation?.release();
    }
  }
}
