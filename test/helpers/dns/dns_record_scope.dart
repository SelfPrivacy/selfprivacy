import 'package:selfprivacy/logic/models/json/dns_records.dart';
import 'package:selfprivacy/utils/network_utils.dart';

class DnsRecordScope {
  DnsRecordScope({required final String zoneName})
    : zoneName = zoneName.toLowerCase().replaceFirst(RegExp(r'\.$'), '') {
    final labels = this.zoneName.split('.');
    if (this.zoneName.length > 253 ||
        labels.length < 2 ||
        labels.any(
          (final label) => !RegExp(
            r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$',
          ).hasMatch(label),
        )) {
      throw ArgumentError('An explicit DNS zone name is required.');
    }
  }

  final String zoneName;

  String relativeOwner(final String owner) {
    if (owner.endsWith('.')) {
      throw ArgumentError('A relative owner cannot end in a dot.');
    }
    final name = owner.toLowerCase();
    return name.isEmpty || name == '@' ? zoneName : '$name.$zoneName';
  }

  String absoluteOwner(final String owner) {
    final name = owner.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
    if (name != zoneName && !name.endsWith('.$zoneName')) {
      throw ArgumentError('A listed owner must belong to the configured zone.');
    }
    return name;
  }

  String fqdn(final String owner) {
    final name = owner.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
    if (name.isEmpty || name == '@') {
      return zoneName;
    }
    if (name == zoneName || name.endsWith('.$zoneName')) {
      return name;
    }
    return '$name.$zoneName';
  }

  bool containsOwner(final String owner) {
    final name = fqdn(owner);
    return name == 'sp-vcr.$zoneName' || name.endsWith('.sp-vcr.$zoneName');
  }

  List<DnsRecord> installationRecords({required final String ipv4}) =>
      getProjectDnsRecords(isCreating: true, domainName: zoneName, ip4: ipv4)
          .map(
            (final record) => DnsRecord(
              type: record.type,
              name: record.name == zoneName || record.name == '@'
                  ? 'sp-vcr'
                  : '${record.name}.sp-vcr',
              content: record.type == 'MX'
                  ? 'sp-vcr.$zoneName'
                  : record.content,
              ttl: record.ttl,
              priority: record.priority,
              proxied: record.proxied,
            ),
          )
          .toList();
}
