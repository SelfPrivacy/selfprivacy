part of 'dns_records_cubit.dart';

enum DnsRecordsStatus { uninitialized, refreshing, good, error }

class DnsRecordsState extends Equatable {
  DnsRecordsState({
    this.dnsState = DnsRecordsStatus.uninitialized,
    List<DesiredDnsRecord> dnsRecords = const [],
  }) : dnsRecords = List.unmodifiable(dnsRecords);

  final DnsRecordsStatus dnsState;
  final List<DesiredDnsRecord> dnsRecords;

  @override
  List<Object> get props => [dnsState, dnsRecords];

  DnsRecordsState copyWith({
    DnsRecordsStatus? dnsState,
    List<DesiredDnsRecord>? dnsRecords,
  }) => DnsRecordsState(
    dnsState: dnsState ?? this.dnsState,
    dnsRecords: dnsRecords ?? this.dnsRecords,
  );
}
