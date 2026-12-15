import 'dart:async';
import 'dart:io';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:selfprivacy/logic/api_maps/generic_result.dart';
import 'package:selfprivacy/logic/bloc/tokens/tokens_bloc.dart';
import 'package:selfprivacy/logic/get_it/resources_model.dart';
import 'package:selfprivacy/logic/models/hive/backups_credential.dart';
import 'package:selfprivacy/logic/models/hive/dns_provider_credential.dart';
import 'package:selfprivacy/logic/models/hive/provider_credentials.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/hive/server_provider_credential.dart';
import 'package:selfprivacy/logic/models/provider_credential_details.dart';
import 'package:selfprivacy/logic/models/provider_credential_reference.dart';
import 'package:selfprivacy/logic/models/provider_identity.dart';
import 'package:selfprivacy/logic/providers/backups_providers/backups_provider_factory.dart';
import 'package:selfprivacy/logic/providers/dns_providers/dns_provider_factory.dart';
import 'package:selfprivacy/logic/providers/provider_settings.dart';
import 'package:selfprivacy/logic/providers/server_providers/server_provider_factory.dart';

part 'token_details_event.dart';
part 'token_details_state.dart';

class TokenDetailsBloc extends Bloc<TokenDetailsEvent, TokenDetailsState> {
  TokenDetailsBloc({
    required final ProviderCredentialRef reference,
    required final ResourcesModel resources,
    required final TokensBloc tokens,
    final ProviderCredentialDetails Function(ProviderCredentialRef)?
    loadDetails,
  }) : _reference = reference,
       _resources = resources,
       _tokens = tokens,
       _loadDetails = loadDetails,
       super(const TokenDetailsLoading()) {
    on<TokenDetailsRequested>(_load, transformer: restartable());
    on<TokenRemovalConfirmed>(_remove, transformer: droppable());
    on<_TokenDetailsChanged>(_refreshLocal);
    _resourceChanges = _resources.statusStream.listen(
      (final _) => add(const _TokenDetailsChanged()),
    );
    _tokenChanges = _tokens.stream.listen(
      (final _) => add(const _TokenDetailsChanged()),
    );
    add(const TokenDetailsRequested());
  }

  final ProviderCredentialRef _reference;
  final ResourcesModel _resources;
  final TokensBloc _tokens;
  final ProviderCredentialDetails Function(ProviderCredentialRef)? _loadDetails;
  late final StreamSubscription<ResourcesModelEvent> _resourceChanges;
  late final StreamSubscription<TokensState> _tokenChanges;

  Future<void> _load(
    final TokenDetailsRequested event,
    final Emitter<TokenDetailsState> emit,
  ) async {
    if (state is TokenDetailsRemoved) {
      return;
    }
    final credential = _resources.providerCredential(_reference);
    final (ProviderIdentity, String)? tokenIdentity = switch (credential) {
      ServerProviderCredential(:final provider, :final maskedTokenId) => (
        provider,
        maskedTokenId,
      ),
      DnsProviderCredential(:final provider, :final maskedTokenId) => (
        provider,
        maskedTokenId,
      ),
      BackupsCredential(:final provider, :final maskedTokenId) => (
        provider,
        maskedTokenId,
      ),
      _ => null,
    };
    if (tokenIdentity == null) {
      emit(const TokenDetailsMissing());
      return;
    }

    final (provider, maskedTokenId) = tokenIdentity;
    final current = state;
    final available = current is TokenDetailsAvailable
        ? current
        : TokenDetailsAvailable(
            provider: provider,
            maskedTokenId: maskedTokenId,
            status: _tokenStatus(),
            usage: _resources.providerCredentialUsage(_reference),
          );
    final details =
        _loadDetails?.call(_reference) ??
        switch (credential) {
          final ServerProviderCredential hosting =>
            _loadServerProviderCredentialDetails(hosting),
          final DnsProviderCredential dns => _loadDnsProviderCredentialDetails(
            dns,
          ),
          final BackupsCredential backups =>
            _loadBackupsProviderCredentialDetails(backups),
          _ => null,
        };
    if (details == null) {
      emit(
        available.copyWith(
          accounts: const TokenSectionHidden(),
          resources: available.resources is TokenSectionLoaded
              ? available.resources
              : const TokenSectionFailed(TokenReadFailure.unavailable),
        ),
      );
      return;
    }
    final accounts = details.accounts;
    emit(
      available.copyWith(
        accounts: accounts == null
            ? const TokenSectionHidden()
            : available.accounts is TokenSectionLoaded
            ? available.accounts
            : const TokenSectionLoading(),
        resources: available.resources is TokenSectionLoaded
            ? available.resources
            : const TokenSectionLoading(),
      ),
    );

    Future<void> publish(
      final Future<GenericResult<List<String>>> request, {
      required final bool account,
    }) async {
      final section = await _readSection(request);
      final latest = state;
      if (emit.isDone || latest is! TokenDetailsAvailable) {
        return;
      }
      final previous = account ? latest.accounts : latest.resources;
      if (section is TokenSectionFailed && previous is TokenSectionLoaded) {
        return;
      }
      emit(
        account
            ? latest.copyWith(accounts: section)
            : latest.copyWith(resources: section),
      );
    }

    await Future.wait([
      if (accounts != null) publish(accounts, account: true),
      publish(details.resources, account: false),
    ]);
  }

  ProviderCredentialDetails? _loadServerProviderCredentialDetails(
    final ServerProviderCredential credential,
  ) {
    final token = credential.bearerToken;
    if (credential.provider == ServerProviderType.unknown ||
        token == null ||
        token.isEmpty) {
      return null;
    }
    return ServerProviderFactory.createServerProviderInterface(
      ServerProviderSettings(
        provider: credential.provider,
        credentials: BearerTokenCredential(token: token),
      ),
    ).getCredentialDetails();
  }

  ProviderCredentialDetails? _loadDnsProviderCredentialDetails(
    final DnsProviderCredential credential,
  ) {
    if (credential.provider == DnsProviderType.unknown ||
        credential.token.isEmpty ||
        (credential.provider == DnsProviderType.porkbun &&
            (credential.tokenId?.isEmpty ?? true))) {
      return null;
    }
    return DnsProviderFactory.createDnsProviderInterface(
      DnsProviderSettings(
        provider: credential.provider,
        token: credential.token,
        tokenId: credential.tokenId,
        url: credential.url,
        tenant: credential.tenant,
        secondaryToken: credential.secondaryToken,
        isAuthorized: true,
      ),
    ).getCredentialDetails();
  }

  ProviderCredentialDetails? _loadBackupsProviderCredentialDetails(
    final BackupsCredential credential,
  ) {
    if (credential.provider != BackupsProviderType.backblaze ||
        credential.keyId.isEmpty ||
        credential.applicationKey.isEmpty) {
      return null;
    }
    return BackupsProviderFactory.createBackupsProviderInterface(
      BackupsProviderSettings(
        provider: credential.provider,
        tokenId: credential.keyId,
        token: credential.applicationKey,
        isAuthorized: true,
      ),
    ).getCredentialDetails();
  }

  Future<TokenSection> _readSection(
    final Future<GenericResult<List<String>>> request,
  ) async {
    try {
      final result = await request.timeout(const Duration(seconds: 30));
      if (result.success) {
        return TokenSectionLoaded(result.data);
      }
      if (result.code == HttpStatus.unauthorized ||
          result.code == HttpStatus.forbidden) {
        return const TokenSectionFailed(TokenReadFailure.accessDenied);
      }
    } catch (_) {
      return const TokenSectionFailed(TokenReadFailure.unavailable);
    }
    return const TokenSectionFailed(TokenReadFailure.unavailable);
  }

  void _refreshLocal(
    final _TokenDetailsChanged event,
    final Emitter<TokenDetailsState> emit,
  ) {
    final current = state;
    if (current is! TokenDetailsAvailable) {
      return;
    }
    if (_resources.providerCredential(_reference) == null &&
        current.removal != TokenRemovalStatus.removing) {
      emit(const TokenDetailsMissing());
      return;
    }
    emit(
      current.copyWith(
        status: _tokenStatus(),
        usage: _resources.providerCredentialUsage(_reference),
      ),
    );
  }

  Future<void> _remove(
    final TokenRemovalConfirmed event,
    final Emitter<TokenDetailsState> emit,
  ) async {
    final current = state;
    if (current is! TokenDetailsAvailable) {
      return;
    }
    emit(current.copyWith(removal: TokenRemovalStatus.removing));
    try {
      final usage = await _resources.removeProviderCredential(_reference);
      if (emit.isDone) {
        return;
      }
      if (usage.canRemove) {
        emit(const TokenDetailsRemoved());
      } else if (state case final TokenDetailsAvailable latest) {
        emit(
          latest.copyWith(usage: usage, removal: TokenRemovalStatus.blocked),
        );
      }
    } catch (_) {
      if (state case final TokenDetailsAvailable latest when !emit.isDone) {
        emit(latest.copyWith(removal: TokenRemovalStatus.failed));
      }
    }
  }

  TokenStatus _tokenStatus() {
    final tokens = _tokens.state;
    final uuid = _reference.uuid;
    final status = switch (_reference.kind) {
      ProviderCredentialKind.hosting =>
        tokens.serverProviderCredentials
            .where((final token) => token.data.uuid == uuid)
            .firstOrNull
            ?.status,
      ProviderCredentialKind.dns =>
        tokens.dnsProviderCredentials
            .where((final token) => token.data.uuid == uuid)
            .firstOrNull
            ?.status,
      ProviderCredentialKind.backups =>
        tokens.backupsCredentials
            .where((final token) => token.data.uuid == uuid)
            .firstOrNull
            ?.status,
    };
    return status ?? TokenStatus.loading;
  }

  @override
  Future<void> close() async {
    await _resourceChanges.cancel();
    await _tokenChanges.cancel();
    return super.close();
  }
}
