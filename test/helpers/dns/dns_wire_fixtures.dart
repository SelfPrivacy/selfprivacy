import 'package:selfprivacy/logic/models/hive/server_domain.dart';

import '../fixtures/json_fixture.dart';

String dnsFixtureDirectory(final DnsProviderType type) => switch (type) {
  DnsProviderType.digitalOcean => 'digital_ocean',
  _ => type.name,
};

Map<String, dynamic> aWireRecord(
  final DnsProviderType type, {
  final String owner = 'api.sp-vcr',
  final String content = '192.0.2.10',
  final String recordType = 'A',
  final int id = 1,
}) {
  final data = loadJsonFixture(
    'dns_providers/${dnsFixtureDirectory(type)}/test_records.json',
  );
  final Map<String, dynamic> record = Map<String, dynamic>.from(
    (switch (type) {
                  DnsProviderType.cloudflare => data['result'],
                  DnsProviderType.digitalOcean => data['domain_records'],
                  DnsProviderType.porkbun => data['records'],
                  _ => data['rrsets'],
                }
                as List)
            .single
        as Map,
  );
  record['type'] = recordType;
  switch (type) {
    case DnsProviderType.desec:
      record['subname'] = owner;
      record['name'] = '$owner.example.org.';
      record['records'] = [
        switch (recordType) {
          'MX' => '20 $content.',
          'TXT' => '"$content"',
          _ => content,
        },
      ];
    case DnsProviderType.digitalOcean:
      record['id'] = id;
      record['name'] = owner;
      record['data'] = content;
    case DnsProviderType.cloudflare:
    case DnsProviderType.porkbun:
      record['id'] = type == DnsProviderType.cloudflare ? 'record-$id' : '$id';
      record['name'] = '$owner.example.org';
      record['content'] = content;
    case DnsProviderType.unknown:
      throw ArgumentError('Unknown fixture provider.');
  }
  return record;
}

Object aWireListing(
  final DnsProviderType type,
  final List<Map<String, dynamic>> records,
) {
  final data = loadJsonFixture(
    'dns_providers/${dnsFixtureDirectory(type)}/test_records.json',
  );
  switch (type) {
    case DnsProviderType.cloudflare:
      data['result'] = records;
      (data['result_info'] as Map<String, dynamic>)['count'] = records.length;
      (data['result_info'] as Map<String, dynamic>)['total_count'] =
          records.length;
    case DnsProviderType.digitalOcean:
      data['domain_records'] = records;
      (data['meta'] as Map<String, dynamic>)['total'] = records.length;
    case DnsProviderType.porkbun:
      data['records'] = records;
    case DnsProviderType.desec:
      return records;
    case DnsProviderType.unknown:
      throw ArgumentError('Unknown fixture provider.');
  }
  return data as Object;
}
