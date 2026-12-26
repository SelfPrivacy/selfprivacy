import 'package:flutter/services.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:selfprivacy/logic/models/hive/backblaze_bucket.dart';
import 'package:selfprivacy/logic/models/hive/backups_credential.dart';
import 'package:selfprivacy/logic/models/hive/dns_provider_credential.dart';
import 'package:selfprivacy/logic/models/hive/provider_credentials.dart';
import 'package:selfprivacy/logic/models/hive/server.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/hive/server_provider_credential.dart';
import 'package:selfprivacy/logic/models/hive/user.dart';
import 'package:selfprivacy/logic/models/hive/wizards_data/server_installation_wizard_data.dart';
import 'package:selfprivacy/utils/platform_adapter.dart';
import 'package:selfprivacy/utils/secure_storage.dart';
import 'package:uuid/uuid.dart';

class HiveConfig {
  /// bump on schema changes
  static const version = 5;

  static Future<void> init() async {
    final String? storagePath = PlatformAdapter.storagePath;

    // Use a custom path if available, let Flutter to decide automatically if not
    if (storagePath != null) {
      Hive.init(storagePath);
    } else {
      await Hive.initFlutter();
    }

    registerAdapters();
    await decryptBoxes();
    await performMigrations();
  }

  static void registerAdapters() {
    Hive
      ..registerAdapter(UserAdapter())
      ..registerAdapter(ServerHostingDetailsAdapter())
      ..registerAdapter(ServerDomainAdapter())
      ..registerAdapter(BackupsCredentialAdapter())
      ..registerAdapter(ServerProviderVolumeAdapter())
      ..registerAdapter(BackblazeBucketAdapter())
      ..registerAdapter(BearerTokenCredentialAdapter())
      ..registerAdapter(ServerProviderCredentialAdapter())
      ..registerAdapter(DnsProviderCredentialAdapter())
      ..registerAdapter(ServerAdapter())
      ..registerAdapter(DnsProviderTypeAdapter())
      ..registerAdapter(ServerProviderTypeAdapter())
      ..registerAdapter(UserTypeAdapter())
      ..registerAdapter(BackupsProviderTypeAdapter())
      ..registerAdapter(ServerInstallationWizardDataAdapter());
  }

  static Future<HiveAesCipher> getCipher() async {
    List<int>? key = await SecureStorage.getKey();
    if (key == null) {
      if (await _encryptedBoxesExist()) {
        throw PlatformException(
          code: 'hive_key_missing_with_data',
          message:
              "The device's secure storage lost the encryption key that "
              'protects this app’s data. The data is still on disk but can '
              'no longer be decrypted.',
        );
      }
      key = Hive.generateSecureKey();
      await SecureStorage.setKey(key);
    }
    return HiveAesCipher(key);
  }

  static Future<bool> _encryptedBoxesExist() async =>
      await Hive.boxExists(BNames.serverInstallationBox) ||
      await Hive.boxExists(BNames.resourcesBox) ||
      await Hive.boxExists(BNames.wizardDataBox) ||
      await Hive.boxExists(BNames.wizardRunsBox);

  static Future<void> decryptBoxes() async {
    // load encrypted boxes into memory
    final HiveAesCipher cipher = await getCipher();

    try {
      await Hive.openBox(
        BNames.serverInstallationBox,
        encryptionCipher: cipher,
      );
      await Hive.openBox(BNames.resourcesBox, encryptionCipher: cipher);
      await Hive.openBox(BNames.wizardDataBox, encryptionCipher: cipher);
      await Hive.openBox(BNames.wizardRunsBox, encryptionCipher: cipher);
    } on HiveError {
      await Hive.close();
      throw PlatformException(
        code: 'hive_box_unreadable',
        message:
            'Could not open encrypted data. The key may be incorrect or the '
            'data may be damaged.',
      );
    }
  }

  // migrations

  static Future<void> performMigrations() async {
    // perform migration check
    final localSettingsBox = await Hive.openBox(BNames.appSettingsBox);

    // if it is an initial app launch, we do not need to perform any migrations
    final int savedVersion = localSettingsBox.isEmpty
        ? version
        // if box was initialized, but database version was not introduced in
        // it yet, it means that we have initial value
        : await localSettingsBox.get(BNames.databaseVersion, defaultValue: 1);

    /// launch migrations based on version
    if (savedVersion < version) {
      if (savedVersion < 2) {
        await migrateFrom1To2();
      }
      if (savedVersion < 3) {
        await migrateFrom2To3(localSettingsBox);
      }
      if (savedVersion < 4) {
        await migrateFrom3To4();
      }
      if (savedVersion < 5) {
        await migrateFrom4To5();
      }
    }

    /// update saved version after successfull migrations
    await localSettingsBox.put(BNames.databaseVersion, version);
  }

  /// introduce and populate resourcesBox
  static Future<void> migrateFrom1To2() async {
    final Box resourcesBox = Hive.box(BNames.resourcesBox);
    if (resourcesBox.isEmpty) {
      final Box serverInstallationBox = Hive.box(BNames.serverInstallationBox);

      final ServerHostingDetails? serverDetails = serverInstallationBox.get(
        BNames.serverDetails,
      );

      // move server provider config

      final ServerProviderType? serverProvider =
          serverInstallationBox.get(BNames.serverProvider) ??
          serverDetails?.provider;
      final String? serverProviderKey = serverInstallationBox.get(
        BNames.hetznerKey,
      );

      if (serverProviderKey != null && serverProvider.isSpecified) {
        final ServerProviderCredential serverProviderCredential =
            ServerProviderCredential.create(
              tokenId: null,
              credentials: BearerTokenCredential(token: serverProviderKey),
              provider: serverProvider!,
              associatedServerUuids: [],
              legacyAssociatedServerIds: [
                if (serverDetails?.legacyProviderId != null)
                  serverDetails!.legacyProviderId!,
              ],
            );

        await resourcesBox.put(BNames.serverProviderTokens, [
          serverProviderCredential,
        ]);
      }

      final String? serverLocation = serverInstallationBox.get(
        BNames.serverLocation,
      );
      final String? serverType = serverInstallationBox.get(
        BNames.serverTypeIdentifier,
      );
      final ServerDomain? serverDomain = serverInstallationBox.get(
        BNames.serverDomain,
      );

      if (serverDetails != null && serverDomain != null) {
        await resourcesBox.put(BNames.servers, [
          Server.create(
            domain: serverDomain,
            hostingDetails: serverDetails.copyWith(
              serverLocation: serverLocation,
              serverType: serverType,
            ),
          ),
        ]);
      }

      // move dns config
      final String? dnsProviderKey = serverInstallationBox.get(
        BNames.cloudFlareKey,
      );
      final DnsProviderType? dnsProvider =
          serverInstallationBox.get(BNames.dnsProvider) ??
          serverDomain?.provider;

      if (dnsProviderKey != null && dnsProvider.isSpecified) {
        final DnsProviderCredential dnsProviderCredential =
            DnsProviderCredential.create(
              token: dnsProviderKey,
              provider: dnsProvider!,
              associatedDomainNames: [
                if (serverDomain != null) serverDomain.domainName,
              ],
            );

        await resourcesBox.put(BNames.dnsProviderTokens, [
          dnsProviderCredential,
        ]);
      }

      // move backblaze (backups) config
      final BackupsCredential? backblazeCredential = serverInstallationBox.get(
        BNames.backblazeCredential,
      );
      final BackblazeBucket? backblazeBucket = serverInstallationBox.get(
        BNames.backblazeBucket,
      );

      if (backblazeCredential != null) {
        await resourcesBox.put(BNames.backupsProviderTokens, [
          backblazeCredential,
        ]);
      }

      if (backblazeBucket != null) {
        await resourcesBox.put(BNames.backblazeBucket, backblazeBucket);
      }
    }
  }

  static Future<void> migrateFrom4To5() async {
    ServerHostingDetails migrateDetails(final ServerHostingDetails details) {
      final volume = details.volume;
      final String? id =
          volume.id ??
          switch (details.provider) {
            ServerProviderType.hetzner => switch (volume.legacyId) {
              final id? when id > 0 => id.toString(),
              _ => null,
            },
            ServerProviderType.digitalOcean => switch (volume.legacyUuid) {
              final uuid? when uuid.trim().isNotEmpty => uuid,
              _ => null,
            },
            ServerProviderType.unknown => null,
          };
      return details.copyWith(
        volume: ServerProviderVolume(
          id: id,
          legacyId: volume.legacyId,
          legacyUuid: volume.legacyUuid,
          name: volume.name,
          sizeByte: volume.sizeByte,
          serverId: volume.serverId,
          legacyServerId: volume.legacyServerId,
          linuxDevice: volume.linuxDevice,
          location: volume.location,
        ),
      );
    }

    final resources = Hive.box(BNames.resourcesBox);
    final servers = List<Server>.from(
      resources.get(BNames.servers, defaultValue: <Server>[]) as List,
    );
    await resources.put(BNames.servers, [
      for (final server in servers)
        Server(
          uuid: server.uuid,
          domain: server.domain,
          hostingDetails: migrateDetails(server.hostingDetails),
        ),
    ]);
    final wizard = await Hive.openBox(BNames.wizardDataBox);
    final draft =
        wizard.get(BNames.serverInstallationWizardData)
            as ServerInstallationWizardData?;
    if (draft?.serverDetails case final details?) {
      await wizard.put(
        BNames.serverInstallationWizardData,
        draft!.copyWith(serverDetails: () => migrateDetails(details)),
      );
    }
    await resources.flush();
    await wizard.flush();
  }

  static Future<void> migrateFrom3To4() async {
    final resources = Hive.box(BNames.resourcesBox);
    final legacy = resources.get(BNames.backblazeBucket) as BackblazeBucket?;
    final servers = List<Server>.from(
      resources.get(BNames.servers, defaultValue: <Server>[]) as List,
    );
    if (legacy == null || servers.isEmpty) {
      return;
    }
    final buckets = Map<String, BackblazeBucket>.from(
      resources.get(
            BNames.backblazeBuckets,
            defaultValue: <String, BackblazeBucket>{},
          )
          as Map,
    )..putIfAbsent(servers.first.uuid, () => legacy);
    await resources.put(BNames.backblazeBuckets, buckets);
    await resources.flush();
  }

  static Future<void> migrateFrom2To3(
    final Box<dynamic> localSettingsBox,
  ) async {
    final Box<dynamic> resourcesBox = Hive.box(BNames.resourcesBox);
    final servers = List<Server>.from(
      resourcesBox.get(BNames.servers, defaultValue: <Server>[])
          as List<dynamic>,
    );
    final legacyServerUuids = <int, String>{};
    final migratedServers = servers.map((final server) {
      final serverUuid = server.uuid.isEmpty ? const Uuid().v4() : server.uuid;
      final hostingDetails = server.hostingDetails;
      final legacyProviderId =
          hostingDetails.legacyProviderId ??
          int.tryParse(hostingDetails.providerId ?? '');
      if (legacyProviderId != null) {
        legacyServerUuids[legacyProviderId] = serverUuid;
      }
      final volume = hostingDetails.volume;
      return Server(
        uuid: serverUuid,
        domain: server.domain,
        hostingDetails: ServerHostingDetails(
          ip4: hostingDetails.ip4,
          providerId: hostingDetails.providerId ?? legacyProviderId?.toString(),
          createTime: hostingDetails.createTime,
          volume: ServerProviderVolume(
            id: volume.id,
            legacyId: volume.legacyId,
            name: volume.name,
            sizeByte: volume.sizeByte,
            serverId: volume.serverId ?? volume.legacyServerId?.toString(),
            linuxDevice: volume.linuxDevice,
            legacyUuid: volume.legacyUuid,
            location: volume.location,
          ),
          apiToken: hostingDetails.apiToken,
          provider: hostingDetails.provider,
          serverLocation: hostingDetails.serverLocation,
          serverType: hostingDetails.serverType,
          startTime: hostingDetails.startTime,
          apiTokenRotatedAt: hostingDetails.apiTokenRotatedAt,
        ),
      );
    }).toList();
    await resourcesBox.put(BNames.servers, migratedServers);

    final serverCredentials = List<ServerProviderCredential>.from(
      resourcesBox.get(
            BNames.serverProviderTokens,
            defaultValue: <ServerProviderCredential>[],
          )
          as List<dynamic>,
    );
    final migratedServerCredentials = serverCredentials.map((final credential) {
      final associatedServerUuids = <String>{
        ...credential.associatedServerUuids,
        for (final legacyId in credential.legacyAssociatedServerIds)
          ?legacyServerUuids[legacyId],
      }.toList();
      return ServerProviderCredential(
        uuid: credential.uuid.isEmpty ? const Uuid().v4() : credential.uuid,
        tokenId: credential.tokenId,
        credentials:
            credential.credentials ??
            switch (credential.legacyToken) {
              final token? => BearerTokenCredential(token: token),
              null => null,
            },
        provider: credential.provider,
        associatedServerUuids: associatedServerUuids,
      );
    }).toList();
    await resourcesBox.put(
      BNames.serverProviderTokens,
      migratedServerCredentials,
    );

    final dnsCredentials = List<DnsProviderCredential>.from(
      resourcesBox.get(
            BNames.dnsProviderTokens,
            defaultValue: <DnsProviderCredential>[],
          )
          as List<dynamic>,
    );
    await resourcesBox.put(
      BNames.dnsProviderTokens,
      dnsCredentials.map((final credential) {
        if (credential.uuid.isNotEmpty) {
          return credential;
        }
        return DnsProviderCredential(
          uuid: const Uuid().v4(),
          token: credential.token,
          provider: credential.provider,
          associatedDomainNames: credential.associatedDomainNames,
          tokenId: credential.tokenId,
          url: credential.url,
          tenant: credential.tenant,
          secondaryToken: credential.secondaryToken,
        );
      }).toList(),
    );

    final backupsCredentials = List<BackupsCredential>.from(
      resourcesBox.get(
            BNames.backupsProviderTokens,
            defaultValue: <BackupsCredential>[],
          )
          as List<dynamic>,
    );
    await resourcesBox.put(
      BNames.backupsProviderTokens,
      backupsCredentials.map((final credential) {
        if (credential.uuid.isNotEmpty) {
          return credential;
        }
        return BackupsCredential(
          uuid: const Uuid().v4(),
          keyId: credential.keyId,
          applicationKey: credential.applicationKey,
          provider: credential.provider,
        );
      }).toList(),
    );

    if (localSettingsBox.get(BNames.activeServerUuid) == null &&
        migratedServers.isNotEmpty) {
      await localSettingsBox.put(
        BNames.activeServerUuid,
        migratedServers.first.uuid,
      );
    }
  }
}

/// Mappings for the different boxes and their keys
class BNames {
  /// App settings box. Contains app settings like [darkThemeModeOn], [shouldShowOnboarding]
  static String appSettingsBox = 'appSettings';

  /// An integer with last saved version of the database
  static String databaseVersion = 'databaseVersion';

  /// A boolean field of [appSettingsBox] box.
  static String darkThemeModeOn = 'isDarkModeOn';

  /// A boolean field of [appSettingsBox] box.
  static String systemThemeModeOn = 'isAutoDarkModeOn';

  /// A boolean field of [appSettingsBox] box.
  static String shouldShowOnboarding = 'isOnboardingShowing';

  /// A string field
  static String appLocale = 'appLocale';

  /// A boolean field of [appSettingsBox] box.
  static String stagingAcme = 'stagingAcme';

  /// A boolean field of [appSettingsBox] box.
  static String automaticGraphqlTokenRefresh = 'automaticGraphqlTokenRefresh';

  /// A server UUID field of [appSettingsBox] box.
  static String activeServerUuid = 'activeServerUuid';

  /// Server installation box. Contains server details and provider tokens.
  static String serverInstallationBox = 'appConfig';

  /// A `List<String>` field of [serverInstallationBox] box.
  static String rootKeys = 'rootKeys';

  /// A boolean field of [serverInstallationBox] box.
  static String hasFinalChecked = 'hasFinalChecked';

  /// A boolean field of [serverInstallationBox] box.
  static String isServerStarted = 'isServerStarted';

  /// A [ServerDomain] field of [serverInstallationBox] box.
  static String serverDomain = 'cloudFlareDomain';

  /// A String field of [serverInstallationBox] box.
  static String hetznerKey = 'hetznerKey';

  /// A String field of [serverInstallationBox] box.
  static String serverProvider = 'serverProvider';

  /// A String field of [serverInstallationBox] box.
  static String dnsProvider = 'dnsProvider';

  /// A String field of [serverLocation] box.
  static String serverLocation = 'serverLocation';

  /// A String field of [serverInstallationBox] box.
  static String cloudFlareKey = 'cloudFlareKey';

  /// A String field of [serverInstallationBox] box.
  static String serverTypeIdentifier = 'serverTypeIdentifier';

  /// A [User] field of [serverInstallationBox] box.
  static String rootUser = 'rootUser';

  /// A [ServerHostingDetails] field of [serverInstallationBox] box.
  static String serverDetails = 'hetznerServer';

  /// A [BackupsCredential] field of [serverInstallationBox] box.
  static String backblazeCredential = 'backblazeKey';

  /// A [BackblazeBucket] field of [serverInstallationBox] box.
  static String backblazeBucket = 'backblazeBucket';
  static String backblazeBuckets = 'backblazeBuckets';

  /// A boolean field of [serverInstallationBox] box.
  static String isLoading = 'isLoading';

  /// A boolean field of [serverInstallationBox] box.
  static String isRecoveringServer = 'isRecoveringServer';

  /// Resources and provider tokens box,
  static String resourcesBox = 'resourcesBox';

  /// Server Provider Tokens of [resourcesBox] box.
  static String serverProviderTokens = 'serverProviderTokens';

  /// DNS Provider Tokens of [resourcesBox] box.
  static String dnsProviderTokens = 'dnsProviderTokens';

  /// Backups Provider Tokens of [resourcesBox] box.
  static String backupsProviderTokens = 'backupsProviderTokens';

  /// Servers of [resourcesBox] box.
  static String servers = 'servers';

  /// Wizard data box
  static String wizardDataBox = 'wizardDataBox';

  /// Server installation wizard data of [wizardDataBox] box.
  static String serverInstallationWizardData = 'serverInstallationWizardData';

  /// Wizard run scratch data, keyed by run UUID.
  static String wizardRunsBox = 'wizardRunsBox';
}
