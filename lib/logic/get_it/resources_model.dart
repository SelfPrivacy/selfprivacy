// ignore_for_file: avoid_dynamic_calls

import 'dart:async';

import 'package:hive_ce/hive.dart';
import 'package:pool/pool.dart';
import 'package:selfprivacy/config/hive_config.dart';
import 'package:selfprivacy/logic/models/hive/backblaze_bucket.dart';
import 'package:selfprivacy/logic/models/hive/backups_credential.dart';
import 'package:selfprivacy/logic/models/hive/dns_provider_credential.dart';
import 'package:selfprivacy/logic/models/hive/server.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/hive/server_provider_credential.dart';
import 'package:selfprivacy/logic/models/hive/user.dart';
import 'package:selfprivacy/logic/models/hive/wizards_data/server_installation_wizard_data.dart';
import 'package:selfprivacy/logic/models/provider_credential_reference.dart';
import 'package:selfprivacy/logic/models/server_basic_info.dart';

sealed class ResourcesModelEvent {
  const ResourcesModelEvent();
}

class ResourcesModelLoaded extends ResourcesModelEvent {
  const ResourcesModelLoaded();
}

class ChangedServerProviderCredentials extends ResourcesModelEvent {
  const ChangedServerProviderCredentials();
}

class ChangedDnsProviderCredentials extends ResourcesModelEvent {
  const ChangedDnsProviderCredentials();
}

class ChangedBackupsCredentials extends ResourcesModelEvent {
  const ChangedBackupsCredentials();
}

class ChangedProviderCredentialUsage extends ResourcesModelEvent {
  const ChangedProviderCredentialUsage();
}

class ChangedServers extends ResourcesModelEvent {
  const ChangedServers();
}

class ClearedModel extends ResourcesModelEvent {
  const ClearedModel();
}

class ResourcesModel {
  ResourcesModel({final Box? box, final WizardDataModel? wizardData})
    : _wizardData = wizardData,
      _box = box ?? Hive.box(BNames.resourcesBox);

  final Box _box;
  final WizardDataModel? _wizardData;
  final _writes = Pool(1);
  final _providerCredentialWrites = Pool(1);
  final _providerCredentialUses =
      <ProviderCredentialRef, Map<Object, String>>{};
  bool _providerCredentialStorageUncertain = false;
  Future<void>? _pendingServerAttachment;

  Future<void>? get pendingServerAttachment => _pendingServerAttachment;

  void _requireOpen() {
    if (_writes.isClosed) {
      throw StateError('Resources are disposed.');
    }
  }

  Future<void> _persist(
    final String key,
    final Object? value, {
    final ResourcesModelEvent? event,
  }) {
    final snapshot = switch (value) {
      final List list => list.toList(growable: false),
      final Map map => Map.of(map),
      _ => value,
    };
    return _writes.withResource(() async {
      await _box.put(key, snapshot);
      await _box.flush();
      if (event != null) {
        _statusStreamController.add(event);
      }
    });
  }

  final _statusStreamController =
      StreamController<ResourcesModelEvent>.broadcast();

  Stream<ResourcesModelEvent> get statusStream =>
      _statusStreamController.stream;

  List<ServerProviderCredential> get serverProviderCredentials =>
      _serverProviderTokens;
  List<DnsProviderCredential> get dnsProviderCredentials => _dnsProviderTokens;
  List<BackupsCredential> get backupsCredentials => _backupsCredentials;
  List<Server> get servers => _servers;
  BackblazeBucket? backblazeBucketFor(final String serverUuid) =>
      _backblazeBuckets[serverUuid];

  List<ServerProviderCredential> _serverProviderTokens = [];
  List<DnsProviderCredential> _dnsProviderTokens = [];
  List<BackupsCredential> _backupsCredentials = [];
  List<Server> _servers = [];
  Map<String, BackblazeBucket> _backblazeBuckets = {};

  @Deprecated('Compatibility getter')
  ServerHostingDetails? get serverDetails =>
      _servers.firstOrNull?.hostingDetails;
  @Deprecated('Compatibility getter')
  String? get serverProviderKey =>
      _serverProviderTokens.firstOrNull?.bearerToken;
  @Deprecated('Compatibility getter')
  String? get serverLocation =>
      _servers.firstOrNull?.hostingDetails.serverLocation;
  @Deprecated('Compatibility getter')
  String? get serverType => _servers.firstOrNull?.hostingDetails.serverType;
  @Deprecated('Compatibility getter')
  String? get dnsProviderKey => _dnsProviderTokens.firstOrNull?.token;
  @Deprecated('Compatibility getter')
  ServerProviderType? get serverProvider =>
      _serverProviderTokens.firstOrNull?.provider;
  @Deprecated('Compatibility getter')
  DnsProviderType? get dnsProvider => _dnsProviderTokens.firstOrNull?.provider;
  @Deprecated('Compatibility getter')
  BackupsCredential? get backblazeCredential => _backupsCredentials.firstOrNull;
  @Deprecated('Compatibility getter')
  ServerDomain? get serverDomain => _servers.firstOrNull?.domain;

  Future<Future<void> Function()?> reserveProviderCredential(
    final ProviderCredentialRef reference,
    final String serverDomain,
  ) => _providerCredentialWrites.withResource(() {
    if (providerCredential(reference) == null) {
      return null;
    }
    final reservation = Object();
    (_providerCredentialUses[reference] ??= {})[reservation] = serverDomain;
    _statusStreamController.add(const ChangedProviderCredentialUsage());
    return () async {
      if (_providerCredentialWrites.isClosed) {
        return;
      }
      await _providerCredentialWrites.withResource(() {
        final uses = _providerCredentialUses[reference];
        uses?.remove(reservation);
        if (uses?.isEmpty ?? false) {
          _providerCredentialUses.remove(reference);
        }
        _statusStreamController.add(const ChangedProviderCredentialUsage());
      });
    };
  });

  Future<void> addServerProviderToken(
    final ServerProviderCredential token, {
    final Future<void> Function()? prepareInstallation,
  }) => _providerCredentialWrites.withResource(() async {
    if (prepareInstallation == null ||
        matchingProviderCredentials(token).isEmpty) {
      await _storeHosting([..._serverProviderTokens, token]);
    }
    await prepareInstallation?.call();
  });

  Future<void> associateServerWithCredential(
    final String serverUuid,
    final String credentialUuid,
  ) => _providerCredentialWrites.withResource(() async {
    final credential = _serverProviderTokens.firstWhere(
      (final key) => key.uuid == credentialUuid,
    );
    await _storeHosting([
      for (final key in _serverProviderTokens)
        if (identical(key, credential))
          _withServerAssociation(key, serverUuid)
        else
          key,
    ]);
  });

  Future<void> addDnsProviderToken(
    final DnsProviderCredential credential, {
    final Future<void> Function()? prepareInstallation,
  }) => _providerCredentialWrites.withResource(() async {
    if (matchingProviderCredentials(credential).isNotEmpty) {
      if (prepareInstallation == null) {
        throw Exception('Token already exists');
      }
    } else {
      await _storeDns([..._dnsProviderTokens, credential]);
    }
    await prepareInstallation?.call();
  });

  Future<void> associateDomainWithCredential(
    final String domain,
    final DnsProviderCredential newCredential,
  ) => _providerCredentialWrites.withResource(() async {
    final credential = _dnsProviderTokens
        .where((final key) => _isSameDnsCredential(key, newCredential))
        .single;
    await _storeDns([
      for (final key in _dnsProviderTokens)
        if (identical(key, credential))
          DnsProviderCredential(
            uuid: key.uuid,
            token: key.token,
            provider: key.provider,
            associatedDomainNames: [...key.associatedDomainNames, domain],
            tokenId: key.tokenId,
            url: key.url,
            tenant: key.tenant,
            secondaryToken: key.secondaryToken,
          )
        else
          key,
    ]);
  });

  Future<void> addBackupsCredential(final BackupsCredential credential) =>
      _providerCredentialWrites.withResource(
        () => _storeBackups([..._backupsCredentials, credential]),
      );

  Future<void> removeBackupsCredential(
    final BackupsCredential credential,
  ) async {
    await removeProviderCredential((
      kind: ProviderCredentialKind.backups,
      uuid: credential.uuid,
    ));
  }

  ServerProviderCredential? hostingCredentialFor(final Server server) {
    final details = server.hostingDetails;
    if (!details.provider.isSpecified) {
      return null;
    }
    final legacyId =
        details.legacyProviderId ??
        (details.provider == ServerProviderType.hetzner
            ? int.tryParse(details.providerId ?? '')
            : null);
    final providerKeys = _serverProviderTokens.where(
      (final key) => key.provider == details.provider,
    );
    final linked = providerKeys.where(
      (final key) => key.associatedServerUuids.contains(server.uuid),
    );
    final candidates = linked.isNotEmpty || legacyId == null
        ? linked
        : providerKeys.where(
            (final key) =>
                key.associatedServerUuids.isEmpty &&
                key.legacyAssociatedServerIds.contains(legacyId),
          );
    final credential = candidates.singleOrNull;
    return (credential?.bearerToken?.trim().isNotEmpty ?? false)
        ? credential
        : null;
  }

  DnsProviderCredential? dnsCredentialFor(final Server server) {
    final domain = server.domain;
    if (!domain.provider.isSpecified) {
      return null;
    }
    final credential = _dnsProviderTokens
        .where(
          (final key) =>
              key.provider == domain.provider &&
              key.associatedDomainNames.contains(domain.domainName),
        )
        .singleOrNull;
    if (credential == null ||
        credential.token.trim().isEmpty ||
        (domain.provider.requiredCredentials.requiresTokenId &&
            (credential.tokenId?.trim().isEmpty ?? true))) {
      return null;
    }
    return credential;
  }

  Object? providerCredential(final ProviderCredentialRef reference) {
    if (reference.uuid.isEmpty) {
      return null;
    }
    return switch (reference.kind) {
      ProviderCredentialKind.hosting =>
        _serverProviderTokens
            .where((final key) => key.uuid == reference.uuid)
            .singleOrNull,
      ProviderCredentialKind.dns =>
        _dnsProviderTokens
            .where((final key) => key.uuid == reference.uuid)
            .singleOrNull,
      ProviderCredentialKind.backups =>
        _backupsCredentials
            .where((final key) => key.uuid == reference.uuid)
            .singleOrNull,
    };
  }

  List<ProviderCredentialRef> matchingProviderCredentials(
    final Object credential,
  ) => switch (credential) {
    final ServerProviderCredential hosting => [
      for (final key in _serverProviderTokens)
        if (key.provider == hosting.provider &&
            key.bearerToken == hosting.bearerToken)
          (kind: ProviderCredentialKind.hosting, uuid: key.uuid),
    ],
    final DnsProviderCredential dns => [
      for (final key in _dnsProviderTokens)
        if (_isSameDnsCredential(key, dns))
          (kind: ProviderCredentialKind.dns, uuid: key.uuid),
    ],
    final BackupsCredential backups => [
      for (final key in _backupsCredentials)
        if (key.provider == backups.provider &&
            key.keyId == backups.keyId &&
            key.applicationKey == backups.applicationKey)
          (kind: ProviderCredentialKind.backups, uuid: key.uuid),
    ],
    _ => throw ArgumentError('Unknown provider credential type'),
  };

  bool _isSameDnsCredential(
    final DnsProviderCredential key,
    final DnsProviderCredential candidate,
  ) {
    final fields = key.provider.requiredCredentials;
    return key.provider == candidate.provider &&
        key.token == candidate.token &&
        (!fields.requiresTokenId || key.tokenId == candidate.tokenId) &&
        (!fields.requiresUrl || key.url == candidate.url) &&
        (!fields.requiresTenant || key.tenant == candidate.tenant) &&
        (!fields.requiresSecondaryToken ||
            key.secondaryToken == candidate.secondaryToken);
  }

  Future<List<ProviderCredentialRef>> saveProviderCredential(
    final Object credential,
  ) => _providerCredentialWrites.withResource(() async {
    final duplicates = matchingProviderCredentials(credential);
    if (duplicates.isNotEmpty) {
      return duplicates;
    }
    switch (credential) {
      case final ServerProviderCredential hosting:
        await _storeHosting([..._serverProviderTokens, hosting]);
      case final DnsProviderCredential dns:
        await _storeDns([..._dnsProviderTokens, dns]);
      case final BackupsCredential backups:
        await _storeBackups([..._backupsCredentials, backups]);
    }
    return const [];
  });

  Future<void> attachServerProviderCredential({
    required final Server server,
    required final ServerProviderCredential credential,
    required final ServerBasicInfo selectedServer,
  }) => _providerCredentialWrites.withResource(() async {
    final completion = Completer<void>();
    _pendingServerAttachment = completion.future;
    try {
      await _writes.withResource(
        () =>
            _attachServerProviderCredential(server, credential, selectedServer),
      );
    } finally {
      _pendingServerAttachment = null;
      completion.complete();
    }
  });

  Future<void> _attachServerProviderCredential(
    final Server server,
    final ServerProviderCredential credential,
    final ServerBasicInfo selectedServer,
  ) async {
    final stored = providerCredential((
      kind: ProviderCredentialKind.hosting,
      uuid: credential.uuid,
    ));
    final current = _servers
        .where((final entry) => entry.uuid == server.uuid)
        .singleOrNull;
    if (stored is! ServerProviderCredential ||
        current == null ||
        stored.provider != credential.provider ||
        stored.bearerToken != credential.bearerToken ||
        !(stored.bearerToken?.trim().isNotEmpty ?? false)) {
      throw StateError('The server or hosting key changed during selection.');
    }
    final details = current.hostingDetails;
    if (details.provider != stored.provider ||
        details.providerId != server.hostingDetails.providerId ||
        details.ip4 != server.hostingDetails.ip4 ||
        current.domain.domainName != server.domain.domainName ||
        current.domain.provider != server.domain.provider ||
        _serverProviderTokens.any(
          (final key) =>
              !identical(key, stored) &&
              key.associatedServerUuids.contains(current.uuid),
        )) {
      throw StateError('The server binding changed during selection.');
    }

    final updatedServer = Server(
      uuid: current.uuid,
      domain: current.domain,
      hostingDetails: details.copyWith(
        providerId: selectedServer.providerId,
        ip4: selectedServer.ip,
        serverLocation: selectedServer.location,
        createTime: selectedServer.created,
      ),
    );
    final previousServers = _servers;
    final updatedServers = [
      for (final entry in previousServers)
        identical(entry, current) ? updatedServer : entry,
    ];
    final updatedTokens = [
      for (final key in _serverProviderTokens)
        identical(key, stored)
            ? _withServerAssociation(stored, current.uuid)
            : key,
    ];
    await _box.putAll({
      BNames.servers: updatedServers,
      BNames.serverProviderTokens: updatedTokens,
    });
    try {
      await _box.flush();
    } catch (_) {
      try {
        await _box.putAll({
          BNames.servers: previousServers,
          BNames.serverProviderTokens: _serverProviderTokens,
        });
        await _box.flush();
      } catch (_) {
        _providerCredentialStorageUncertain = true;
        _statusStreamController.add(const ChangedProviderCredentialUsage());
      }
      rethrow;
    }
    if (identical(_servers, previousServers)) {
      _servers = updatedServers;
      _statusStreamController.add(const ChangedServers());
    }
    _serverProviderTokens = updatedTokens;
    _statusStreamController.add(const ChangedServerProviderCredentials());
  }

  ServerProviderCredential _withServerAssociation(
    final ServerProviderCredential key,
    final String serverUuid,
  ) => ServerProviderCredential(
    uuid: key.uuid,
    tokenId: key.tokenId,
    credentials: key.credentials,
    provider: key.provider,
    associatedServerUuids: {...key.associatedServerUuids, serverUuid}.toList(),
    legacyToken: key.legacyToken,
    legacyAssociatedServerIds: key.legacyAssociatedServerIds,
  );

  ProviderCredentialUsage providerCredentialUsage(
    final ProviderCredentialRef reference,
  ) {
    final credential = providerCredential(reference);
    final draft = _wizardData?.serverInstallation;
    final pending = _providerCredentialUses[reference]?.values ?? const [];
    final servers = <String>{};
    var uncertain = _providerCredentialStorageUncertain;
    var usedByDraft = false;
    switch (credential) {
      case final ServerProviderCredential hosting:
        for (final uuid in hosting.associatedServerUuids) {
          servers.add(_serverLabel(uuid));
        }
        uncertain =
            uncertain ||
            hosting.legacyAssociatedServerIds.length >
                hosting.associatedServerUuids.length;
        final selectedProvider = draft?.serverProviderType;
        final draftProvider = selectedProvider.isSpecified
            ? selectedProvider
            : draft?.serverDetails?.provider;
        usedByDraft =
            draft?.serverProviderKey != null &&
            draft?.serverProviderKey == hosting.bearerToken &&
            (!draftProvider.isSpecified || draftProvider == hosting.provider);
        servers.addAll(pending);
      case final DnsProviderCredential dns:
        servers.addAll(dns.associatedDomainNames);
        final draftCredential = draft?.dnsProviderCredential;
        if (draftCredential != null) {
          usedByDraft = _isSameDnsCredential(dns, draftCredential);
          uncertain =
              uncertain ||
              (!draftCredential.provider.isSpecified &&
                  draftCredential.token == dns.token);
        }
      case final BackupsCredential backups:
        uncertain =
            uncertain ||
            backups.keyId.isEmpty ||
            backups.applicationKey.isEmpty;
        if (backups.provider == BackupsProviderType.backblaze) {
          for (final entry in _backblazeBuckets.entries) {
            final keyId = entry.value.applicationKeyId;
            if (keyId.trim().isEmpty) {
              uncertain = true;
            } else if (keyId == backups.keyId) {
              servers.add(_serverLabel(entry.key));
            }
          }
        }
      default:
        uncertain = true;
    }
    final draftIsRecovery = draft?.isRecoveringServer ?? false;
    return ProviderCredentialUsage(
      servers: servers.toList(growable: false),
      installation: usedByDraft && !draftIsRecovery,
      recovery:
          (usedByDraft && draftIsRecovery) ||
          (reference.kind == ProviderCredentialKind.hosting &&
              pending.isNotEmpty),
      backupInitializations: reference.kind == ProviderCredentialKind.backups
          ? pending.toSet().toList(growable: false)
          : const [],
      uncertain: uncertain,
    );
  }

  String _serverLabel(final String uuid) =>
      _servers
          .where((final server) => server.uuid == uuid)
          .firstOrNull
          ?.domain
          .domainName ??
      uuid;

  Future<ProviderCredentialUsage> removeProviderCredential(
    final ProviderCredentialRef reference,
  ) => _providerCredentialWrites.withResource(() async {
    final usage = providerCredentialUsage(reference);
    if (!usage.canRemove) {
      return usage;
    }
    switch (reference.kind) {
      case ProviderCredentialKind.hosting:
        await _storeHosting([
          for (final key in _serverProviderTokens)
            if (key.uuid != reference.uuid) key,
        ]);
      case ProviderCredentialKind.dns:
        await _storeDns([
          for (final key in _dnsProviderTokens)
            if (key.uuid != reference.uuid) key,
        ]);
      case ProviderCredentialKind.backups:
        await _storeBackups([
          for (final key in _backupsCredentials)
            if (key.uuid != reference.uuid) key,
        ]);
    }
    return usage;
  });

  Future<void> _storeHosting(final List<ServerProviderCredential> values) =>
      _persistProviderResources(
        BNames.serverProviderTokens,
        values,
        _serverProviderTokens,
        () => _serverProviderTokens = values,
        const ChangedServerProviderCredentials(),
      );

  Future<void> _storeDns(final List<DnsProviderCredential> values) =>
      _persistProviderResources(
        BNames.dnsProviderTokens,
        values,
        _dnsProviderTokens,
        () => _dnsProviderTokens = values,
        const ChangedDnsProviderCredentials(),
      );

  Future<void> _storeBackups(final List<BackupsCredential> values) =>
      _persistProviderResources(
        BNames.backupsProviderTokens,
        values,
        _backupsCredentials,
        () => _backupsCredentials = values,
        const ChangedBackupsCredentials(),
      );

  Future<bool> _persistProviderResources(
    final String key,
    final Object values,
    final Object previous,
    final void Function() publish,
    final ResourcesModelEvent event, {
    final bool Function()? canWrite,
  }) => _writes.withResource(() async {
    if (canWrite?.call() == false) {
      return false;
    }
    await _box.put(key, values);
    try {
      await _box.flush();
    } catch (_) {
      try {
        await _box.put(key, previous);
        await _box.flush();
      } catch (_) {
        _providerCredentialStorageUncertain = true;
        _statusStreamController.add(const ChangedProviderCredentialUsage());
      }
      rethrow;
    }
    publish();
    _statusStreamController.add(event);
    return true;
  });

  Future<void> addServer(final Server server) =>
      _afterServerAttachment(() async {
        _requireOpen();
        _servers.add(server);
        await _persist(BNames.servers, _servers, event: const ChangedServers());
      });

  Future<void> removeServer(final Server server) =>
      _afterServerAttachment(() async {
        _requireOpen();
        _servers.removeWhere(
          (final storedServer) => storedServer.uuid == server.uuid,
        );
        await _persist(BNames.servers, _servers, event: const ChangedServers());
      });

  Future<void> updateServerByUuid(final Server server) =>
      _afterServerAttachment(() async {
        _requireOpen();
        final index = _servers.indexWhere(
          (final storedServer) => storedServer.uuid == server.uuid,
        );
        if (index != -1) {
          _servers[index] = server;
          await _persist(
            BNames.servers,
            _servers,
            event: const ChangedServers(),
          );
        }
      });

  Future<void> _afterServerAttachment(final Future<void> Function() write) {
    final pending = _pendingServerAttachment;
    return pending == null
        ? write()
        : pending.then((_) => _afterServerAttachment(write));
  }

  Future<bool> setBackblazeBucket(
    final String serverUuid,
    final BackblazeBucket bucket, {
    final bool Function(BackblazeBucket? current)? canSave,
  }) => _writeBackblazeBucket(serverUuid, bucket, canWrite: canSave);

  Future<bool> removeBackblazeBucket(
    final String serverUuid, {
    final bool Function(BackblazeBucket? current)? canRemove,
  }) => _writeBackblazeBucket(serverUuid, null, canWrite: canRemove);

  Future<bool> _writeBackblazeBucket(
    final String serverUuid,
    final BackblazeBucket? replacement, {
    final bool Function(BackblazeBucket? current)? canWrite,
  }) => _providerCredentialWrites.withResource(() {
    final updated = {..._backblazeBuckets};
    if (replacement == null) {
      updated.remove(serverUuid);
    } else {
      updated[serverUuid] = replacement;
    }
    return _persistProviderResources(
      BNames.backblazeBuckets,
      updated,
      _backblazeBuckets,
      () => _backblazeBuckets = updated,
      const ChangedProviderCredentialUsage(),
      canWrite: canWrite == null
          ? null
          : () => canWrite(_backblazeBuckets[serverUuid]),
    );
  });

  Future<void> clear() async {
    _requireOpen();
    _servers = [];

    await _providerCredentialWrites.withResource(() async {
      _servers.clear();
      _serverProviderTokens.clear();
      _dnsProviderTokens.clear();
      _backupsCredentials.clear();
      _backblazeBuckets.clear();
      _providerCredentialUses.clear();
      await _writes.withResource(() async {
        await _box.clear();
        await _box.compact();
        _providerCredentialStorageUncertain = false;
        _statusStreamController.add(const ClearedModel());
      });
    });
  }

  Future<void> dispose() async {
    await _providerCredentialWrites.close();
    await _writes.close();
    await _statusStreamController.close();
  }

  void init() {
    _serverProviderTokens = _box
        .get(
          BNames.serverProviderTokens,
          defaultValue: <ServerProviderCredential>[],
        )
        .map<ServerProviderCredential>(
          (final e) => e as ServerProviderCredential,
        )
        .toList();
    _dnsProviderTokens = _box
        .get(BNames.dnsProviderTokens, defaultValue: <DnsProviderCredential>[])
        .map<DnsProviderCredential>((final e) => e as DnsProviderCredential)
        .toList();
    _backupsCredentials = _box
        .get(BNames.backupsProviderTokens, defaultValue: <BackupsCredential>[])
        .map<BackupsCredential>((final e) => e as BackupsCredential)
        .toList();
    _servers = _box
        .get(BNames.servers, defaultValue: <Server>[])
        .map<Server>((final e) => e as Server)
        .toList();
    _backblazeBuckets = Map<String, BackblazeBucket>.from(
      _box.get(
            BNames.backblazeBuckets,
            defaultValue: <String, BackblazeBucket>{},
          )
          as Map,
    );

    _statusStreamController.add(const ResourcesModelLoaded());
  }
}

class WizardDataModel {
  final Box _box = Hive.box(BNames.wizardDataBox);

  ServerInstallationWizardData? get serverInstallation => _serverInstallation;

  ServerInstallationWizardData? _serverInstallation;

  Future<void> setServerProviderType(final ServerProviderType provider) async {
    _serverInstallation =
        (_serverInstallation ?? ServerInstallationWizardData.empty()).copyWith(
          serverProviderType: provider,
        );
    await _box.put(BNames.serverInstallationWizardData, _serverInstallation);
  }

  Future<void> setServerProviderKey(final String key) async {
    final updated =
        (_serverInstallation ?? ServerInstallationWizardData.empty()).copyWith(
          serverProviderKey: () => key,
        );
    await _box.put(BNames.serverInstallationWizardData, updated);
    _serverInstallation = updated;
  }

  Future<void> clearServerProviderKey() async {
    _serverInstallation =
        (_serverInstallation ?? ServerInstallationWizardData.empty()).copyWith(
          serverProviderKey: () => null,
        );
    await _box.put(BNames.serverInstallationWizardData, _serverInstallation);
  }

  Future<void> setDnsProviderType(final DnsProviderType provider) async {
    _serverInstallation =
        (_serverInstallation ?? ServerInstallationWizardData.empty()).copyWith(
          dnsProviderType: provider,
        );
    await _box.put(BNames.serverInstallationWizardData, _serverInstallation);
  }

  Future<void> setDnsProviderCredential(
    final DnsProviderCredential credential,
  ) async {
    final updated =
        (_serverInstallation ?? ServerInstallationWizardData.empty()).copyWith(
          dnsProviderType: credential.provider,
          dnsProviderToken: credential.token,
          dnsProviderTokenId: credential.tokenId,
          dnsProviderUrl: credential.url,
          dnsProviderTenant: credential.tenant,
          dnsProviderSecondaryToken: credential.secondaryToken,
        );
    await _box.put(BNames.serverInstallationWizardData, updated);
    _serverInstallation = updated;
  }

  Future<void> setServerTypeIdentifier(final String identifier) async {
    _serverInstallation =
        (_serverInstallation ?? ServerInstallationWizardData.empty()).copyWith(
          serverTypeIdentifier: identifier,
        );
    await _box.put(BNames.serverInstallationWizardData, _serverInstallation);
  }

  Future<void> setServerLocation(final String location) async {
    _serverInstallation =
        (_serverInstallation ?? ServerInstallationWizardData.empty()).copyWith(
          serverLocation: location,
        );
    await _box.put(BNames.serverInstallationWizardData, _serverInstallation);
  }

  Future<void> moveServerTypeToServerDetails() async {
    final details = _serverInstallation?.serverDetails;
    if (details != null) {
      if (_serverInstallation?.serverTypeIdentifier != null &&
          _serverInstallation?.serverLocation != null) {
        _serverInstallation = _serverInstallation?.copyWith(
          serverDetails: () => details.copyWith(
            serverType: _serverInstallation?.serverTypeIdentifier,
            serverLocation: _serverInstallation?.serverLocation,
          ),
        );
        await _box.put(
          BNames.serverInstallationWizardData,
          _serverInstallation,
        );
      }
    }
  }

  Future<void> setServerDetails(final ServerHostingDetails details) async {
    final detailsWithServerType = details.copyWith(
      serverLocation: _serverInstallation?.serverLocation,
      serverType: _serverInstallation?.serverTypeIdentifier,
    );
    _serverInstallation =
        (_serverInstallation ?? ServerInstallationWizardData.empty()).copyWith(
          serverDetails: () => detailsWithServerType,
        );
    await _box.put(BNames.serverInstallationWizardData, _serverInstallation);
  }

  Future<void> deleteServerDetails() async {
    _serverInstallation =
        (_serverInstallation ?? ServerInstallationWizardData.empty()).copyWith(
          serverDetails: () => null,
        );
    await _box.put(BNames.serverInstallationWizardData, _serverInstallation);
  }

  Future<void> setServerDomain(final ServerDomain domain) async {
    _serverInstallation =
        (_serverInstallation ?? ServerInstallationWizardData.empty()).copyWith(
          serverDomain: () => domain,
        );
    await _box.put(BNames.serverInstallationWizardData, _serverInstallation);
  }

  Future<void> deleteServerDomain() async {
    _serverInstallation =
        (_serverInstallation ?? ServerInstallationWizardData.empty()).copyWith(
          serverDomain: () => null,
        );
    await _box.put(BNames.serverInstallationWizardData, _serverInstallation);
  }

  Future<void> setIsServerStarted({required final bool isStarted}) async {
    _serverInstallation =
        (_serverInstallation ?? ServerInstallationWizardData.empty()).copyWith(
          isServerStarted: isStarted,
        );
    await _box.put(BNames.serverInstallationWizardData, _serverInstallation);
  }

  Future<void> setIsCertificateVerified({
    required final bool isVerified,
  }) async {
    _serverInstallation =
        (_serverInstallation ?? ServerInstallationWizardData.empty()).copyWith(
          isCertificateVerified: isVerified,
        );
    await _box.put(BNames.serverInstallationWizardData, _serverInstallation);
  }

  Future<void> setIsServerRebooted({required final bool isRebooted}) async {
    _serverInstallation =
        (_serverInstallation ?? ServerInstallationWizardData.empty()).copyWith(
          isServerRebooted: isRebooted,
        );
    await _box.put(BNames.serverInstallationWizardData, _serverInstallation);
  }

  Future<void> setRootUser(final User user) async {
    _serverInstallation =
        (_serverInstallation ?? ServerInstallationWizardData.empty()).copyWith(
          rootUser: user,
        );
    await _box.put(BNames.serverInstallationWizardData, _serverInstallation);
  }

  Future<void> setIsRecoveringServer({required final bool isRecovering}) async {
    _serverInstallation =
        (_serverInstallation ?? ServerInstallationWizardData.empty()).copyWith(
          isRecoveringServer: isRecovering,
        );
    await _box.put(BNames.serverInstallationWizardData, _serverInstallation);
  }

  Future<void> clearServerInstallation() async {
    await _box.delete(BNames.serverInstallationWizardData);
    _serverInstallation = null;
  }

  Future<void> clear() async {
    await _box.clear();
    await _box.compact();
    _serverInstallation = null;
  }

  void init() {
    _serverInstallation = _box.get(
      BNames.serverInstallationWizardData,
      defaultValue: null,
    );
  }
}
