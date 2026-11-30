import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';

import '../../../conformance/dns_providers/dns_provider_contract.dart';
import '../../../helpers/dns/dns_cassette_anonymizer.dart';
import '../../../helpers/dns/dns_test_session.dart';
import '../../../helpers/dns/dns_wire_fixtures.dart';

void main() {
  for (final provider in [
    DnsProviderType.cloudflare,
    DnsProviderType.desec,
    DnsProviderType.digitalOcean,
    DnsProviderType.porkbun,
  ]) {
    test(
      '${provider.name} lifecycle replays after automated anonymization',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'dns_anonymized_replay_',
        );
        addTearDown(() => directory.delete(recursive: true));
        final name = dnsFixtureDirectory(provider);
        await anonymizeDnsCassetteFile(
          provider: name,
          zone: 'example.org',
          input: File(
            'test/cassettes/dns_providers/$name/installer_lifecycle.json',
          ),
          output: File('${directory.path}/installer_lifecycle.json'),
        );
        await withDnsTestSession(
          providerType: provider,
          environment: {'VCR_MODE': 'replay'},
          cassetteDirectory: directory.path,
          run: exerciseDnsLifecycle,
        );
      },
      timeout: const Timeout(Duration(minutes: 10)),
    );
  }
}
