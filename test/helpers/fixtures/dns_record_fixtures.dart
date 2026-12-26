import 'package:selfprivacy/logic/api_maps/rest_maps/dns_providers/desired_dns_record.dart';
import 'package:selfprivacy/logic/models/json/dns_records.dart';

DnsRecord aDnsRecord({
  String name = 'gitea',
  String type = 'A',
  String content = '203.0.113.10',
  int ttl = 3600,
  int priority = 10,
}) => DnsRecord(
  name: name,
  type: type,
  content: content,
  ttl: ttl,
  priority: priority,
);

DesiredDnsRecord aDesiredDnsRecord({bool isSatisfied = true}) =>
    DesiredDnsRecord(
      name: 'gitea',
      content: '203.0.113.10',
      isSatisfied: isSatisfied,
    );
