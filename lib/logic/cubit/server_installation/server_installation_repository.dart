import 'dart:async';
import 'dart:io';

import 'package:hive_ce/hive.dart';
import 'package:pub_semver/pub_semver.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/config/hive_config.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/graphql_transport.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/server_api/server_api.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/server_api/server_mutation_result.dart';
import 'package:selfprivacy/logic/connection/server_connection_hub.dart';
import 'package:selfprivacy/logic/cubit/server_installation/server_installation_cubit.dart';
import 'package:selfprivacy/logic/get_it/resources_model.dart';
import 'package:selfprivacy/logic/models/hive/dns_provider_credential.dart';
import 'package:selfprivacy/logic/models/hive/provider_credentials.dart';
import 'package:selfprivacy/logic/models/hive/server.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/hive/server_provider_credential.dart';
import 'package:selfprivacy/logic/models/hive/wizards_data/server_installation_wizard_data.dart';
import 'package:selfprivacy/logic/models/json/device_token.dart';
import 'package:selfprivacy/logic/models/json/dns_records.dart';
import 'package:selfprivacy/logic/models/server_basic_info.dart';
import 'package:selfprivacy/logic/models/server_type.dart';
import 'package:selfprivacy/logic/providers/dns_providers/dns_provider.dart';
import 'package:selfprivacy/logic/providers/dns_providers/dns_provider_factory.dart';
import 'package:selfprivacy/logic/providers/provider_settings.dart';
import 'package:selfprivacy/logic/providers/providers_controller.dart';
import 'package:selfprivacy/logic/providers/resolve_provider_credentials.dart';
import 'package:selfprivacy/utils/network_utils.dart';
import 'package:selfprivacy/utils/platform_adapter.dart';
import 'package:selfprivacy/utils/server_mutation_feedback.dart';

class IpNotFoundException implements Exception {
  IpNotFoundException(this.message);
  final String message;
}

class ServerAuthorizationException implements Exception {
  ServerAuthorizationException(this.message);
  final String message;
}

typedef ServerApiFactory = ServerApi Function({
  required GraphQLDomainProvider domainProvider,
  GraphQLTokenProvider? tokenProvider,
});

ServerApi _createServerApi({
  required GraphQLDomainProvider domainProvider,
  GraphQLTokenProvider? tokenProvider,
}) => ServerApi(
  transport: createGraphQLTransport(
    domainProvider: domainProvider,
    tokenProvider: tokenProvider,
  ),
);

typedef DeviceNameProvider = Future<String> Function();

class ServerInstallationRepository {
  ServerInstallationRepository({
    ServerApiFactory? serverApi,
    DeviceNameProvider? deviceName,
    DnsProvider? dnsProvider,
  }) : _serverApi = serverApi ?? _createServerApi,
       _dnsProvider = dnsProvider,
       _deviceName = deviceName ?? (() => PlatformAdapter.deviceName);

  final ServerApiFactory _serverApi;
  final DeviceNameProvider _deviceName;
  final DnsProvider? _dnsProvider;

  Box box = Hive.box(BNames.serverInstallationBox);

  Future<ServerInstallationState> load() async {
    final resources = getIt<ResourcesModel>();
    final wizardData = getIt<WizardDataModel>().serverInstallation;
    if (wizardData == null) {
      final server = resources.servers.firstOrNull;
      if (server == null) {
        _initProviders();
        return ServerInstallationNotFinished.fromWizardData(
          ServerInstallationWizardData.empty(),
        );
      }
      final hosting = hostingCredentialFor(
        server,
        resources.serverProviderCredentials,
      );
      final dns = dnsCredentialFor(server, resources.dnsProviderCredentials);
      _initProviders(
        serverProvider: server.hostingDetails.provider,
        hostingToken: hosting?.bearerToken,
        dnsProvider: server.domain.provider,
        dnsCredential: dns,
      );
      return ServerInstallationFinished(
        providerApiToken: hosting?.bearerToken,
        serverTypeIdentificator: server.hostingDetails.serverType,
        dnsApiCredential: dns,
        serverDomain: server.domain,
        serverDetails: server.hostingDetails,
        serverLocation: server.hostingDetails.serverLocation,
      );
    }

    final dnsCredential = wizardData.dnsProviderCredential;
    _initProviders(
      serverProvider: wizardData.serverProviderType,
      hostingToken: wizardData.serverProviderKey,
      dnsProvider: wizardData.dnsProviderType,
      dnsCredential: dnsCredential,
    );

    final domain = wizardData.serverDomain;
    if (wizardData.isRecoveringServer && domain != null) {
      return ServerInstallationRecovery(
        providerApiToken: wizardData.serverProviderKey,
        dnsApiCredential: dnsCredential,
        serverDomain: domain,
        serverTypeIdentificator: wizardData.serverTypeIdentifier,
        serverLocation: wizardData.serverLocation,
        serverDetails: wizardData.serverDetails,
        currentStep: _getCurrentRecoveryStep(
          wizardData.serverProviderKey,
          domain,
          wizardData.serverDetails,
        ),
        recoveryCapabilities: await getRecoveryCapabilities(domain),
      );
    }

    return ServerInstallationNotFinished.fromWizardData(wizardData);
  }

  void _initProviders({
    ServerProviderType? serverProvider,
    String? hostingToken,
    DnsProviderType? dnsProvider,
    DnsProviderCredential? dnsCredential,
  }) {
    if (serverProvider case final provider? when provider.isSpecified) {
      ProvidersController.initServerProvider(
        ServerProviderSettings(
          provider: provider,
          credentials: hostingToken == null
              ? null
              : BearerTokenCredential(token: hostingToken),
        ),
      );
    } else {
      ProvidersController.clearServerProvider();
    }
    if (dnsProvider case final provider? when provider.isSpecified) {
      ProvidersController.initDnsProvider(
        DnsProviderSettings(
          provider: provider,
          isAuthorized: dnsCredential != null,
          token: dnsCredential?.token,
          tokenId: dnsCredential?.tokenId,
          url: dnsCredential?.url,
          tenant: dnsCredential?.tenant,
          secondaryToken: dnsCredential?.secondaryToken,
        ),
      );
    } else {
      ProvidersController.clearDnsProvider();
    }
  }

  RecoveryStep _getCurrentRecoveryStep(
    String? serverProviderToken,
    ServerDomain serverDomain,
    ServerHostingDetails? serverDetails,
  ) {
    if (serverDetails == null) {
      return RecoveryStep.selecting;
    }

    if (serverProviderToken == null) {
      return RecoveryStep.serverProviderToken;
    }

    if (serverDetails.serverLocation == null) {
      return RecoveryStep.serverSelection;
    }

    return RecoveryStep.dnsProviderToken;
  }

  Future<void> clearAppConfig() async {
    getIt<ServerConnectionHub>().clear();
    await box.clear();
    await getIt<ResourcesModel>().clear();
    await getIt<WizardDataModel>().clear();
  }

  Future<ServerHostingDetails> startServer(ServerHostingDetails server) async {
    final providerId = server.providerId;
    if (providerId == null) {
      return server;
    }
    final result = await ProvidersController.currentServerProvider!.powerOn(
      providerId,
    );

    if (result.success && result.data != null) {
      server.copyWith(startTime: result.data);
    }

    return server;
  }

  Future<GenericResult<bool>> validateDnsToken(
    DnsProviderCredential credential,
    String domain,
  ) async {
    final provider =
        _dnsProvider ??
        DnsProviderFactory.createDnsProviderInterface(
          DnsProviderSettings(
            provider: credential.provider,
            token: credential.token,
            tokenId: credential.tokenId,
            url: credential.url,
            tenant: credential.tenant,
            secondaryToken: credential.secondaryToken,
            isAuthorized: true,
          ),
        );
    final result = await provider.tryInitApiByToken(credential);
    if (!result.success || !result.data) {
      return result;
    }
    final domainResult = await provider.domainList();
    return GenericResult(
      success: domainResult.success,
      data:
          domainResult.success &&
          domainResult.data.any(
            (serverDomain) => serverDomain.domainName == domain,
          ),
      code: domainResult.code,
      message: domainResult.success ? null : domainResult.message,
    );
  }

  Future<void> createDkimRecord(ServerDomain domain) async {
    final ServerApi api = _serverApi(
      domainProvider: () => domain.domainName,
      tokenProvider: () =>
          getIt<WizardDataModel>().serverInstallation!.serverDetails!.apiToken,
    );

    final DnsRecord record = extractDkimRecord(
      await api.getDnsRecords() ?? [],
    )!;

    final result =
        await (_dnsProvider ?? ProvidersController.currentDnsProvider!)
            .setDnsRecord(record, domain);
    if (!result.success) {
      throw StateError('DNS provider did not confirm DKIM creation.');
    }
  }

  Future<bool> isHttpServerWorking() {
    final ServerApi api = _serverApi(
      domainProvider: () =>
          getIt<WizardDataModel>().serverInstallation!.serverDomain!.domainName,
      tokenProvider: () =>
          getIt<WizardDataModel>().serverInstallation!.serverDetails!.apiToken,
    );
    return api.isHttpServerWorking();
  }

  Future<ServerProbeResult> probeServer() {
    final ServerApi api = _serverApi(
      domainProvider: () =>
          getIt<WizardDataModel>().serverInstallation!.serverDomain!.domainName,
    );
    return api.probe();
  }

  Future<ServerMutationResult<void>> restart() async {
    final result = await _serverApi(
      domainProvider: () =>
          getIt<WizardDataModel>().serverInstallation!.serverDomain!.domainName,
      tokenProvider: () =>
          getIt<WizardDataModel>().serverInstallation!.serverDetails!.apiToken,
    ).reboot();

    return result;
  }

  Future<ServerHostingDetails> powerOn() =>
      startServer(getIt<ResourcesModel>().servers.first.hostingDetails);

  Future<ServerRecoveryCapabilities> getRecoveryCapabilities(
    ServerDomain serverDomain,
  ) async {
    final ServerApi serverApi = _serverApi(
      domainProvider: () => serverDomain.domainName,
    );
    final String? serverApiVersion = await serverApi.getApiVersion();
    if (serverApiVersion == null) {
      return ServerRecoveryCapabilities.none;
    }
    try {
      final Version parsedVersion = Version.parse(serverApiVersion);
      if (!VersionConstraint.parse('>=1.2.0').allows(parsedVersion)) {
        return ServerRecoveryCapabilities.legacy;
      }
      return ServerRecoveryCapabilities.loginTokens;
    } on FormatException {
      return ServerRecoveryCapabilities.none;
    }
  }

  Future<String> getServerIpFromDomain(ServerDomain serverDomain) async {
    String? domain;
    await InternetAddress.lookup(serverDomain.domainName).then((records) {
      for (final record in records) {
        domain = record.address;
      }
    });
    if (domain == null || domain!.isEmpty) {
      throw IpNotFoundException('No IP found for domain $serverDomain');
    }
    return domain!;
  }

  Future<ServerHostingDetails> authorizeByNewDeviceKey(
    ServerDomain serverDomain,
    String newDeviceKey,
    ServerRecoveryCapabilities recoveryCapabilities,
  ) async {
    final ServerApi serverApi = _serverApi(
      domainProvider: () => serverDomain.domainName,
    );
    final String serverIp = await getServerIpFromDomain(serverDomain);
    final result = await serverApi.authorizeDevice(
      DeviceToken(device: await _deviceName(), token: newDeviceKey),
    );

    final secret = result.confirmedSecret;
    if (secret != null) {
      return ServerHostingDetails(
        apiToken: secret,
        apiTokenRotatedAt: DateTime.now(),
        volume: ServerProviderVolume(
          id: null,
          name: '',
          sizeByte: 0,
          serverId: null,
          linuxDevice: '',
        ),
        provider: ServerProviderType.unknown,
        providerId: null,
        ip4: serverIp,
        startTime: null,
        createTime: null,
      );
    }

    throw ServerAuthorizationException(
      serverMutationMessage(result, sensitive: true),
    );
  }

  Future<ServerHostingDetails> authorizeByRecoveryKey(
    ServerDomain serverDomain,
    String recoveryKey,
    ServerRecoveryCapabilities recoveryCapabilities,
  ) async {
    final ServerApi serverApi = _serverApi(
      domainProvider: () => serverDomain.domainName,
    );
    final String serverIp = await getServerIpFromDomain(serverDomain);
    final result = await serverApi.useRecoveryToken(
      DeviceToken(device: await _deviceName(), token: recoveryKey),
    );

    final secret = result.confirmedSecret;
    if (secret != null) {
      return ServerHostingDetails(
        apiToken: secret,
        apiTokenRotatedAt: DateTime.now(),
        volume: ServerProviderVolume(
          id: null,
          name: '',
          sizeByte: 0,
          serverId: null,
          linuxDevice: '',
        ),
        provider: ServerProviderType.unknown,
        providerId: null,
        ip4: serverIp,
        startTime: null,
        createTime: null,
      );
    }

    throw ServerAuthorizationException(
      serverMutationMessage(result, sensitive: true),
    );
  }

  Future<ServerHostingDetails> authorizeByApiToken(
    ServerDomain serverDomain,
    String apiToken,
    ServerRecoveryCapabilities recoveryCapabilities,
  ) async {
    final ServerApi serverApi = _serverApi(
      domainProvider: () => serverDomain.domainName,
      tokenProvider: () => apiToken,
    );
    final String serverIp = await getServerIpFromDomain(serverDomain);
    if (recoveryCapabilities == ServerRecoveryCapabilities.legacy) {
      if (await serverApi.isHttpServerWorking()) {
        return ServerHostingDetails(
          apiToken: apiToken,
          volume: ServerProviderVolume(
            id: null,
            name: '',
            serverId: null,
            sizeByte: 0,
            linuxDevice: '',
          ),
          provider: ServerProviderType.unknown,
          providerId: null,
          ip4: serverIp,
          startTime: null,
          createTime: null,
        );
      } else {
        throw ServerAuthorizationException(
          "Couldn't connect to server with this token",
        );
      }
    }
    final deviceAuthKey = await serverApi.createDeviceToken();
    final deviceKey = deviceAuthKey.confirmedSecret;
    if (deviceKey == null) {
      throw ServerAuthorizationException(
        serverMutationMessage(deviceAuthKey, sensitive: true),
      );
    }
    final result = await serverApi.authorizeDevice(
      DeviceToken(device: await _deviceName(), token: deviceKey),
    );

    final secret = result.confirmedSecret;
    if (secret != null) {
      return ServerHostingDetails(
        apiToken: secret,
        apiTokenRotatedAt: DateTime.now(),
        volume: ServerProviderVolume(
          id: null,
          name: '',
          sizeByte: 0,
          serverId: null,
          linuxDevice: '',
        ),
        provider: ServerProviderType.unknown,
        providerId: null,
        ip4: serverIp,
        startTime: null,
        createTime: null,
      );
    }

    throw ServerAuthorizationException(
      serverMutationMessage(result, sensitive: true),
    );
  }

  Future<List<ServerBasicInfo>> getServersOnProviderAccount() async =>
      (await ProvidersController.currentServerProvider!.getServers()).data;

  Future<void> saveServerDetails(ServerHostingDetails serverDetails) async {
    await getIt<WizardDataModel>().setServerDetails(serverDetails);
  }

  Future<void> deleteServerDetails() async {
    await getIt<WizardDataModel>().deleteServerDetails();
  }

  Future<void> saveServerProviderType(ServerProviderType type) async {
    await getIt<WizardDataModel>().setServerProviderType(type);
  }

  Future<void> saveDnsProviderType(DnsProviderType type) async {
    await getIt<WizardDataModel>().setDnsProviderType(type);
  }

  Future<void> saveServerProviderKey(String key) async {
    final wizard = getIt<WizardDataModel>();
    await getIt<ResourcesModel>().addServerProviderToken(
      ServerProviderCredential.create(
        tokenId: null,
        credentials: BearerTokenCredential(token: key),
        provider: wizard.serverInstallation!.serverProviderType!,
        associatedServerUuids: [],
      ),
      prepareInstallation: () => wizard.setServerProviderKey(key),
    );
    ProvidersController.initServerProvider(
      ServerProviderSettings(
        provider:
            getIt<WizardDataModel>().serverInstallation!.serverProviderType!,
        credentials: BearerTokenCredential(token: key),
      ),
    );
  }

  Future<void> clearServerProviderKey() async {
    await getIt<WizardDataModel>().clearServerProviderKey();
  }

  Future<void> saveServerType(ServerType serverType) async {
    await getIt<WizardDataModel>().setServerTypeIdentifier(
      serverType.identifier,
    );
    await getIt<WizardDataModel>().setServerLocation(
      serverType.location.identifier,
    );
  }

  Future<void> setDnsApiToken(DnsProviderCredential credential) async {
    await getIt<ResourcesModel>().addDnsProviderToken(
      credential,
      prepareInstallation: () =>
          getIt<WizardDataModel>().setDnsProviderCredential(credential),
    );
    ProvidersController.initDnsProvider(
      DnsProviderSettings(
        provider: getIt<WizardDataModel>().serverInstallation!.dnsProviderType!,
        token: credential.token,
        tokenId: credential.tokenId,
        url: credential.url,
        tenant: credential.tenant,
        secondaryToken: credential.secondaryToken,
        isAuthorized: true,
      ),
    );
  }

  Future<void> saveDomain(ServerDomain serverDomain) async {
    await getIt<WizardDataModel>().setServerDomain(serverDomain);
  }

  Future<void> deleteDomain() async {
    await getIt<WizardDataModel>().deleteServerDomain();
  }

  Future<void> saveIsServerStarted({required bool serverStarted}) async {
    await getIt<WizardDataModel>().setIsServerStarted(isStarted: serverStarted);
  }

  Future<void> saveIsCertificateVerified({
    required bool certificateVerified,
  }) async {
    await getIt<WizardDataModel>().setIsCertificateVerified(
      isVerified: certificateVerified,
    );
  }

  Future<void> saveIsServerRebooted({required bool serverRebooted}) async {
    await getIt<WizardDataModel>().setIsServerRebooted(
      isRebooted: serverRebooted,
    );
  }

  Future<void> saveIsRecoveringServer({
    required bool isRecoveringServer,
  }) async {
    await getIt<WizardDataModel>().setIsRecoveringServer(
      isRecovering: isRecoveringServer,
    );
  }

  Future<void> saveHasFinalChecked({required bool finalCheckCompleted}) async {
    // We are finished here. Time to save the state and finish the wizard
    // TODO(inex): A lot of null checks are skipped here. Implication that every value exists might become false in the future.
    // TODO(inex): We would actually want to handle token creation elsewhere.
    await getIt<WizardDataModel>().moveServerTypeToServerDetails();
    final ServerInstallationWizardData wizardData =
        getIt<WizardDataModel>().serverInstallation!;
    final server = Server.create(
      hostingDetails: wizardData.serverDetails!,
      domain: wizardData.serverDomain!,
    );
    await getIt<ResourcesModel>().addServer(server);
    if (wizardData.serverProviderKey != null) {
      final serverProviderCredential = getIt<ResourcesModel>()
          .serverProviderCredentials
          .firstWhere(
            (credential) =>
                (!wizardData.serverProviderType.isSpecified ||
                    credential.provider == wizardData.serverProviderType) &&
                credential.bearerToken == wizardData.serverProviderKey,
          );
      await getIt<ResourcesModel>().associateServerWithCredential(
        server.uuid,
        serverProviderCredential.uuid,
      );
    }
    if (wizardData.dnsProviderToken != null) {
      await getIt<ResourcesModel>().associateDomainWithCredential(
        wizardData.serverDomain!.domainName,
        wizardData.dnsProviderCredential!,
      );
    }
    await getIt<WizardDataModel>().clearServerInstallation();
  }
}
