import 'dart:io';

import 'package:dio/dio.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/dns_providers/porkbun/porkbun_api.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/rest_api_map.dart';
import 'package:selfprivacy/logic/models/hive/dns_provider_credential.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/providers/dns_providers/dns_provider.dart';
import 'package:selfprivacy/logic/providers/dns_providers/dns_provider_factory.dart';
import 'package:selfprivacy/logic/providers/provider_settings.dart';
import 'package:sp_vcr/sp_vcr.dart';

import '../../cassettes/dns_providers/cloudflare/censor_policy.dart';
import '../../cassettes/dns_providers/desec/censor_policy.dart';
import '../../cassettes/dns_providers/digital_ocean/censor_policy.dart';
import '../../cassettes/dns_providers/porkbun/censor_policy.dart';
import '../vcr/vcr_mode.dart';
import '../vcr/vcr_rest_api_client_factory.dart';
import 'dns_cassette_anonymizer.dart';
import 'dns_live_guard.dart';
import 'dns_record_scope.dart';

class DnsTestConfig {
  DnsTestConfig._(
    this.providerType,
    this.mode,
    this.zoneName,
    this.token,
    this.tokenId,
  );

  factory DnsTestConfig.fromEnvironment(
    final DnsProviderType type,
    final Map<String, String> environment,
  ) {
    final mode = vcrModeFromEnvironment(environment);
    if (mode == Mode.auto) {
      throw ArgumentError(
        'DNS mutation suites do not support automatic live fallback.',
      );
    }
    final prefix = switch (type) {
      DnsProviderType.cloudflare => 'CLOUDFLARE',
      DnsProviderType.digitalOcean => 'DIGITAL_OCEAN',
      DnsProviderType.desec => 'DESEC',
      DnsProviderType.porkbun => 'PORKBUN',
      _ => throw ArgumentError('Unsupported DNS test provider.'),
    };
    if (mode == Mode.replay) {
      return DnsTestConfig._(
        type,
        mode,
        'example.org',
        'vcr-replay-placeholder',
        'vcr-replay-placeholder',
      );
    }
    final domain = environment['${prefix}_TEST_DOMAIN'];
    final tokenName = type == DnsProviderType.porkbun
        ? 'PORKBUN_SECRET_API_KEY'
        : '${prefix}_API_TOKEN';
    final token = environment[tokenName];
    final tokenId = environment['PORKBUN_API_KEY'];
    if (domain == null ||
        token == null ||
        token.trim().isEmpty ||
        (type == DnsProviderType.porkbun &&
            (tokenId == null || tokenId.trim().isEmpty))) {
      throw ArgumentError(
        'Set $tokenName, ${prefix}_TEST_DOMAIN${type == DnsProviderType.porkbun ? ", and PORKBUN_API_KEY" : ""} explicitly.',
      );
    }
    final scope = DnsRecordScope(zoneName: domain);
    return DnsTestConfig._(
      type,
      mode,
      scope.zoneName,
      token,
      type == DnsProviderType.porkbun ? tokenId : null,
    );
  }

  final DnsProviderType providerType;
  final Mode mode;
  final String zoneName;
  final String token;
  final String? tokenId;
  String get cassetteDirectory =>
      'test/cassettes/dns_providers/${providerType == DnsProviderType.digitalOcean ? "digital_ocean" : providerType.name}';
  CensorPolicy get censorPolicy => switch (providerType) {
    DnsProviderType.cloudflare => cloudflareCensorPolicy,
    DnsProviderType.digitalOcean => digitalOceanDnsCensorPolicy,
    DnsProviderType.desec => desecCensorPolicy,
    DnsProviderType.porkbun => porkbunCensorPolicy,
    _ => throw StateError('Unsupported DNS test provider.'),
  };
}

class DnsZoneLock {
  DnsZoneLock._(this.path, this._file);
  static final Set<String> _held = {};
  final String path;
  final RandomAccessFile _file;

  static Future<DnsZoneLock> acquire(final String zoneName) async {
    final zone = DnsRecordScope(zoneName: zoneName).zoneName;
    final path = '${Directory.systemTemp.path}/selfprivacy-sp-vcr-$zone.lock';
    if (!_held.add(path)) {
      throw StateError('A DNS test already owns this zone.');
    }
    RandomAccessFile? file;
    try {
      file = await File(path).open(mode: FileMode.append);
      await file.lock(FileLock.exclusive);
      return DnsZoneLock._(path, file);
    } catch (_) {
      await file?.close();
      _held.remove(path);
      throw StateError('Another process owns the DNS test zone.');
    }
  }

  Future<void> close() async {
    try {
      await _file.close();
    } finally {
      _held.remove(path);
    }
  }
}

class DnsTestSession {
  DnsTestSession._({
    required this.provider,
    required this.domain,
    required this.scope,
  });
  final DnsProvider provider;
  final ServerDomain domain;
  final DnsRecordScope scope;
}

class DnsSessionFailure implements Exception {
  DnsSessionFailure({
    required this.phase,
    this.requestFailure,
    this.scenarioError,
    this.cleanupError,
    this.anonymizationError,
  });
  final String phase;
  final String? requestFailure;
  final Object? scenarioError;
  final Object? cleanupError;
  final Object? anonymizationError;
  @override
  String toString() =>
      'DNS session failed at $phase (${scenarioError?.runtimeType ?? "none"}); '
      '${requestFailure == null ? "" : "request: $requestFailure; "}'
      'cleanup (${cleanupError?.runtimeType ?? "none"}); '
      'anonymization (${anonymizationError?.runtimeType ?? "none"}). '
      'Inspect the local recording and sp-vcr leftovers.';
}

Future<void> withDnsTestSession({
  required final DnsProviderType providerType,
  required final Map<String, String> environment,
  required final Future<void> Function(DnsTestSession) run,
  final RestApiClientFactory? liveClientFactory,
  final String? cassetteDirectory,
}) async {
  final config = DnsTestConfig.fromEnvironment(providerType, environment);
  final isLive = config.mode != Mode.replay;
  final lock = isLive ? await DnsZoneLock.acquire(config.zoneName) : null;
  final scope = DnsRecordScope(zoneName: config.zoneName);
  final guard = DnsLiveGuard(
    providerType: providerType,
    scope: scope,
    beforeDispatch: isLive && providerType == DnsProviderType.desec
        ? () => Future<void>.delayed(const Duration(seconds: 1))
        : null,
  );
  final ownsConsole = !getIt.isRegistered<ConsoleModel>();
  Object? failure;
  Object? cleanupFailure;
  Object? anonymizationFailure;
  String? recording;
  var phase = 'initialization';
  String? requestFailure;
  try {
    if (ownsConsole) {
      getIt.registerSingleton<ConsoleModel>(ConsoleModel());
    }
    final directory =
        cassetteDirectory ??
        (config.mode == Mode.record
            ? (await Directory.systemTemp.createTemp(
                'selfprivacy_dns_${providerType.name}_',
              )).path
            : config.cassetteDirectory);
    recording = '$directory/installer_lifecycle.json';
    final factory = guard.wrap(
      vcrRestApiClientFactory(
        cassette: Cassette(directory, 'installer_lifecycle'),
        mode: config.mode,
        censorPolicy: config.censorPolicy,
        liveClientFactory: providerType == DnsProviderType.porkbun
            ? PorkbunApi.rateLimitedClientFactory(liveClientFactory ?? Dio.new)
            : liveClientFactory,
        replayStrategy: ReplayStrategy.sequential,
        matchRules: MatchRules().byMethod().byFullUrl().byBody(),
      ),
    );
    final provider = DnsProviderFactory.createDnsProviderInterface(
      DnsProviderSettings(
        provider: providerType,
        token: config.token,
        tokenId: config.tokenId,
        isAuthorized: true,
      ),
      clientFactory: factory,
    );
    phase = 'credentials';
    if (providerType != DnsProviderType.digitalOcean) {
      final credentials = await provider.tryInitApiByToken(
        DnsProviderCredential(
          uuid: 'dns-test',
          token: config.token,
          tokenId: config.tokenId,
          provider: providerType,
          associatedDomainNames: [config.zoneName],
        ),
      );
      if (!credentials.success || !credentials.data) {
        throw StateError('DNS credential check failed.');
      }
      phase = 'domain discovery';
    }
    final domains = await provider.domainList();
    if (!domains.success ||
        !domains.data.any(
          (final domain) => domain.domainName == config.zoneName,
        )) {
      throw StateError('DNS test domain is not accessible.');
    }
    phase = 'domain access';
    final access = await provider.validateDomainAccess(config.zoneName);
    if (!access.success || !access.data) {
      throw StateError('DNS test domain access check failed.');
    }
    phase = 'preflight';
    await guard.preflight();
    phase = 'lifecycle';
    await run(
      DnsTestSession._(
        provider: provider,
        domain: ServerDomain(
          domainName: config.zoneName,
          provider: providerType,
        ),
        scope: scope,
      ),
    );
  } catch (error) {
    failure = error;
    requestFailure = guard.requestFailure;
  } finally {
    try {
      await guard.cleanup();
    } catch (error) {
      cleanupFailure = error;
    } finally {
      await lock?.close();
      if (ownsConsole && getIt.isRegistered<ConsoleModel>()) {
        await getIt.unregister<ConsoleModel>();
      }
      if (config.mode == Mode.record && recording != null) {
        final raw = File(recording);
        if (raw.existsSync()) {
          stdout.writeln(
            'DNS recording (local, not for publication): $recording',
          );
          try {
            final output = await anonymizeDnsCassetteFile(
              provider: providerType == DnsProviderType.digitalOcean
                  ? 'digital_ocean'
                  : providerType.name,
              zone: config.zoneName,
              input: raw,
              output: File(
                '${raw.parent.path}/installer_lifecycle.anonymized.json',
              ),
            );
            stdout.writeln(
              'Anonymized DNS cassette (review before publishing): ${output.path}',
            );
          } catch (error) {
            anonymizationFailure = error;
            stdout.writeln(
              'DNS cassette anonymization failed (${error.runtimeType}). No copy was published.',
            );
          }
        } else {
          stdout.writeln(
            'No DNS responses were recorded. Directory: ${raw.parent.path}',
          );
        }
      }
    }
  }
  if (failure != null ||
      cleanupFailure != null ||
      anonymizationFailure != null) {
    throw DnsSessionFailure(
      phase: failure != null
          ? phase
          : cleanupFailure != null
          ? 'cleanup'
          : 'anonymization',
      requestFailure: failure == null ? guard.requestFailure : requestFailure,
      scenarioError: failure,
      cleanupError: cleanupFailure,
      anonymizationError: anonymizationFailure,
    );
  }
}
