import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/graphql_transport.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/server_api/server_api.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/dns_providers/desired_dns_record.dart';
import 'package:selfprivacy/logic/cubit/dns_records/dns_records_repository.dart';
import 'package:selfprivacy/logic/models/json/dns_records.dart';
import 'package:selfprivacy/logic/providers/dns_providers/dns_provider.dart';

import '../../../../helpers/fixtures/dns_record_fixtures.dart';
import '../../../../helpers/fixtures/dns_txt_values.dart';
import '../../../../helpers/fixtures/server_fixtures.dart';

class _Api extends Mock implements ServerApi {}

class _Provider extends Mock implements DnsProvider {}

void main() {
  final domain = aServerDomain();
  late _Api api;
  late _Provider provider;
  late DnsRecordsRepository repository;
  var current = true;
  setUpAll(() => registerFallbackValue(aServerDomain()));
  setUp(() {
    api = _Api();
    provider = _Provider();
    current = true;
    when(() => provider.isAuthorized).thenReturn(true);
    when(api.getDnsRecords).thenAnswer((_) async => [aDnsRecord()]);
    when(() => provider.getDnsRecords(domain: any(named: 'domain'))).thenAnswer(
      (_) async => GenericResult(success: true, data: [aDnsRecord()]),
    );
    repository = DnsRecordsRepository(
      api: api,
      domain: domain,
      provider: provider,
      canContinue: () => current,
    );
  });

  test('validation uses the captured API, provider, and domain', () async {
    final result = await repository.read();
    expect(result.success, isTrue);
    expect(result.data.single.isSatisfied, isTrue);
    verify(() => provider.getDnsRecords(domain: domain)).called(1);
  });

  for (final (description, providerContent, satisfied)
      in <(String, String?, bool)>[
        ('missing from an empty zone', null, false),
        ('present with a different key', 'v=DKIM1; k=ed25519; p=other', false),
        (
          'matching despite whitespace',
          dnsTestDkim.replaceAll('; ', ';\t'),
          true,
        ),
      ]) {
    test('validates DKIM when $description', () async {
      const dkim = DnsRecord(
        name: 'selector._domainkey',
        type: 'TXT',
        content: dnsTestDkim,
      );
      when(api.getDnsRecords).thenAnswer((_) async => [dkim]);
      when(() => provider.getDnsRecords(domain: domain)).thenAnswer(
        (_) async => GenericResult(
          success: true,
          data: [
            if (providerContent != null)
              aDnsRecord(
                name: 'selector._domainkey',
                type: 'TXT',
                content: providerContent,
              ),
          ],
        ),
      );

      final result = await repository.read();
      expect(result.success, isTrue);
      expect(result.data.single.name, dkim.name);
      expect(result.data.single.isSatisfied, satisfied);
    });
  }

  test('IPv4 and IPv6 address records belong to services', () async {
    const records = [
      DnsRecord(name: 'gitea', type: 'A', content: '203.0.113.10'),
      DnsRecord(name: 'gitea', type: 'AAAA', content: '2001:db8::10'),
      DnsRecord(name: 'mail', type: 'MX', content: 'mail.example.com'),
    ];
    when(api.getDnsRecords).thenAnswer((_) async => records);
    when(
      () => provider.getDnsRecords(domain: domain),
    ).thenAnswer((_) async => GenericResult(success: true, data: records));
    final result = await repository.read();
    expect(result.success, isTrue);
    expect(
      result.data
          .where(
            (final record) => record.category == DnsRecordsCategory.services,
          )
          .map((final record) => record.type),
      ['A', 'AAAA'],
    );
    expect(
      result.data
          .where((final record) => record.category == DnsRecordsCategory.email)
          .map((final record) => record.type),
      ['MX'],
    );
  });

  test(
    'detaching during the server read prevents a provider request',
    () async {
      final pending = Completer<List<DnsRecord>?>();
      when(api.getDnsRecords).thenAnswer((_) => pending.future);
      final reading = repository.read();
      final rejected = expectLater(
        reading,
        throwsA(isA<GraphQLDispatchDeferred>()),
      );
      current = false;
      pending.complete([aDnsRecord()]);
      await rejected;
      verifyNever(() => provider.getDnsRecords(domain: any(named: 'domain')));
    },
  );

  for (final detach in [false, true]) {
    test(
      'repair does not continue after ${detach ? 'detachment' : 'failed removal'}',
      () async {
        final pending = Completer<GenericResult<void>>();
        final sent = Completer<void>();
        when(
          () => provider.removeDomainRecords(
            records: any(named: 'records'),
            domain: any(named: 'domain'),
          ),
        ).thenAnswer((_) {
          sent.complete();
          return pending.future;
        });
        final repairing = repository.repair();
        final rejected = detach
            ? expectLater(repairing, throwsA(isA<GraphQLDispatchDeferred>()))
            : expectLater(
                repairing,
                completion(
                  isA<GenericResult>().having(
                    (final result) => result.success,
                    'success',
                    isFalse,
                  ),
                ),
              );
        await sent.future;
        current = !detach;
        pending.complete(GenericResult(success: detach, data: null));
        await rejected;
        verifyNever(
          () => provider.createDomainRecords(
            records: any(named: 'records'),
            domain: any(named: 'domain'),
          ),
        );
      },
    );
  }
}
