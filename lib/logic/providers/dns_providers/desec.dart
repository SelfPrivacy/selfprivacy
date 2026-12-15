import 'package:selfprivacy/logic/api_maps/rest_maps/dns_providers/desec/desec_api.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/rest_api_map.dart';
import 'package:selfprivacy/logic/models/hive/dns_provider_credential.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/json/dns_providers/desec/desec_dns_info.dart';
import 'package:selfprivacy/logic/models/json/dns_records.dart';
import 'package:selfprivacy/logic/models/provider_credential_details.dart';
import 'package:selfprivacy/logic/providers/dns_providers/dns_provider.dart';

class ApiAdapter {
  ApiAdapter({
    final bool isWithToken = true,
    final String? token,
    this.clientFactory,
  }) : _api = DesecApi(
         isWithToken: isWithToken,
         token: token ?? '',
         clientFactory: clientFactory,
       );

  DesecApi api({final bool getInitialized = true}) => getInitialized
      ? _api
      : DesecApi(isWithToken: false, clientFactory: clientFactory);

  final DesecApi _api;
  final RestApiClientFactory? clientFactory;
}

class DesecDnsProvider extends DnsProvider {
  DesecDnsProvider({final RestApiClientFactory? clientFactory})
    : _adapter = ApiAdapter(isWithToken: false, clientFactory: clientFactory);
  DesecDnsProvider.load({
    required final bool isAuthorized,
    final String? token,
    final RestApiClientFactory? clientFactory,
  }) : _adapter = ApiAdapter(
         isWithToken: isAuthorized,
         token: token,
         clientFactory: clientFactory,
       );

  final ApiAdapter _adapter;

  @override
  bool get isAuthorized => _adapter.api().isWithToken;

  @override
  DnsProviderType get type => DnsProviderType.desec;

  @override
  String get howToRegister => 'how_fix_domain_desec';

  @override
  Future<GenericResult<bool>> tryInitApiByToken(
    final DnsProviderCredential credential,
  ) {
    final api = _adapter.api(getInitialized: false);
    return api.isApiTokenValid(credential.token);
  }

  @override
  ProviderCredentialDetails getCredentialDetails() => ProviderCredentialDetails(
    accounts: _adapter.api().getAccountNames(),
    resources: domainList().then(
      (final result) => GenericResult(
        success: result.success,
        code: result.code,
        data: result.data.map((final domain) => domain.domainName).toList(),
      ),
    ),
  );

  @override
  Future<GenericResult<List<ServerDomain>>> domainList() async {
    List<ServerDomain> domains = [];
    final result = await _adapter.api().getDomains();
    if (result.data.isEmpty || !result.success) {
      return GenericResult(
        success: result.success,
        data: domains,
        code: result.code,
        message: result.message,
      );
    }

    domains = result.data
        .map<ServerDomain>((final el) => el.toServerDomain())
        .toList();

    return GenericResult(success: true, data: domains);
  }

  @override
  Future<GenericResult<void>> createDomainRecords({
    required final List<DnsRecord> records,
    required final ServerDomain domain,
  }) {
    final List<DesecDnsRecord> bulkRecords = [];
    for (final DnsRecord record in records) {
      bulkRecords.add(DesecDnsRecord.fromDnsRecord(record, domain.domainName));
    }

    return _adapter.api().createMultipleDnsRecords(
      domainName: domain.domainName,
      records: bulkRecords,
    );
  }

  @override
  Future<GenericResult<void>> removeDomainRecords({
    required final List<DnsRecord> records,
    required final ServerDomain domain,
  }) {
    final List<DesecDnsRecord> bulkRecords = [];
    for (final DnsRecord record in records) {
      final desecRecord = DesecDnsRecord.fromDnsRecord(
        record,
        domain.domainName,
      );
      bulkRecords.add(
        /// Yes, it looks weird, but exactly forcing 'records' field
        /// to empty array signals deSEC to remove the DNS record completely
        /// https://desec.readthedocs.io/en/latest/dns/rrsets.html#deleting-an-rrset
        DesecDnsRecord(
          subname: desecRecord.subname,
          type: desecRecord.type,
          ttl: desecRecord.ttl,
          records: [],
        ),
      );
    }

    return _adapter.api().putRecords(
      domainName: domain.domainName,
      records: bulkRecords,
    );
  }

  @override
  Future<GenericResult<void>> updateDnsRecords({
    required final List<DnsRecord> newRecords,
    required final ServerDomain domain,
    final List<DnsRecord>? oldRecords,
  }) async {
    if (oldRecords != null) {
      final removed = await removeDomainRecords(
        records: oldRecords,
        domain: domain,
      );
      if (!removed.success) {
        return removed;
      }
    }

    final List<DesecDnsRecord> bulkRecords = [];
    for (final DnsRecord record in newRecords) {
      bulkRecords.add(DesecDnsRecord.fromDnsRecord(record, domain.domainName));
    }

    return _adapter.api().putRecords(
      domainName: domain.domainName,
      records: bulkRecords,
    );
  }

  @override
  Future<GenericResult<List<DnsRecord>>> getDnsRecords({
    required final ServerDomain domain,
  }) async {
    final List<DnsRecord> records = [];
    final result = await _adapter.api().getDnsRecords(domain.domainName);
    if (result.data.isEmpty || !result.success) {
      return GenericResult(
        success: result.success,
        data: records,
        code: result.code,
        message: result.message,
      );
    }

    try {
      for (final record in result.data) {
        records.add(record.toDnsRecord(domain.domainName));
      }
    } catch (e) {
      return GenericResult(
        success: false,
        data: records,
        message: e.toString(),
      );
    }

    return GenericResult(success: true, data: records);
  }

  @override
  Future<GenericResult<void>> setDnsRecord(
    final DnsRecord record,
    final ServerDomain domain,
  ) async {
    final result = await _adapter.api().createMultipleDnsRecords(
      domainName: domain.domainName,
      records: [DesecDnsRecord.fromDnsRecord(record, domain.domainName)],
    );

    return GenericResult(success: result.success, data: null);
  }
}
