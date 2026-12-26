import 'package:selfprivacy/logic/api_maps/rest_maps/dns_providers/porkbun/porkbun_api.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/rest_api_map.dart';
import 'package:selfprivacy/logic/models/hive/dns_provider_credential.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/json/dns_providers/porkbun/porkbun_dns_info.dart';
import 'package:selfprivacy/logic/models/json/dns_records.dart';
import 'package:selfprivacy/logic/models/provider_credential_details.dart';
import 'package:selfprivacy/logic/providers/dns_providers/dns_provider.dart';

class ApiAdapter {
  ApiAdapter({
    bool isWithToken = true,
    String? token,
    String? tokenId,
    this.clientFactory,
  }) : _api = PorkbunApi(
         isWithToken: isWithToken,
         token: token ?? '',
         tokenId: tokenId ?? '',
         clientFactory: clientFactory,
       );

  PorkbunApi api({bool getInitialized = true}) => getInitialized
      ? _api
      : PorkbunApi(isWithToken: false, clientFactory: clientFactory);

  final PorkbunApi _api;
  final RestApiClientFactory? clientFactory;
}

class PorkbunDnsProvider extends DnsProvider {
  PorkbunDnsProvider({RestApiClientFactory? clientFactory})
    : _adapter = ApiAdapter(isWithToken: false, clientFactory: clientFactory);
  PorkbunDnsProvider.load({
    required bool isAuthorized,
    String? token,
    String? tokenId,
    RestApiClientFactory? clientFactory,
  }) : _adapter = ApiAdapter(
         isWithToken: isAuthorized,
         token: token,
         tokenId: tokenId,
         clientFactory: clientFactory,
       );

  final ApiAdapter _adapter;

  String _recordName(PorkbunDnsRecord record, ServerDomain domain) {
    final name = record.name.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
    final zone = domain.domainName.toLowerCase();
    if (name == zone) {
      return '';
    }
    return name.endsWith('.$zone')
        ? name.substring(0, name.length - zone.length - 1)
        : name;
  }

  @override
  bool get isAuthorized => _adapter.api().isWithToken;

  @override
  DnsProviderType get type => DnsProviderType.porkbun;

  @override
  String get howToRegister => 'how_fix_domain_porkbun';

  @override
  Future<GenericResult<bool>> tryInitApiByToken(
    DnsProviderCredential credential,
  ) async {
    if (credential.tokenId == null) {
      return GenericResult(
        success: false,
        data: false,
        message: 'Token ID is required for Porkbun',
      );
    }
    final api = _adapter.api(getInitialized: false);
    return await api.isApiTokenValid(
      credential.token,
      credential.tokenId ?? '',
    );
  }

  @override
  ProviderCredentialDetails getCredentialDetails() => ProviderCredentialDetails(
    resources: _adapter.api().getDomains().then(
      (result) => GenericResult(
        success: result.success,
        code: result.code,
        data: result.data
            .where((domain) => domain.apiAccess == 1)
            .map((domain) => domain.domain)
            .toList(),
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
        .map<ServerDomain>((el) => el.toServerDomain())
        .toList();

    return GenericResult(success: true, data: domains);
  }

  @override
  Future<GenericResult<void>> createDomainRecords({
    required List<DnsRecord> records,
    required ServerDomain domain,
  }) async {
    final List<PorkbunDnsRecord> porkbunRecords = records
        .map<PorkbunDnsRecord>(
          (e) => PorkbunDnsRecord.fromDnsRecord(e, domain.domainName),
        )
        .toList();

    final existingResult = await _adapter.api().getDnsRecords(
      domainName: domain.domainName,
    );
    if (existingResult.success && existingResult.data.isNotEmpty) {
      final Set<String?> newARecordNames = porkbunRecords
          .where((r) => r.type == 'A' || r.type == 'AAAA')
          .map((r) => r.name.toLowerCase())
          .toSet();
      final List<PorkbunDnsRecord> conflictsToRemove = existingResult.data
          .where(
            (existing) =>
                (existing.type == 'ALIAS' || existing.type == 'CNAME') &&
                newARecordNames.contains(_recordName(existing, domain)),
          )
          .toList();
      if (conflictsToRemove.isNotEmpty) {
        final deleteResult = await _adapter.api().removeRecords(
          domainName: domain.domainName,
          records: conflictsToRemove,
        );
        if (!deleteResult.success) {
          return deleteResult;
        }
      }
    }

    return await _adapter.api().createMultipleDnsRecords(
      domainName: domain.domainName,
      records: porkbunRecords,
    );
  }

  @override
  Future<GenericResult<void>> removeDomainRecords({
    required List<DnsRecord> records,
    required ServerDomain domain,
  }) async {
    final result = await _adapter.api().getDnsRecords(
      domainName: domain.domainName,
    );
    if (result.data.isEmpty || !result.success) {
      return GenericResult(
        success: result.success,
        data: null,
        code: result.code,
        message: result.message,
      );
    }

    final List<PorkbunDnsRecord> selfprivacyRecords = records
        .map(
          (record) => PorkbunDnsRecord.fromDnsRecord(record, domain.domainName),
        )
        .toList();

    final List<PorkbunDnsRecord> porkbunRecords = result.data
      ..removeWhere(
        (porkbunRecord) => !selfprivacyRecords.any(
          (selfprivacyRecord) =>
              selfprivacyRecord.type == porkbunRecord.type &&
              selfprivacyRecord.name.toLowerCase() ==
                  _recordName(porkbunRecord, domain),
        ),
      );

    return await _adapter.api().removeRecords(
      domainName: domain.domainName,
      records: porkbunRecords,
    );
  }

  @override
  Future<GenericResult<void>> updateDnsRecords({
    required List<DnsRecord> newRecords,
    required ServerDomain domain,
    List<DnsRecord>? oldRecords,
  }) async {
    final result = await _adapter.api().getDnsRecords(
      domainName: domain.domainName,
    );
    if (result.data.isEmpty || !result.success) {
      return GenericResult(
        success: result.success,
        data: null,
        code: result.code,
        message: result.message,
      );
    }

    final List<PorkbunDnsRecord> newSelfprivacyRecords = newRecords
        .map(
          (record) => PorkbunDnsRecord.fromDnsRecord(record, domain.domainName),
        )
        .toList();

    final List<PorkbunDnsRecord>? oldSelfprivacyRecords = oldRecords
        ?.map(
          (record) => PorkbunDnsRecord.fromDnsRecord(record, domain.domainName),
        )
        .toList();

    final List<PorkbunDnsRecord> porkbunRecords = result.data;

    // Select records to delete by matching against porkbunRecords so that the
    // entries carry the API-assigned IDs required by removeRecords.
    final List<PorkbunDnsRecord> recordsToDelete = porkbunRecords
        .where(
          (existing) => newSelfprivacyRecords.any(
            (newRecord) =>
                newRecord.type == existing.type &&
                newRecord.name.toLowerCase() == _recordName(existing, domain),
          ),
        )
        .toList();

    if (oldSelfprivacyRecords != null) {
      recordsToDelete.addAll(
        porkbunRecords.where(
          (existing) =>
              oldSelfprivacyRecords.any(
                (oldRecord) =>
                    oldRecord.type == existing.type &&
                    oldRecord.name.toLowerCase() ==
                        _recordName(existing, domain),
              ) &&
              !newSelfprivacyRecords.any(
                (newRecord) =>
                    newRecord.type == existing.type &&
                    newRecord.name.toLowerCase() ==
                        _recordName(existing, domain),
              ),
        ),
      );
    }

    if (recordsToDelete.isNotEmpty) {
      final deleteResult = await _adapter.api().removeRecords(
        domainName: domain.domainName,
        records: recordsToDelete,
      );
      if (!deleteResult.success) {
        return deleteResult;
      }
    }

    return await _adapter.api().createMultipleDnsRecords(
      domainName: domain.domainName,
      records: newSelfprivacyRecords,
    );
  }

  @override
  Future<GenericResult<List<DnsRecord>>> getDnsRecords({
    required ServerDomain domain,
  }) {
    final List<DnsRecord> records = [];
    return _adapter.api().getDnsRecords(domainName: domain.domainName).then((
      result,
    ) {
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
    });
  }

  @override
  Future<GenericResult<bool>> validateDomainAccess(String domainName) async {
    final result = await _adapter.api().getDnsRecords(domainName: domainName);
    if (!result.success &&
        ((result.message?.startsWith('DOMAIN_IS_NOT_OPTED_IN') ?? false) ||
            (result.message?.startsWith('API_ACCESS_DISABLED') ?? false))) {
      return GenericResult(
        success: false,
        data: false,
        message: 'initializing.porkbun_domain_not_opted_in',
      );
    }
    return GenericResult(success: result.success, data: result.success);
  }

  @override
  Future<GenericResult<void>> setDnsRecord(
    DnsRecord record,
    ServerDomain domain,
  ) => _adapter.api().createMultipleDnsRecords(
    domainName: domain.domainName,
    records: [PorkbunDnsRecord.fromDnsRecord(record, domain.domainName)],
  );
}
