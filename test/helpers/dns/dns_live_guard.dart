import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/http_link_header.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/rest_api_map.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/utils/dns_txt.dart';

import 'dns_record_scope.dart';

class DnsLiveGuard {
  DnsLiveGuard({
    required this.providerType,
    required this.scope,
    this.beforeDispatch,
  });

  final DnsProviderType providerType;
  final DnsRecordScope scope;
  final Future<void> Function()? beforeDispatch;
  final Map<String, _OwnedRecord> _owned = {};
  final Map<RequestOptions, List<_OwnedRecord>> _pending = {};
  RestApiClientFactory? _factory;
  BaseOptions? _options;
  String? _zoneId;
  bool _ready = false;
  String? _requestFailure;

  String? get requestFailure => _requestFailure;

  String get _host => switch (providerType) {
    DnsProviderType.cloudflare => 'api.cloudflare.com',
    DnsProviderType.digitalOcean => 'api.digitalocean.com',
    DnsProviderType.desec => 'desec.io',
    DnsProviderType.porkbun => 'api.porkbun.com',
    _ => throw StateError('Unsupported DNS test provider.'),
  };

  String get _recordsPath => switch (providerType) {
    DnsProviderType.cloudflare =>
      '/client/v4/zones/${_zoneId ?? ""}/dns_records',
    DnsProviderType.digitalOcean => '/v2/domains/${scope.zoneName}/records',
    DnsProviderType.desec => '/api/v1/domains/${scope.zoneName}/rrsets/',
    DnsProviderType.porkbun => '/api/json/v3/dns/retrieve/${scope.zoneName}',
    _ => throw StateError('Unsupported DNS test provider.'),
  };

  RestApiClientFactory wrap(final RestApiClientFactory inner) {
    Dio create(final BaseOptions options) {
      _options = options;
      return inner(options)
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (final request, final handler) async {
              _requestFailure = null;
              request
                ..followRedirects = false
                ..connectTimeout = const Duration(seconds: 20)
                ..receiveTimeout = const Duration(seconds: 30)
                ..sendTimeout = const Duration(seconds: 30);
              try {
                await _validate(request);
                await beforeDispatch?.call();
                handler.next(request);
              } catch (_) {
                handler.reject(
                  DioException(
                    requestOptions: request,
                    error: StateError(
                      'DNS test request is outside the permitted session scope.',
                    ),
                  ),
                );
              }
            },
            onResponse: (final response, final handler) {
              if ((response.statusCode ?? 0) >= 400) {
                _requestFailure = 'HTTP ${response.statusCode}';
              }
              try {
                _observe(response);
                handler.next(response);
              } catch (_) {
                handler.reject(
                  DioException(
                    requestOptions: response.requestOptions,
                    error: StateError(
                      'DNS test response did not establish resource ownership.',
                    ),
                  ),
                );
              }
            },
            onError: (final error, final handler) {
              final status = error.response?.statusCode;
              _requestFailure = status != null
                  ? 'HTTP $status'
                  : '${error.type.name} (cause: ${error.error?.runtimeType ?? "none"})';
              if (status != null && status >= 400 && status < 500) {
                _pending.remove(error.requestOptions);
              }
              handler.next(error);
            },
          ),
        );
    }

    return _factory = create;
  }

  bool _isRead(final RequestOptions request) {
    final path = request.uri.path;
    final reads = switch (providerType) {
      DnsProviderType.cloudflare => [
        '/client/v4/zones',
        '/client/v4/user/tokens/verify',
        if (_zoneId != null) _recordsPath,
      ],
      DnsProviderType.digitalOcean => [
        '/v2/account',
        '/v2/domains',
        _recordsPath,
      ],
      DnsProviderType.desec => [
        '/api/v1/domains/',
        '/api/v1/domains',
        _recordsPath,
      ],
      DnsProviderType.porkbun => [
        '/api/json/v3/ping',
        '/api/json/v3/domain/listAll',
        _recordsPath,
      ],
      _ => <String>[],
    };
    return reads.contains(path) &&
        (request.method == 'GET' ||
            (providerType == DnsProviderType.porkbun &&
                request.method == 'POST'));
  }

  Future<void> _validate(final RequestOptions request) async {
    final uri = request.uri;
    if (uri.scheme != 'https' ||
        uri.host != _host ||
        uri.port != 443 ||
        uri.userInfo.isNotEmpty) {
      throw StateError('Foreign DNS endpoint.');
    }
    if (_isRead(request)) {
      return;
    }
    if (!_ready) {
      throw StateError('DNS preflight has not completed.');
    }
    final path = uri.path;
    final deletePrefix = providerType == DnsProviderType.porkbun
        ? '/api/json/v3/dns/delete/${scope.zoneName}/'
        : '$_recordsPath/';
    final deletesById =
        (providerType == DnsProviderType.porkbun && request.method == 'POST') ||
        request.method == 'DELETE';
    if (deletesById && path.startsWith(deletePrefix)) {
      final id = path.substring(deletePrefix.length);
      final record = _owned[id];
      if (id.isEmpty || id.contains('/') || record == null) {
        throw StateError('Unowned record ID.');
      }
      return;
    }
    final createPath = providerType == DnsProviderType.porkbun
        ? '/api/json/v3/dns/create/${scope.zoneName}'
        : _recordsPath;
    if (path != createPath ||
        (request.method != 'POST' &&
            !(providerType == DnsProviderType.desec &&
                request.method == 'PUT'))) {
      throw StateError('Unsupported DNS mutation.');
    }
    final bodies = providerType == DnsProviderType.desec
        ? (request.data as List).cast<Map<String, dynamic>>()
        : [Map<String, dynamic>.from(request.data as Map)];
    if (bodies.isEmpty) {
      throw StateError('Empty DNS mutation.');
    }
    final records = bodies
        .map((final body) => _decode(body, fromRequest: true))
        .toList();
    if (records.any((final record) => !scope.containsOwner(record.name))) {
      throw StateError('Foreign DNS owner.');
    }
    if (providerType == DnsProviderType.desec) {
      final current = await _readAll();
      for (final record in records) {
        final existing = current
            .where((final item) => item.key == record.key)
            .toList();
        if (existing.isNotEmpty) {
          final owned = _owned[record.key];
          if (owned == null) {
            throw StateError('Unowned RRset.');
          }
          _requireUnchanged(owned, current);
        }
      }
    }
    _pending[request] = records;
  }

  void _observe(final Response<dynamic> response) {
    final request = response.requestOptions;
    final status = response.statusCode ?? 0;
    if (status < 200 || status >= 300) {
      return;
    }
    final data = response.data;
    if (providerType == DnsProviderType.cloudflare &&
        request.uri.path == '/client/v4/zones') {
      for (final value in (data as Map)['result'] as List) {
        final zone = value as Map<String, dynamic>;
        if (zone['name'] == scope.zoneName &&
            zone['id'] is String &&
            RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(zone['id'] as String)) {
          _zoneId = zone['id'] as String;
        }
      }
    }
    if (_isRead(request)) {
      return;
    }
    if (data is Map &&
        (data['success'] == false || data['status'] == 'ERROR')) {
      _pending.remove(request);
      throw StateError('Provider rejected the DNS mutation.');
    }
    if (request.method == 'DELETE' ||
        request.uri.path.contains('/dns/delete/')) {
      _owned.remove(request.uri.pathSegments.last);
      return;
    }
    final pending = _pending[request];
    if (pending == null) {
      return;
    }
    if (providerType == DnsProviderType.desec) {
      if (data is! List) {
        throw StateError('Missing RRset response.');
      }
      for (final record in pending) {
        if (record.values.isEmpty) {
          _owned.remove(record.key);
        } else {
          final returned = data
              .map(
                (final item) => _decode(Map<String, dynamic>.from(item as Map)),
              )
              .where((final item) => item.key == record.key)
              .toList();
          if (returned.length != 1 || !returned.single.sameValues(record)) {
            throw StateError('Unknown RRset result.');
          }
          _owned[record.key] = returned.single;
        }
      }
    } else {
      final Map<String, dynamic> returned;
      switch (providerType) {
        case DnsProviderType.cloudflare:
          returned = Map<String, dynamic>.from((data as Map)['result'] as Map);
        case DnsProviderType.digitalOcean:
          returned = Map<String, dynamic>.from(
            (data as Map)['domain_record'] as Map,
          );
        case DnsProviderType.porkbun:
          returned = {
            ...Map<String, dynamic>.from(request.data as Map),
            'id': (data as Map)['id'],
          };
        case DnsProviderType.desec:
        case DnsProviderType.unknown:
          throw StateError('Unsupported DNS record response.');
      }
      final record = _decode(
        returned,
        fromRequest: providerType == DnsProviderType.porkbun,
      );
      if (record.id == null ||
          record.id!.isEmpty ||
          record.id == 'null' ||
          record.id!.contains('/') ||
          record.key != pending.single.key ||
          !record.sameValues(pending.single)) {
        throw StateError('Unknown created record.');
      }
      _owned[record.id!] = record;
    }
    _pending.remove(request);
  }

  _OwnedRecord _decode(
    final Map<String, dynamic> data, {
    final bool fromRequest = false,
  }) {
    final owner =
        (providerType == DnsProviderType.desec ? data['subname'] : data['name'])
            as String;
    final relative =
        providerType == DnsProviderType.desec ||
        providerType == DnsProviderType.digitalOcean ||
        (providerType == DnsProviderType.porkbun && fromRequest);
    final name = relative
        ? scope.relativeOwner(owner)
        : scope.absoluteOwner(owner);
    final values = providerType == DnsProviderType.desec
        ? (data['records'] as List).cast<String>().toList()
        : [
            (providerType == DnsProviderType.digitalOcean
                        ? data['data']
                        : data['content'])
                    as String? ??
                jsonEncode(data['data']),
          ];
    if ((providerType == DnsProviderType.cloudflare ||
            providerType == DnsProviderType.desec) &&
        data['type'] == 'TXT') {
      for (var i = 0; i < values.length; i++) {
        values[i] = decodeDnsTxt(values[i]);
      }
    }
    if (providerType == DnsProviderType.digitalOcean && data['type'] == 'MX') {
      for (var i = 0; i < values.length; i++) {
        values[i] = values[i].replaceFirst(RegExp(r'\.$'), '');
      }
    }
    return _OwnedRecord(
      name: name,
      type: data['type'] as String,
      values: values..sort(),
      id: data['id']?.toString(),
      ttl: int.parse('${data['ttl']}'),
      priority: int.tryParse('${data['priority'] ?? data['prio']}'),
    );
  }

  Future<List<_OwnedRecord>> _readAll() async {
    if (_options == null ||
        _factory == null ||
        (providerType == DnsProviderType.cloudflare && _zoneId == null)) {
      throw StateError('DNS account must be discovered before preflight.');
    }
    final client = _factory!(_options!.copyWith(baseUrl: 'https://$_host'));
    final records = <_OwnedRecord>[];
    final seen = <String>{};
    int? expectedCount;
    int? expectedPages;
    String? next = providerType == DnsProviderType.desec
        ? '$_recordsPath?cursor='
        : _recordsPath;
    try {
      while (next != null) {
        if (!seen.add(next) || seen.length > 1000) {
          throw StateError('Invalid DNS pagination.');
        }
        final response = await client.get<dynamic>(next);
        if ((response.statusCode ?? 0) < 200 ||
            (response.statusCode ?? 0) >= 300) {
          throw StateError('DNS read failed.');
        }
        final data = response.data;
        final List<dynamic> items;
        switch (providerType) {
          case DnsProviderType.cloudflare:
            final body = data as Map;
            if (body['success'] != true) {
              throw StateError('Incomplete Cloudflare read.');
            }
            items = body['result'] as List;
            final info = body['result_info'] as Map;
            final page = info['page'] as int;
            final pages = info['total_pages'] as int;
            final total = info['total_count'] as int;
            expectedCount ??= total;
            expectedPages ??= pages;
            if (info['count'] != items.length ||
                total != expectedCount ||
                pages != expectedPages ||
                total < 0) {
              throw StateError('Incomplete Cloudflare record counts.');
            }
            if (page != seen.length || pages < 1) {
              throw StateError('Invalid DNS pagination.');
            }
            next = page < pages ? '$_recordsPath?page=${page + 1}' : null;
          case DnsProviderType.digitalOcean:
            final body = data as Map;
            items = body['domain_records'] as List;
            final links = body['links'] as Map;
            next = (links['pages'] as Map?)?['next'] as String?;
            if (next == null &&
                records.length + items.length !=
                    (body['meta'] as Map)['total']) {
              throw StateError('Incomplete DigitalOcean read.');
            }
          case DnsProviderType.porkbun:
            final body = data as Map;
            if (body['status'] != 'SUCCESS') {
              throw StateError('Incomplete Porkbun read.');
            }
            items = body['records'] as List;
            next = null;
          case DnsProviderType.desec:
            items = data as List;
            final link = nextPageLink(response.headers['link'] ?? const []);
            next = link == null
                ? null
                : response.requestOptions.uri.resolveUri(link).toString();
            if (response.statusCode == 206 && next == null) {
              throw StateError('Incomplete deSEC read.');
            }
          case DnsProviderType.unknown:
            throw StateError('Unsupported DNS test provider.');
        }
        records.addAll(
          items.map(
            (final item) => _decode(Map<String, dynamic>.from(item as Map)),
          ),
        );
      }
      if (expectedCount != null && records.length != expectedCount) {
        throw StateError('Incomplete Cloudflare listing.');
      }
      return records;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> preflight() async {
    if (_ready) {
      throw StateError('DNS session already started.');
    }
    final records = await _readAll();
    if (records.any(
      (final record) =>
          scope.containsOwner(record.name) ||
          ((record.type == 'CNAME' || record.type == 'DNAME') &&
              'sp-vcr.${scope.zoneName}'.endsWith('.${record.name}')),
    )) {
      throw StateError(
        'DNS test subtree is occupied. Remove leftovers manually before retrying.',
      );
    }
    _ready = true;
  }

  void _requireUnchanged(
    final _OwnedRecord owned,
    final List<_OwnedRecord> records,
  ) {
    final current = records
        .where(
          (final record) => providerType == DnsProviderType.desec
              ? record.key == owned.key
              : record.id == owned.id,
        )
        .toList();
    if (current.length != 1 || !current.single.sameValues(owned)) {
      throw StateError('DNS record ownership changed.');
    }
  }

  Future<void> cleanup() async {
    if (!_ready) {
      return;
    }
    final records = await _readAll();
    final errors = <Object>[];
    final uncertain = <String>{};
    for (final pending in _pending.values.expand((final entries) => entries)) {
      if (records.any((final record) => record.key == pending.key)) {
        uncertain.add(pending.key);
        errors.add(
          StateError(
            'DNS write outcome is unknown. Inspect sp-vcr leftovers manually.',
          ),
        );
      }
    }
    final remaining = <_OwnedRecord>[];
    for (final owned in _owned.values) {
      if (uncertain.contains(owned.key)) {
        continue;
      }
      final current = records.where(
        (final record) => providerType == DnsProviderType.desec
            ? record.key == owned.key
            : record.id == owned.id,
      );
      if (current.isNotEmpty) {
        try {
          _requireUnchanged(owned, records);
          remaining.add(owned);
        } catch (error) {
          errors.add(error);
        }
      }
    }
    for (final record in remaining) {
      final client = _factory!(_options!.copyWith(baseUrl: 'https://$_host'));
      try {
        switch (providerType) {
          case DnsProviderType.desec:
            await client.put<dynamic>(
              _recordsPath,
              data: [
                {
                  'subname': record.name.substring(
                    0,
                    record.name.length - scope.zoneName.length - 1,
                  ),
                  'type': record.type,
                  'ttl': record.ttl,
                  'records': <String>[],
                },
              ],
            );
          case DnsProviderType.porkbun:
            await client.post<dynamic>(
              '/api/json/v3/dns/delete/${scope.zoneName}/${record.id}',
            );
          case DnsProviderType.cloudflare:
          case DnsProviderType.digitalOcean:
            await client.delete<dynamic>('$_recordsPath/${record.id}');
          case DnsProviderType.unknown:
            throw StateError('Unsupported DNS test provider.');
        }
      } catch (error) {
        errors.add(error);
      } finally {
        client.close(force: true);
      }
    }
    try {
      if ((await _readAll()).any(
        (final record) => scope.containsOwner(record.name),
      )) {
        errors.add(StateError('DNS test records remain after cleanup.'));
      }
    } catch (error) {
      errors.add(error);
    }
    if (errors.isNotEmpty) {
      throw DnsCleanupFailure(errors);
    }
    _owned.clear();
    _pending.clear();
    _ready = false;
  }
}

class DnsCleanupFailure extends StateError {
  DnsCleanupFailure(final List<Object> errors)
    : errors = List.unmodifiable(errors),
      super(
        'Some DNS test records could not be cleaned. Inspect sp-vcr leftovers.',
      );
  final List<Object> errors;
}

class _OwnedRecord {
  _OwnedRecord({
    required this.name,
    required this.type,
    required this.values,
    required this.ttl,
    this.id,
    this.priority,
  });
  final String name;
  final String type;
  final List<String> values;
  final int ttl;
  final String? id;
  final int? priority;
  String get key => '$name/$type';
  bool sameValues(final _OwnedRecord other) =>
      key == other.key &&
      ttl == other.ttl &&
      (type != 'MX' || priority == other.priority) &&
      jsonEncode(values) == jsonEncode(other.values);
}
