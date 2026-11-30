import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/dns/dns_record_scope.dart';

void main() {
  final scope = DnsRecordScope(zoneName: 'example.org');
  test('only the reserved subtree belongs to the test', () {
    for (final name in [
      'sp-vcr',
      'api.sp-vcr',
      'sp-vcr.example.org',
      'API.SP-VCR.EXAMPLE.ORG.',
      'selector._domainkey.sp-vcr',
    ]) {
      expect(scope.containsOwner(name), isTrue, reason: name);
    }
    for (final name in [
      '@',
      '',
      'example.org',
      'api',
      'not-sp-vcr',
      'sp-vcr.other.org',
      'sp-vcr.example.org.other',
      'sp-vcr-example.org',
    ]) {
      expect(scope.containsOwner(name), isFalse, reason: name);
    }
  });

  test('installer records never use production owners or MX targets', () {
    final records = scope.installationRecords(ipv4: '192.0.2.10');
    expect(records.map((final r) => (r.name, r.type)), [
      ('sp-vcr', 'A'),
      ('api.sp-vcr', 'A'),
      ('auth.sp-vcr', 'A'),
      ('cloud.sp-vcr', 'A'),
      ('sp-vcr', 'MX'),
      ('_dmarc.sp-vcr', 'TXT'),
      ('sp-vcr', 'TXT'),
    ]);
    expect(
      records.singleWhere((final r) => r.type == 'MX').content,
      'sp-vcr.example.org',
    );
    expect(records.last.content, 'v=spf1 a mx ip4:192.0.2.10 -all');
  });

  test('invalid zone names are rejected before they can become paths', () {
    for (final name in [
      '',
      'https://example.org',
      'example.org/records',
      '../example.org',
      'example..org',
      'example.org?x=1',
    ]) {
      expect(
        () => DnsRecordScope(zoneName: name),
        throwsArgumentError,
        reason: name,
      );
    }
  });
}
