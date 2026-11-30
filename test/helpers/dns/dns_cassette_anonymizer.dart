import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../fixtures/dns_txt_values.dart';

part 'dns_cassette_provider_rules.dart';

typedef _Rule = Object? Function(Object?);

Future<File> anonymizeDnsCassetteFile({
  required final String provider,
  required final String zone,
  required final File input,
  required final File output,
}) async {
  final destination = await _protectedOutput(output);
  final Map<String, dynamic> cassette;
  try {
    cassette = _map(jsonDecode(await input.readAsString()));
  } on FormatException {
    throw const FormatException('Invalid DNS cassette JSON.');
  }
  final result = anonymizeDnsCassette(cassette, provider: provider, zone: zone);
  final encoded = '${const JsonEncoder.withIndent('  ').convert(result)}\n';
  await destination.create(exclusive: true);
  try {
    await destination.writeAsString(encoded, flush: true);
  } catch (_) {
    await destination.delete();
    rethrow;
  }
  return output;
}

Future<File> _protectedOutput(final File output) async {
  final parent = Directory(await output.parent.resolveSymbolicLinks());
  if (parent.statSync().mode & 0x12 != 0) {
    throw const FileSystemException(
      'The output directory must not be writable by other users.',
    );
  }
  var ancestor = parent.parent;
  while (true) {
    final mode = ancestor.statSync().mode;
    if (mode & 0x12 != 0 && mode & 0x200 == 0) {
      throw const FileSystemException(
        'The output path has a shared writable ancestor.',
      );
    }
    final next = ancestor.parent;
    if (next.path == ancestor.path) {
      break;
    }
    ancestor = next;
  }
  return File(
    '${parent.path}${Platform.pathSeparator}${output.uri.pathSegments.last}',
  );
}

Map<String, dynamic> anonymizeDnsCassette(
  final Map<String, dynamic> cassette, {
  required final String provider,
  required final String zone,
}) {
  try {
    return _DnsAnonymizer(provider, zone).transform(cassette);
  } on FormatException catch (_, stack) {
    Error.throwWithStackTrace(
      const FormatException('Unsupported DNS cassette structure.'),
      stack,
    );
  }
}

Never _invalid() =>
    throw const FormatException('Unsupported DNS cassette structure.');

Map<String, dynamic> _map(final Object? value) =>
    value is Map<String, dynamic> ? value : _invalid();

String _string(final Object? value) => value is String ? value : _invalid();

void _require(final Map<String, dynamic> value, final Set<String> fields) {
  if (fields.any((final key) => !value.containsKey(key))) {
    _invalid();
  }
}

Object _number(final Object? value) =>
    value is num || (value is String && num.tryParse(value) != null)
    ? value!
    : _invalid();

bool _boolean(final Object? value) => value is bool ? value : _invalid();

String _timestamp(final Object? value) {
  final text = _string(value);
  return DateTime.tryParse(text) != null ? text : _invalid();
}

String _redact(final Object? value) => _string(value).isEmpty ? '' : '******';

_Rule _list(final _Rule transform) =>
    (final value) => value is List
    ? value.map((final item) => item == null ? null : transform(item)).toList()
    : _invalid();

Map<String, dynamic> _object(
  final Object? value,
  final Map<String, _Rule> rules,
) {
  final object = _map(value);
  if (object.keys.any((final key) => !rules.containsKey(key))) {
    _invalid();
  }
  return {
    for (final entry in object.entries)
      entry.key: entry.value == null ? null : rules[entry.key]!(entry.value),
  };
}

Map<String, _Rule> _fields(final String names, final _Rule rule) => {
  for (final name in names.split(' ')) name: rule,
};

_Rule _literal(final Set<String> values) =>
    (final value) => values.contains(value) ? value : _invalid();

String _dnsType(final Object? value) => _string(
  _literal({
    'A',
    'AAAA',
    'ALIAS',
    'CAA',
    'CNAME',
    'DS',
    'MX',
    'NS',
    'PTR',
    'SOA',
    'SRV',
    'TXT',
  })(value),
);

enum _Resource { check, zones, records }

typedef _Route = ({_Resource resource, List<String> path});
typedef _ProviderRules = ({
  String host,
  _Route Function(List<String>) route,
  _Rule request,
  _Rule Function(_Resource, Uri) response,
  String? domainListKey,
  String domainNameKey,
});

class _DnsAnonymizer {
  _DnsAnonymizer(final String provider, final String zone)
    : zone = zone.toLowerCase().replaceFirst(RegExp(r'\.$'), '') {
    final labels = this.zone.split('.');
    if (this.zone.length > 253 ||
        labels.length < 2 ||
        labels.any(
          (final label) => !RegExp(
            r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$',
          ).hasMatch(label),
        )) {
      _invalid();
    }
    _zones[this.zone] = 'example.org';
    _rules = _providerRules(provider, this);
  }

  final String zone;
  late final _ProviderRules _rules;
  final _zones = <String, String>{};
  final _names = <String, String>{};
  final _owners = <String, String>{};
  final _ids = <String, int>{};
  final _ipv4 = <InternetAddress, String>{};
  final _ipv6 = <InternetAddress, String>{};
  final _cursors = <String, String>{};
  final _quotas = <String, String>{};

  Map<String, dynamic> transform(final Map<String, dynamic> input) {
    if (input['cassetteFormatVersion'] is! int ||
        input['cassetteFormatVersion'] != 1 ||
        input['interactions'] is! List) {
      _invalid();
    }
    for (final entry in input['interactions'] as List) {
      final request = _map(_map(entry)['request']);
      if (_target(Uri.parse(_string(request['uri']))).resource !=
          _Resource.zones) {
        continue;
      }
      final raw = _map(_map(entry)['response'])['body'];
      if (raw is! String || raw.isEmpty) {
        continue;
      }
      final data = jsonDecode(raw);
      final domains = _rules.domainListKey == null
          ? data
          : _map(data)[_rules.domainListKey];
      if (domains is List) {
        for (final domain in domains) {
          final name = _map(domain)[_rules.domainNameKey];
          if (name is String) {
            _zones.putIfAbsent(
              name.toLowerCase(),
              () => 'unrelated${_zones.length}.example.net',
            );
          }
        }
      }
    }
    return _object(input, {
      'cassetteFormatVersion': _number,
      'interactions': _list(_interaction),
    });
  }

  Map<String, dynamic> _interaction(final Object? value) {
    final input = _map(value);
    _require(input, {'duration', 'recorded_at', 'request', 'response'});
    _number(input['duration']);
    _timestamp(input['recorded_at']);
    final uri = Uri.parse(_string(_map(input['request'])['uri']));
    final endpoint = _target(uri).resource;
    return _object(input, {
      'duration': _number,
      'recorded_at': _timestamp,
      'request': (final value) => _element(value, endpoint, uri, request: true),
      'response': (final value) =>
          _element(value, endpoint, uri, request: false),
    });
  }

  Map<String, dynamic> _element(
    final Object? value,
    final _Resource endpoint,
    final Uri uri, {
    required final bool request,
  }) {
    final input = _map(value);
    _require(input, {
      'body',
      'headers',
      if (request) ...{'method', 'uri'} else 'status',
    });
    if (request) {
      _string(input['method']);
      _string(input['uri']);
    } else {
      final status = _map(input['status']);
      if (status['code'] is! int) {
        _invalid();
      }
    }
    if (input['bodyEncoding'] != null && input['bodyEncoding'] != 'text') {
      _invalid();
    }
    final rawBody = input['body'];
    if (rawBody != null && rawBody is! String) {
      _invalid();
    }
    final body = rawBody == null || rawBody == ''
        ? rawBody
        : jsonEncode(
            _body(
              jsonDecode(rawBody as String),
              endpoint,
              uri,
              request: request,
            ),
          );
    return _object(input, {
      'bodyEncoding': (final value) => value == 'text' ? value : _invalid(),
      'body': (_) => body,
      'headers': (final value) => _headers(value, uri, body as String?),
      if (request) ...{
        'method': (final value) =>
            const {'GET', 'POST', 'PATCH', 'PUT', 'DELETE'}.contains(value)
            ? value
            : _invalid(),
        'uri': (final value) => _uri(_string(value), uri),
      } else
        'status': (final value) => _object(value, {
          'code': _number,
          'message': (final value) =>
              const {
                'OK',
                'Created',
                'Accepted',
                'No Content',
                'Bad Request',
                'Unauthorized',
                'Forbidden',
                'Not Found',
                'Conflict',
                'Unprocessable Entity',
                'Too Many Requests',
                'Internal Server Error',
                'Bad Gateway',
                'Service Unavailable',
                'Gateway Timeout',
                '',
              }.contains(value)
              ? value
              : _redact(value),
        }),
    });
  }

  Object? _body(
    final Object? value,
    final _Resource resource,
    final Uri uri, {
    required final bool request,
  }) {
    if (value == null) {
      return null;
    }
    if (request) {
      return resource == _Resource.records
          ? _rules.request(value)
          : _object(value, {});
    }
    return _rules.response(resource, uri)(value);
  }

  _Rule _recordRule(
    final Map<String, _Rule> extra, {
    final String ownerKey = 'name',
    final String contentKey = 'content',
    final bool rrset = false,
  }) => (final value) {
    final record = _map(value);
    if (extra.containsKey('id') &&
        record.keys.every((final key) => key == 'id')) {
      return _object(value, {'id': extra['id']!});
    }
    final type = _dnsType(record['type']);
    final reserved = _reserved(_string(record[ownerKey]));
    String content(final Object? value) {
      if (rrset && type == 'MX') {
        final match = RegExp(r'^([0-9]+\s+)(.+)$').firstMatch(_string(value));
        if (match == null) {
          _invalid();
        }
        return '${match[1]}${_domain(match[2])}';
      }
      return _content(value, type, reserved: reserved);
    }

    return _object(value, {
      'type': _dnsType,
      'ttl': _number,
      ownerKey: _owner,
      contentKey: rrset ? _list(content) : content,
      ..._fields(
        'created touched created_on modified_on comment_modified_on',
        _timestamp,
      ),
      ...extra,
    });
  };
  String _relative(final String value) {
    final name = value.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
    if (name == zone) {
      return '';
    }
    return name.endsWith('.$zone')
        ? name.substring(0, name.length - zone.length - 1)
        : name;
  }

  bool _reserved(final String owner) {
    final relative = _relative(owner);
    return relative == 'sp-vcr' || relative.endsWith('.sp-vcr');
  }

  String _owner(final Object? value) {
    final name = _string(value);
    if (name.isEmpty || name == '@') {
      return name;
    }
    final relative = _relative(name);
    final mapped = _reserved(name)
        ? relative
        : relative.isEmpty
        ? ''
        : _owners.putIfAbsent(relative, () => 'record${_owners.length + 1}');
    final absolute = name.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
    if (absolute == zone || absolute.endsWith('.$zone')) {
      return '${mapped.isEmpty ? "" : "$mapped."}example.org${name.endsWith('.') ? "." : ""}';
    }
    return mapped;
  }

  String _domain(final Object? value) {
    final original = _string(value);
    if (original.isEmpty || original == '@' || original == '.') {
      return original;
    }
    final name = original.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
    if (name == zone || name.endsWith('.$zone')) {
      return _owner(original);
    }
    final replacement =
        _zones[name] ??
        _names.putIfAbsent(name, () => 'host${_names.length + 1}.example.net');
    return '$replacement${original.endsWith('.') ? "." : ""}';
  }

  int _idIndex(final Object? value) {
    if (value is! String && value is! int) {
      _invalid();
    }
    return _ids.putIfAbsent(value.toString(), () => _ids.length + 1);
  }

  String _hexId(final Object? value) =>
      _idIndex(_string(value)).toRadixString(16).padLeft(32, '0');

  Object _numericId(final Object? value) {
    final index = 1000 + _idIndex(value);
    return value is int ? index : index.toString();
  }

  String _ip(final Object? value) {
    final text = _string(value);
    final address = InternetAddress.tryParse(text);
    if (address == null) {
      _invalid();
    }
    final ipv4 = address.type == InternetAddressType.IPv4;
    final mapping = ipv4 ? _ipv4 : _ipv6;
    return mapping.putIfAbsent(address, () {
      var index = mapping.length + 1;
      if (ipv4) {
        if (index >= (1 << 17) - 1) {
          _invalid();
        }
        return InternetAddress.fromRawAddress(
          Uint8List.fromList([
            198,
            18 + (index >> 16),
            (index >> 8) & 255,
            index & 255,
          ]),
        ).address;
      }
      final bytes = Uint8List(16)..setRange(0, 6, [0x20, 0x01, 0, 2, 0, 0]);
      for (var i = 15; i >= 6; i--) {
        bytes[i] = index & 255;
        index >>= 8;
      }
      if (index != 0) {
        _invalid();
      }
      return InternetAddress.fromRawAddress(bytes).address;
    });
  }

  String _content(
    final Object? value,
    final String type, {
    required final bool reserved,
  }) {
    final text = _string(value);
    if (const {'MX', 'NS', 'CNAME', 'ALIAS', 'PTR'}.contains(type)) {
      return _domain(text);
    }
    if (const {'A', 'AAAA'}.contains(type)) {
      final address = InternetAddress.tryParse(text);
      final family = type == 'A'
          ? InternetAddressType.IPv4
          : InternetAddressType.IPv6;
      if (address == null || address.type != family) {
        _invalid();
      }
      if (reserved &&
          (text.startsWith('192.0.2.') ||
              text.startsWith('203.0.113.') ||
              text.startsWith('2001:db8:'))) {
        return text;
      }
      return _ip(text);
    }
    if (type == 'TXT') {
      final synthetic = text.replaceAll(RegExp(r'"|\s'), '');
      if (reserved &&
          (synthetic == dnsTestCanary ||
              synthetic == dnsTestDkim.replaceAll(' ', '') ||
              RegExp(
                r'^v=spf1amxip4:192\.0\.2\.(10|20|99)-all$',
              ).hasMatch(synthetic) ||
              synthetic == 'v=DMARC1;p=none')) {
        return text;
      }
      return text.replaceAllMapped(RegExp(r'\\(?:[0-9]{3}|.)|[^"\\\s]'), (
        final match,
      ) {
        final token = match[0]!;
        return token == r'\"' || token == r'\\'
            ? token
            : token.startsWith(r'\')
            ? r'\120'
            : 'x';
      });
    }
    return _redact(text);
  }

  ({_Resource resource, Uri uri}) _target(final Uri uri) {
    if (uri.scheme != 'https' ||
        uri.host != _rules.host ||
        uri.port != 443 ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment) {
      _invalid();
    }
    final route = _rules.route(uri.pathSegments);
    return (
      resource: route.resource,
      uri: uri.replace(pathSegments: route.path),
    );
  }

  String _uri(final String value, final Uri base) {
    final reference = Uri.parse(value);
    final uri = base.resolveUri(reference);
    final query = uri.query
        .split('&')
        .map((final part) {
          if (part.isEmpty) {
            return part;
          }
          final split = part.indexOf('=');
          final key = Uri.decodeQueryComponent(
            split < 0 ? part : part.substring(0, split),
          );
          final raw = split < 0
              ? ''
              : Uri.decodeQueryComponent(part.substring(split + 1));
          if (key == 'cursor') {
            return raw.isEmpty
                ? part
                : 'cursor=${_cursors.putIfAbsent(raw, () => "cursor-${_cursors.length + 1}")}';
          }
          if ((const {'page', 'per_page', 'start'}.contains(key) &&
                  int.tryParse(raw) != null) ||
              (key == 'includeLabels' &&
                  const {'true', 'false'}.contains(raw))) {
            return part;
          }
          return _invalid();
        })
        .join('&');
    final mapped = _target(uri).uri.replace(query: uri.hasQuery ? query : null);
    return !reference.hasScheme && reference.path.isEmpty
        ? reference.replace(query: reference.hasQuery ? query : null).toString()
        : mapped.toString();
  }

  Map<String, String> _headers(
    final Object? value,
    final Uri base,
    final String? body,
  ) {
    final headers = _map(value);
    headers.values.forEach(_string);
    final output = <String, String>{};
    for (final entry in headers.entries) {
      final text = _string(entry.value);
      final mapped = switch (entry.key.toLowerCase()) {
        'authorization' ||
        'cookie' ||
        'set-cookie' ||
        'x-api-key' ||
        'x-secret-api-key' => _redact(text),
        'content-length' =>
          RegExp(r'^[0-9]+$').hasMatch(text)
              ? utf8.encode(body ?? '').length.toString()
              : _invalid(),
        'content-type' =>
          RegExp(
                r'^application/json(?:\s*;\s*charset=utf-?8)?$',
                caseSensitive: false,
              ).hasMatch(text)
              ? text
              : _invalid(),
        'link' => _link(text, base),
        'ratelimit' || 'ratelimit-policy' => _rateLimit(text),
        'ratelimit-limit' ||
        'ratelimit-remaining' ||
        'ratelimit-reset' ||
        'x-ratelimit-limit' ||
        'x-ratelimit-remaining' ||
        'x-ratelimit-reset' ||
        'x-ratelimit-window' => _number(text).toString(),
        'x-ratelimit-mode' => _string(
          _literal({'observe', 'enforce', 'enforced', 'disabled'})(text),
        ),
        'retry-after' => _retryAfter(text),
        _ => null,
      };
      if (mapped != null) {
        output[entry.key] = mapped;
      }
    }
    return output;
  }

  String _retryAfter(final String value) {
    if (RegExp(r'^[0-9]+$').hasMatch(value)) {
      return value;
    }
    if (!RegExp(
      r'^[A-Z][a-z]{2}, [0-9]{2} [A-Z][a-z]{2} [0-9]{4} [0-9]{2}:[0-9]{2}:[0-9]{2} GMT$',
    ).hasMatch(value)) {
      _invalid();
    }
    try {
      if (HttpDate.format(HttpDate.parse(value)) != value) {
        _invalid();
      }
    } on HttpException {
      _invalid();
    } on RangeError {
      _invalid();
    }
    return value;
  }

  String _rateLimit(final String value) {
    final quota = RegExp(r'"([^"\\]*)"((?:;\s*[qrtw]=[0-9]+)+)');
    if (value.replaceAll(quota, '').replaceAll(',', '').trim().isNotEmpty ||
        quota.allMatches(value).isEmpty) {
      _invalid();
    }
    return quota
        .allMatches(value)
        .map((final match) {
          final label = _quotas.putIfAbsent(
            match[1]!,
            () => 'quota-${_quotas.length + 1}',
          );
          return '"$label"${match[2]}';
        })
        .join(', ');
  }

  String? _link(final String value, final Uri base) {
    final link = RegExp(
      r'<([^>]*)>\s*;\s*rel="((?:first|prev|next|last|describedby)(?: (?:first|prev|next|last))*)"',
    );
    if (value.replaceAll(link, '').replaceAll(',', '').trim().isNotEmpty) {
      _invalid();
    }
    final pagination = link
        .allMatches(value)
        .where((final match) => match[2] != 'describedby')
        .map((final match) => '<${_uri(match[1]!, base)}>; rel="${match[2]}"')
        .toList();
    return pagination.isEmpty ? null : pagination.join(', ');
  }
}
