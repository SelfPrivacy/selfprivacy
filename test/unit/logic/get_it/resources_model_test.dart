import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:selfprivacy/config/hive_config.dart';
import 'package:selfprivacy/logic/get_it/resources_model.dart';
import 'package:selfprivacy/logic/models/hive/backblaze_bucket.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/provider_credential_reference.dart';
import 'package:selfprivacy/logic/models/server_basic_info.dart';
import 'package:selfprivacy/logic/providers/resolve_provider_credentials.dart';

import '../../../fakes/hive/in_memory_hive.dart';
import '../../../helpers/fixtures/credential_fixtures.dart';
import '../../../helpers/fixtures/server_fixtures.dart';

BackblazeBucket _aBackblazeBucket() => BackblazeBucket(
  bucketId: 'bucket-id',
  bucketName: 'bucket-name',
  applicationKeyId: 'app-key-id',
  applicationKey: 'app-key',
  encryptionKey: 'encryption-key',
);

void main() {
  setUpAll(setUpInMemoryHive);
  tearDownAll(tearDownInMemoryHive);

  late ResourcesModel model;
  late WizardDataModel wizard;

  setUp(() async {
    await Hive.openBox(BNames.resourcesBox);
    await Hive.openBox(BNames.wizardDataBox);
    wizard = WizardDataModel()..init();
    model = ResourcesModel(wizardData: wizard)..init();
  });

  tearDown(() async {
    await model.dispose();
    final Box box = Hive.box(BNames.resourcesBox);
    await box.clear();
    await box.close();
    final wizardBox = Hive.box(BNames.wizardDataBox);
    await wizardBox.clear();
    await wizardBox.close();
  });

  test('an unfinished recovery protects the DNS key it will bind', () async {
    final key = aDnsProviderCredential();
    final reference = (kind: ProviderCredentialKind.dns, uuid: key.uuid);

    expect(await model.saveProviderCredential(key), isEmpty);
    final submitted = aDnsProviderCredential(uuid: 'wizard-entry');
    await model.addDnsProviderToken(
      submitted,
      prepareInstallation: () async {
        await wizard.setIsRecoveringServer(isRecovering: true);
        await wizard.setDnsProviderCredential(submitted);
      },
    );
    final rejected = await model.removeProviderCredential(reference);
    expect(rejected.recovery, isTrue);
    expect(model.providerCredential(reference), same(key));
    expect(model.dnsProviderCredentials, hasLength(1));

    await wizard.clearServerInstallation();
    expect((await model.removeProviderCredential(reference)).canRemove, isTrue);
  });

  test(
    'a server using the saved backup key directly protects it offline',
    () async {
      final key = aBackupsCredential(keyId: 'app-key-id');
      final reference = (kind: ProviderCredentialKind.backups, uuid: key.uuid);
      await model.saveProviderCredential(key);
      await model.addServer(aServer(uuid: 'server-b'));
      await model.setBackblazeBucket('server-b', _aBackblazeBucket());

      expect((await model.removeProviderCredential(reference)).servers, [
        'example.org',
      ]);
      expect(model.providerCredential(reference), same(key));
    },
  );

  test('an unresolved local bucket protects saved Backblaze keys', () async {
    final key = aBackupsCredential();
    final reference = (kind: ProviderCredentialKind.backups, uuid: key.uuid);
    await model.saveProviderCredential(key);
    await model.setBackblazeBucket(
      'server-b',
      _aBackblazeBucket().copyWith(applicationKeyId: ''),
    );

    final usage = await model.removeProviderCredential(reference);

    expect(usage.uncertain, isTrue);
    expect(model.providerCredential(reference), same(key));
  });

  test(
    'a legacy hosting association identifies the server using the key',
    () async {
      final key = aServerProviderCredential(legacyAssociatedServerIds: [1]);
      await model.addServer(aServer());
      await model.saveProviderCredential(key);
      final usage = await model.removeProviderCredential((
        kind: ProviderCredentialKind.hosting,
        uuid: key.uuid,
      ));
      expect(usage.servers, ['example.org']);
      expect(usage.canRemove, isFalse);
      expect(usage.uncertain, isFalse);
    },
  );

  test('a draft uses the hosting key for its selected provider', () async {
    final selected = aServerProviderCredential(uuid: 'selected');
    final unrelated = aServerProviderCredential(
      uuid: 'unrelated',
      provider: ServerProviderType.digitalOcean,
    );
    await model.addServerProviderToken(selected);
    await model.addServerProviderToken(unrelated);
    await wizard.setServerProviderType(ServerProviderType.hetzner);
    await wizard.setServerProviderKey('srv-token');

    expect(
      model.providerCredentialUsage((
        kind: ProviderCredentialKind.hosting,
        uuid: selected.uuid,
      )).installation,
      isTrue,
    );
    expect(
      (await model.removeProviderCredential((
        kind: ProviderCredentialKind.hosting,
        uuid: unrelated.uuid,
      ))).canRemove,
      isTrue,
    );
  });

  test('a Porkbun draft uses both halves of the saved DNS key', () async {
    final selected = aDnsProviderCredential(
      uuid: 'selected',
      provider: DnsProviderType.porkbun,
      tokenId: 'selected-id',
    );
    final unrelated = aDnsProviderCredential(
      uuid: 'unrelated',
      provider: DnsProviderType.porkbun,
      tokenId: 'unrelated-id',
    );
    await model.addDnsProviderToken(selected);
    await model.addDnsProviderToken(unrelated);
    await wizard.setDnsProviderType(DnsProviderType.porkbun);
    await wizard.setDnsProviderCredential(selected);

    expect(
      model.providerCredentialUsage((
        kind: ProviderCredentialKind.dns,
        uuid: selected.uuid,
      )).installation,
      isTrue,
    );
    expect(
      (await model.removeProviderCredential((
        kind: ProviderCredentialKind.dns,
        uuid: unrelated.uuid,
      ))).canRemove,
      isTrue,
    );
  });

  test(
    'removal rechecks a binding published after the initial check',
    () async {
      final bound = aServerProviderCredential(uuid: 'bound-key');
      final free = aServerProviderCredential(uuid: 'free-key');
      await model.addServer(aServer(uuid: 'server-b'));
      await model.addServerProviderToken(bound);
      await model.addServerProviderToken(free);
      const boundReference = (
        kind: ProviderCredentialKind.hosting,
        uuid: 'bound-key',
      );
      const freeReference = (
        kind: ProviderCredentialKind.hosting,
        uuid: 'free-key',
      );
      expect(model.providerCredentialUsage(boundReference).canRemove, isTrue);

      final attach = model.associateServerWithCredential(
        'server-b',
        bound.uuid,
      );
      final removal = model.removeProviderCredential(boundReference);
      await attach;

      expect((await removal).servers, ['example.org']);
      expect(model.providerCredential(boundReference), isNotNull);
      expect(
        (await model.removeProviderCredential(freeReference)).canRemove,
        isTrue,
      );
      expect(model.providerCredential(freeReference), isNull);
    },
  );

  test(
    'backup initialization only protects its own key until it completes',
    () async {
      final accountKey = aBackupsCredential();
      await model.saveProviderCredential(accountKey);
      final reference = (
        kind: ProviderCredentialKind.backups,
        uuid: accountKey.uuid,
      );
      final pending = await model.reserveProviderCredential(
        reference,
        'example.org',
      );
      expect(pending, isNotNull);
      expect(
        (await model.removeProviderCredential(reference)).backupInitializations,
        ['example.org'],
      );
      await model.setBackblazeBucket('server-b', _aBackblazeBucket());
      await pending!.release();

      expect(
        (await model.removeProviderCredential(reference)).canRemove,
        isTrue,
      );
    },
  );

  test('concurrent standalone DNS saves return the existing record', () async {
    final first = aDnsProviderCredential(uuid: 'first');
    final second = aDnsProviderCredential(uuid: 'second');
    final results = await Future.wait([
      model.saveProviderCredential(first),
      model.saveProviderCredential(second),
    ]);

    expect(results.first, isEmpty);
    expect(results.last, [(kind: ProviderCredentialKind.dns, uuid: 'first')]);
    final reloaded = ResourcesModel()..init();
    addTearDown(reloaded.dispose);
    expect(reloaded.dnsProviderCredentials.single.uuid, 'first');
  });

  test('standalone keys round-trip independently by type and UUID', () async {
    const uuid = 'stored-key';
    await model.saveProviderCredential(aServerProviderCredential(uuid: uuid));
    await model.saveProviderCredential(aDnsProviderCredential(uuid: uuid));
    await model.saveProviderCredential(aBackupsCredential(uuid: uuid));
    const dns = (kind: ProviderCredentialKind.dns, uuid: uuid);
    await model.removeProviderCredential(dns);

    final reloaded = ResourcesModel()..init();
    addTearDown(reloaded.dispose);
    expect(reloaded.serverProviderCredentials.single.uuid, uuid);
    expect(reloaded.backupsCredentials.single.uuid, uuid);
    expect(reloaded.providerCredential(dns), isNull);
  });

  group('server provider tokens', () {
    test('addServerProviderToken stores and persists the credential', () async {
      await model.addServerProviderToken(
        aServerProviderCredential(token: 'srv-a'),
      );

      expect(
        model.serverProviderCredentials.map((final c) => c.bearerToken),
        contains('srv-a'),
      );

      final reloaded = ResourcesModel()..init();
      addTearDown(reloaded.dispose);
      expect(
        reloaded.serverProviderCredentials.single.uuid,
        'server-credential-uuid',
      );
      expect(
        reloaded.serverProviderCredentials.map((final c) => c.bearerToken),
        contains('srv-a'),
      );
    });

    test('addServerProviderToken emits a change event', () async {
      final expectation = expectLater(
        model.statusStream,
        emits(isA<ChangedServerProviderCredentials>()),
      );
      await model.addServerProviderToken(aServerProviderCredential());
      await expectation;
    });

    test(
      'associateServerWithCredential links the server and persists it',
      () async {
        await model.addServerProviderToken(
          aServerProviderCredential(token: 'srv-a'),
        );

        await model.associateServerWithCredential(
          'server-a',
          'server-credential-uuid',
        );

        expect(
          model.serverProviderCredentials.single.associatedServerUuids,
          contains('server-a'),
        );

        final reloaded = ResourcesModel()..init();
        addTearDown(reloaded.dispose);
        expect(
          reloaded.serverProviderCredentials.single.associatedServerUuids,
          contains('server-a'),
        );
      },
    );

    for (final viaInstaller in [false, true]) {
      test(
        'reusing a key preserves legacy links after reload (installer: $viaInstaller)',
        () async {
          final first = aServer(uuid: 'first');
          final second = aServer(
            uuid: 'second',
            hostingDetails: aServerHostingDetails(providerId: '2'),
          );
          final key = aServerProviderCredential(legacyAssociatedServerIds: [1]);
          await model.addServer(first);
          await model.addServer(second);
          await model.saveProviderCredential(key);
          if (viaInstaller) {
            await model.associateServerWithCredential(second.uuid, key.uuid);
          } else {
            await model.attachServerProviderCredential(
              server: second,
              credential: key,
              selectedServer: ServerBasicInfo(
                providerId: '2',
                name: 'second',
                reverseDns: second.domain.domainName,
                ip: second.hostingDetails.ip4,
                created: DateTime.utc(2025),
                location: 'test',
              ),
            );
          }
          final reloaded = ResourcesModel()..init();
          addTearDown(reloaded.dispose);
          final keys = reloaded.serverProviderCredentials;
          expect(
            keys.single.associatedServerUuids,
            unorderedEquals(['first', 'second']),
          );
          for (final server in [first, second]) {
            expect(hostingCredentialFor(server, keys)?.uuid, key.uuid);
          }
        },
      );
    }

    test('associateServerWithCredential throws for an unknown UUID', () async {
      await expectLater(
        model.associateServerWithCredential('server-a', 'missing'),
        throwsStateError,
      );
    });

    test('removes a hosting key by UUID', () async {
      await model.addServerProviderToken(
        aServerProviderCredential(uuid: 'server-credential-a', token: 'srv-a'),
      );

      await model.removeProviderCredential((
        kind: ProviderCredentialKind.hosting,
        uuid: 'server-credential-a',
      ));

      expect(model.serverProviderCredentials, isEmpty);
    });
  });

  group('dns provider tokens', () {
    test('addDnsProviderToken stores and persists the credential', () async {
      await model.addDnsProviderToken(aDnsProviderCredential(token: 'dns-a'));

      final reloaded = ResourcesModel()..init();
      addTearDown(reloaded.dispose);
      expect(
        reloaded.dnsProviderCredentials.single.uuid,
        'dns-credential-uuid',
      );
      expect(
        reloaded.dnsProviderCredentials.map((final c) => c.token),
        contains('dns-a'),
      );
    });

    test('addDnsProviderToken rejects a duplicate token', () async {
      await model.addDnsProviderToken(aDnsProviderCredential(token: 'dns-a'));

      await expectLater(
        model.addDnsProviderToken(aDnsProviderCredential(token: 'dns-a')),
        throwsA(isA<Exception>()),
      );
    });

    test(
      'associateDomainWithCredential links the domain and persists it',
      () async {
        await model.addDnsProviderToken(aDnsProviderCredential(token: 'dns-a'));

        await model.associateDomainWithCredential(
          'example.com',
          aDnsProviderCredential(token: 'dns-a'),
        );

        expect(
          model.dnsProviderCredentials.single.associatedDomainNames,
          contains('example.com'),
        );
      },
    );

    test(
      'associateDomainWithCredential throws when the token is unknown',
      () async {
        await expectLater(
          model.associateDomainWithCredential(
            'example.com',
            aDnsProviderCredential(token: 'missing'),
          ),
          throwsStateError,
        );
      },
    );

    test('removes a DNS key by UUID', () async {
      await model.addDnsProviderToken(
        aDnsProviderCredential(uuid: 'dns-credential-a', token: 'dns-a'),
      );

      await model.removeProviderCredential((
        kind: ProviderCredentialKind.dns,
        uuid: 'dns-credential-a',
      ));

      expect(model.dnsProviderCredentials, isEmpty);
    });
  });

  group('servers, backups and bucket', () {
    test('bucket writes and removal are isolated by server UUID', () async {
      final first = _aBackblazeBucket();
      final second = first.copyWith(bucketId: 'second');
      await Future.wait([
        model.setBackblazeBucket('first', first),
        model.setBackblazeBucket('second', second),
      ]);
      await model.removeBackblazeBucket('first');
      final reloaded = ResourcesModel()..init();
      addTearDown(reloaded.dispose);
      expect(reloaded.backblazeBucketFor('first'), isNull);
      expect(reloaded.backblazeBucketFor('second')!.bucketId, 'second');
    });
    test('addServer and removeServer use the server UUID', () async {
      final server = aServer(uuid: 'server-a');
      await model.addServer(server);
      expect(model.servers, hasLength(1));

      final reloaded = ResourcesModel()..init();
      addTearDown(reloaded.dispose);
      expect(reloaded.servers.single.uuid, 'server-a');
      expect(reloaded.servers.single.domain.domainName, 'example.org');

      await model.removeServer(
        aServer(
          uuid: 'server-a',
          domain: aServerDomain(domainName: 'new.test'),
        ),
      );
      expect(model.servers, isEmpty);
    });

    test(
      'updateServerByUuid preserves identity when the domain changes',
      () async {
        await model.addServer(aServer(uuid: 'server-a'));

        await model.updateServerByUuid(
          aServer(
            uuid: 'server-a',
            domain: aServerDomain(domainName: 'updated.example.org'),
          ),
        );

        expect(model.servers, hasLength(1));
        expect(model.servers.single.uuid, 'server-a');
        expect(model.servers.single.domain.domainName, 'updated.example.org');
      },
    );

    test('persists and removes a backup key by its reference', () async {
      final credential = aBackupsCredential(uuid: 'backups-credential-a');
      await model.saveProviderCredential(credential);
      expect(model.backupsCredentials, hasLength(1));

      final reloaded = ResourcesModel()..init();
      addTearDown(reloaded.dispose);
      expect(reloaded.backupsCredentials.single.uuid, 'backups-credential-a');

      final usage = await model.removeProviderCredential((
        kind: ProviderCredentialKind.backups,
        uuid: credential.uuid,
      ));
      expect(usage.canRemove, isTrue);
      expect(model.backupsCredentials, isEmpty);
    });

    test('setBackblazeBucket / removeBackblazeBucket round-trips', () async {
      await model.setBackblazeBucket('server', _aBackblazeBucket());
      expect(model.backblazeBucketFor('server')?.bucketName, 'bucket-name');

      final reloaded = ResourcesModel()..init();
      addTearDown(reloaded.dispose);
      expect(reloaded.backblazeBucketFor('server')?.bucketName, 'bucket-name');

      await model.removeBackblazeBucket('server');
      expect(model.backblazeBucketFor('server'), isNull);
    });
  });

  group('lifecycle', () {
    test('clear empties every collection', () async {
      await model.addServerProviderToken(aServerProviderCredential());
      await model.addDnsProviderToken(aDnsProviderCredential());
      await model.addServer(aServer());
      await model.saveProviderCredential(aBackupsCredential());
      await model.setBackblazeBucket('server', _aBackblazeBucket());

      await model.clear();

      expect(model.serverProviderCredentials, isEmpty);
      expect(model.dnsProviderCredentials, isEmpty);
      expect(model.servers, isEmpty);
      expect(model.backupsCredentials, isEmpty);
      expect(model.backblazeBucketFor('server'), isNull);
    });
  });
}
