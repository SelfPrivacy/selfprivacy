import 'package:selfprivacy/logic/api_maps/rest_maps/dns_providers/desired_dns_record.dart';
import 'package:selfprivacy/logic/models/json/dns_records.dart';

DnsRecord aDnsRecord({
  final String name = 'gitea',
  final String type = 'A',
  final String content = '203.0.113.10',
  final int ttl = 3600,
  final int priority = 10,
}) => DnsRecord(
  name: name,
  type: type,
  content: content,
  ttl: ttl,
  priority: priority,
);

DesiredDnsRecord aDesiredDnsRecord({final bool isSatisfied = true}) =>
    DesiredDnsRecord(
      name: 'gitea',
      content: '203.0.113.10',
      isSatisfied: isSatisfied,
    );
