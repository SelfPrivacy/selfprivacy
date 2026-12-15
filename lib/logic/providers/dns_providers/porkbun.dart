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
    final bool isWithToken = true,
    final String? token,
    final String? tokenId,
    this.clientFactory,
  }) : _api = PorkbunApi(
         isWithToken: isWithToken,
         token: token ?? '',
         tokenId: tokenId ?? '',
         clientFactory: clientFactory,
       );

  PorkbunApi api({final bool getInitialized = true}) => getInitialized
      ? _api
      : PorkbunApi(isWithToken: false, clientFactory: clientFactory);

  final PorkbunApi _api;
  final RestApiClientFactory? clientFactory;
}

class PorkbunDnsProvider extends DnsProvider {
  PorkbunDnsProvider({final RestApiClientFactory? clientFactory})
    : _adapter = ApiAdapter(isWithToken: false, clientFactory: clientFactory);
  PorkbunDnsProvider.load({
    required final bool isAuthorized,
    final String? token,
    final String? tokenId,
    final RestApiClientFactory? clientFactory,
  }) : _adapter = ApiAdapter(
         isWithToken: isAuthorized,
         token: token,
         tokenId: tokenId,
         clientFactory: clientFactory,
       );

  final ApiAdapter _adapter;

  String _recordName(final PorkbunDnsRecord record, final ServerDomain domain) {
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
    final DnsProviderCredential credential,
  ) async {
    if (credential.tokenId == null) {
      return GenericResult(
        success: false,
        data: false,
        message: 'Token ID is required for Porkbun',
      );
    }
    final api = _adapter.api(getInitialized: false);
    return api.isApiTokenValid(credential.token, credential.tokenId ?? '');
  }

  @override
  ProviderCredentialDetails getCredentialDetails() => ProviderCredentialDetails(
    resources: _adapter.api().getDomains().then(
      (final result) => GenericResult(
        success: result.success,
        code: result.code,
        data: result.data
            .where((final domain) => domain.apiAccess == 1)
            .map((final domain) => domain.domain)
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
        .map<ServerDomain>((final el) => el.toServerDomain())
        .toList();

    return GenericResult(success: true, data: domains);
  }

  @override
  Future<GenericResult<void>> createDomainRecords({
    required final List<DnsRecord> records,
    required final ServerDomain domain,
  }) async {
    final List<PorkbunDnsRecord> porkbunRecords = records
        .map<PorkbunDnsRecord>(
          (final e) => PorkbunDnsRecord.fromDnsRecord(e, domain.domainName),
        )
        .toList();

    final existingResult = await _adapter.api().getDnsRecords(
      domainName: domain.domainName,
    );
    if (existingResult.success && existingResult.data.isNotEmpty) {
      final Set<String?> newARecordNames = porkbunRecords
          .where((final r) => r.type == 'A' || r.type == 'AAAA')
          .map((final r) => r.name.toLowerCase())
          .toSet();
      final List<PorkbunDnsRecord> conflictsToRemove = existingResult.data
          .where(
            (final existing) =>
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

    return _adapter.api().createMultipleDnsRecords(
      domainName: domain.domainName,
      records: porkbunRecords,
    );
  }

  @override
  Future<GenericResult<void>> removeDomainRecords({
    required final List<DnsRecord> records,
    required final ServerDomain domain,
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
          (final record) =>
              PorkbunDnsRecord.fromDnsRecord(record, domain.domainName),
        )
        .toList();

    final List<PorkbunDnsRecord> porkbunRecords = result.data
      ..removeWhere(
        (final porkbunRecord) => !selfprivacyRecords.any(
          (final selfprivacyRecord) =>
              selfprivacyRecord.type == porkbunRecord.type &&
              selfprivacyRecord.name.toLowerCase() ==
                  _recordName(porkbunRecord, domain),
        ),
      );

    return _adapter.api().removeRecords(
      domainName: domain.domainName,
      records: porkbunRecords,
    );
  }

  @override
  Future<GenericResult<void>> updateDnsRecords({
    required final List<DnsRecord> newRecords,
    required final ServerDomain domain,
    final List<DnsRecord>? oldRecords,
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
          (final record) =>
              PorkbunDnsRecord.fromDnsRecord(record, domain.domainName),
        )
        .toList();

    final List<PorkbunDnsRecord>? oldSelfprivacyRecords = oldRecords
        ?.map(
          (final record) =>
              PorkbunDnsRecord.fromDnsRecord(record, domain.domainName),
        )
        .toList();

    final List<PorkbunDnsRecord> porkbunRecords = result.data;

    // Select records to delete by matching against porkbunRecords so that the
    // entries carry the API-assigned IDs required by removeRecords.
    final List<PorkbunDnsRecord> recordsToDelete = porkbunRecords
        .where(
          (final existing) => newSelfprivacyRecords.any(
            (final newRecord) =>
                newRecord.type == existing.type &&
                newRecord.name.toLowerCase() == _recordName(existing, domain),
          ),
        )
        .toList();

    if (oldSelfprivacyRecords != null) {
      recordsToDelete.addAll(
        porkbunRecords.where(
          (final existing) =>
              oldSelfprivacyRecords.any(
                (final oldRecord) =>
                    oldRecord.type == existing.type &&
                    oldRecord.name.toLowerCase() ==
                        _recordName(existing, domain),
              ) &&
              !newSelfprivacyRecords.any(
                (final newRecord) =>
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

    return _adapter.api().createMultipleDnsRecords(
      domainName: domain.domainName,
      records: newSelfprivacyRecords,
    );
  }

  @override
  Future<GenericResult<List<DnsRecord>>> getDnsRecords({
    required final ServerDomain domain,
  }) {
    final List<DnsRecord> records = [];
    return _adapter.api().getDnsRecords(domainName: domain.domainName).then((
      final result,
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
  Future<GenericResult<bool>> validateDomainAccess(
    final String domainName,
  ) async {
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
    final DnsRecord record,
    final ServerDomain domain,
  ) => _adapter.api().createMultipleDnsRecords(
    domainName: domain.domainName,
    records: [PorkbunDnsRecord.fromDnsRecord(record, domain.domainName)],
  );
}
