import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:selfprivacy/logic/api_maps/generic_result.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/json/dns_records.dart';
import 'package:sp_vcr/sp_vcr.dart';

import '../../helpers/dns/dns_test_session.dart';
import '../../helpers/fixtures/dns_record_fixtures.dart';
import '../../helpers/fixtures/dns_txt_values.dart';

void registerDnsProviderContract(
  final DnsProviderType providerType, {
  final Map<String, String>? environment,
}) {
  final values = environment ?? Platform.environment;
  String? skip;
  final config = DnsTestConfig.fromEnvironment(providerType, values);
  if (config.mode == Mode.replay &&
      !File(
        '${config.cassetteDirectory}/installer_lifecycle.json',
      ).existsSync()) {
    skip =
        'Record the ${providerType.name} installer lifecycle before replaying it.';
  }
  test(
    '${providerType.name} DNS installer lifecycle',
    () async {
      await withDnsTestSession(
        providerType: providerType,
        environment: values,
        run: exerciseDnsLifecycle,
      );
    },
    skip: skip ?? false,
    timeout: const Timeout(Duration(minutes: 10)),
  );
}

Future<void> exerciseDnsLifecycle(final DnsTestSession session) async {
  final provider = session.provider;
  final domain = session.domain;
  final canary = aDnsRecord(
    name: 'canary.sp-vcr',
    type: 'TXT',
    content: dnsTestCanary,
  );
  final dkim = aDnsRecord(
    name: 'selector._domainkey.sp-vcr',
    type: 'TXT',
    content: dnsTestDkim,
  );
  final desired = session.scope.installationRecords(ipv4: '192.0.2.10');

  void accepted(final GenericResult<void> result, final String step) =>
      expect(result.success, isTrue, reason: step);
  Future<List<DnsRecord>> read() async {
    final result = await provider.getDnsRecords(domain: domain);
    expect(result.success, isTrue, reason: 'Read back test records');
    return result.data
        .where((final record) => session.scope.containsOwner(record.name ?? ''))
        .toList();
  }

  void containsRecords(
    final List<DnsRecord> actual,
    final List<DnsRecord> expected,
  ) {
    for (final expectedRecord in expected) {
      final match = actual
          .where(
            (final record) =>
                session.scope.fqdn(record.name ?? '') ==
                    session.scope.fqdn(expectedRecord.name!) &&
                record.type == expectedRecord.type,
          )
          .toList();
      expect(
        match,
        hasLength(1),
        reason: '${expectedRecord.type} ${expectedRecord.name}',
      );
      final content = expectedRecord.type == 'MX'
          ? match.single.content?.replaceFirst(RegExp(r'\.$'), '')
          : match.single.content;
      expect(
        content,
        expectedRecord.content,
        reason: '${expectedRecord.type} ${expectedRecord.name} content',
      );
      expect(
        match.single.ttl,
        expectedRecord.ttl,
        reason: '${expectedRecord.name} TTL',
      );
      if (expectedRecord.type == 'MX') {
        expect(match.single.priority, expectedRecord.priority);
      }
    }
  }

  accepted(await provider.setDnsRecord(canary, domain), 'Create canary');
  final old = session.scope.installationRecords(ipv4: '192.0.2.99');
  accepted(
    await provider.createDomainRecords(
      records: [old.first, old.last],
      domain: domain,
    ),
    'Seed old installer records',
  );
  accepted(
    await provider.removeDomainRecords(records: [...old, dkim], domain: domain),
    'Remove installer conflicts',
  );
  containsRecords(await read(), [canary]);
  accepted(
    await provider.createDomainRecords(records: desired, domain: domain),
    'Create installer records',
  );
  containsRecords(await read(), [...desired, canary]);
  accepted(await provider.setDnsRecord(dkim, domain), 'Create DKIM');
  containsRecords(await read(), [dkim, canary]);

  final updated = session.scope
      .installationRecords(ipv4: '192.0.2.20')
      .where((final record) => record.name != 'cloud.sp-vcr')
      .toList();
  accepted(
    await provider.updateDnsRecords(
      newRecords: updated,
      oldRecords: desired,
      domain: domain,
    ),
    'Update installer records',
  );
  final afterUpdate = await read();
  containsRecords(afterUpdate, [...updated, dkim, canary]);
  expect(
    afterUpdate.where((final record) => record.name == 'cloud.sp-vcr'),
    isEmpty,
  );
  accepted(
    await provider.removeDomainRecords(
      records: [...updated, dkim],
      domain: domain,
    ),
    'Remove installer records',
  );
  containsRecords(await read(), [canary]);
  expect(await read(), hasLength(1));
  accepted(
    await provider.removeDomainRecords(records: [canary], domain: domain),
    'Remove canary',
  );
  expect(await read(), isEmpty);
}
