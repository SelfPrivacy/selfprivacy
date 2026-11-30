part of 'dns_cassette_anonymizer.dart';

_Rule _schema(final Map<String, _Rule> fields) =>
    (final value) => _object(value, fields);

final _Rule _pagination = _schema(
  _fields('page per_page count total total_count total_pages', _number),
);
final _Rule _message = _schema({
  'code': _number,
  'message': _redact,
  'type': _redact,
});

_ProviderRules _providerRules(final String name, final _DnsAnonymizer values) =>
    switch (name) {
      'cloudflare' => _cloudflareRules(values),
      'desec' => _desecRules(values),
      'digital_ocean' => _digitalOceanRules(values),
      'porkbun' => _porkbunRules(values),
      _ => _invalid(),
    };

_ProviderRules _cloudflareRules(final _DnsAnonymizer v) {
  final identity = _schema({
    'id': v._hexId,
    'uuid': _redact,
    'name': _redact,
    'email': _redact,
    'type': _literal({'user', 'organization'}),
  });
  final zone = _schema({
    'id': v._hexId,
    'name': v._domain,
    'status': _literal({
      'active',
      'inactive',
      'pending',
      'initializing',
      'moved',
      'deactivated',
      'deleted',
    }),
    'type': _literal({'full', 'partial', 'secondary'}),
    'paused': _boolean,
    'development_mode': _number,
    ..._fields('created_on modified_on activated_on', _timestamp),
    'name_servers': _list(v._domain),
    'original_name_servers': _list(v._domain),
    'original_registrar': _redact,
    'original_dnshost': _redact,
    'vanity_name_servers': _list(v._domain),
    'vanity_name_servers_ips': _list(v._ip),
    'meta': _schema({
      ..._fields('step custom_certificate_quota page_rule_quota', _number),
      'phishing_detected': _boolean,
    }),
    for (final field in ['owner', 'account', 'tenant', 'tenant_unit'])
      field: identity,
    'permissions': _list(
      _literal({
        '#zone:read',
        '#zone_settings:read',
        '#dns_records:read',
        '#dns_records:edit',
      }),
    ),
    'plan': _schema({
      'id': v._hexId,
      'price': _number,
      ..._fields('name currency frequency legacy_id', _redact),
      ..._fields(
        'is_subscribed can_subscribe legacy_discount externally_managed',
        _boolean,
      ),
    }),
  });
  final record = v._recordRule({
    'id': v._hexId,
    'priority': _number,
    ..._fields('proxiable proxied', _boolean),
    'comment': (final value) =>
        value == 'Created by SelfPrivacy app' ? value : _redact(value),
    'tags': _list(_redact),
    'meta': _schema({}),
    'settings': _schema({}),
    'data': _schema({
      ..._fields('algorithm digest_type key_tag flags', _number),
      ..._fields('digest tag value', _redact),
    }),
  });
  return (
    host: 'api.cloudflare.com',
    domainListKey: 'result',
    domainNameKey: 'name',
    request: record,
    response: (final resource, _) => _schema({
      'result': switch (resource) {
        _Resource.check => _schema({
          'id': v._hexId,
          'status': _literal({'active', 'inactive', 'disabled', 'expired'}),
        }),
        _Resource.zones => _list(zone),
        _Resource.records =>
          (final value) => value is List ? _list(record)(value) : record(value),
      },
      'success': _boolean,
      'errors': _list(_message),
      'messages': _list(_message),
      'result_info': _pagination,
    }),
    route: (final path) => switch (path) {
      ['client', 'v4', 'user', 'tokens', 'verify'] => (
        resource: _Resource.check,
        path: path,
      ),
      ['client', 'v4', 'zones'] => (resource: _Resource.zones, path: path),
      ['client', 'v4', 'zones', final zone, 'dns_records']
          when zone.isNotEmpty =>
        (
          resource: _Resource.records,
          path: ['client', 'v4', 'zones', v._hexId(zone), 'dns_records'],
        ),
      ['client', 'v4', 'zones', final zone, 'dns_records', final record]
          when zone.isNotEmpty && record.isNotEmpty =>
        (
          resource: _Resource.records,
          path: [
            'client',
            'v4',
            'zones',
            v._hexId(zone),
            'dns_records',
            v._hexId(record),
          ],
        ),
      _ => _invalid(),
    },
  );
}

_ProviderRules _desecRules(final _DnsAnonymizer v) {
  final zone = _schema({
    'name': v._domain,
    'minimum_ttl': _number,
    ..._fields('created touched published', _timestamp),
    'status': _schema({
      'secure_since': _timestamp,
      'checked': _timestamp,
      'nameserver_status': _literal({
        'correctly_delegated',
        'incorrectly_delegated',
        'unknown',
      }),
      'security_status': _literal({'secure', 'insecure', 'unknown'}),
      'nameservers': _list(v._domain),
    }),
  });
  final record = v._recordRule(
    {'domain': v._domain, 'name': v._domain},
    ownerKey: 'subname',
    contentKey: 'records',
    rrset: true,
  );
  return (
    host: 'desec.io',
    domainListKey: null,
    domainNameKey: 'name',
    request: _list(record),
    response: (final resource, _) =>
        _list(resource == _Resource.zones ? zone : record),
    route: (final path) => switch (path) {
      ['api', 'v1', 'domains', ''] => (resource: _Resource.zones, path: path),
      ['api', 'v1', 'domains', final zone, 'rrsets', ''] when zone.isNotEmpty =>
        (
          resource: _Resource.records,
          path: ['api', 'v1', 'domains', v._domain(zone), 'rrsets', ''],
        ),
      _ => _invalid(),
    },
  );
}

_ProviderRules _digitalOceanRules(final _DnsAnonymizer v) {
  final record = v._recordRule({
    'id': v._numericId,
    ..._fields('priority port weight flags', _number),
    'tag': _redact,
  }, contentKey: 'data');
  _Rule response(final Uri uri) => _schema({
    'account': _schema({
      ..._fields(
        'droplet_limit floating_ip_limit reserved_ip_limit volume_limit',
        _number,
      ),
      ..._fields('email uuid name status_message', _redact),
      'email_verified': _boolean,
      'status': _literal({'active', 'inactive'}),
      'team': _schema({'uuid': _redact, 'name': _redact}),
    }),
    'domains': _list(
      _schema({'name': v._domain, 'ttl': _number, 'zone_file': _redact}),
    ),
    'domain_records': _list(record),
    'domain_record': record,
    'meta': _pagination,
    'links': _schema({
      'pages': _schema({
        for (final key in ['first', 'prev', 'next', 'last'])
          key: (final value) => v._uri(_string(value), uri),
      }),
    }),
    'id': _redact,
    'message': _redact,
  });
  return (
    host: 'api.digitalocean.com',
    domainListKey: 'domains',
    domainNameKey: 'name',
    request: record,
    response: (_, final uri) => response(uri),
    route: (final path) => switch (path) {
      ['v2', 'account'] => (resource: _Resource.check, path: path),
      ['v2', 'domains'] => (resource: _Resource.zones, path: path),
      ['v2', 'domains', final zone, 'records'] when zone.isNotEmpty => (
        resource: _Resource.records,
        path: ['v2', 'domains', v._domain(zone), 'records'],
      ),
      ['v2', 'domains', final zone, 'records', final id]
          when zone.isNotEmpty && id.isNotEmpty =>
        (
          resource: _Resource.records,
          path: [
            'v2',
            'domains',
            v._domain(zone),
            'records',
            v._numericId(id).toString(),
          ],
        ),
      _ => _invalid(),
    },
  );
}

_ProviderRules _porkbunRules(final _DnsAnonymizer v) {
  final record = v._recordRule({
    'id': v._numericId,
    'prio': _number,
    'notes': (final value) =>
        value == 'Generated by SelfPrivacy app' ? value : _redact(value),
  });
  final response = _schema({
    'status': _literal({'SUCCESS', 'ERROR'}),
    'id': v._numericId,
    'requestId': _redact,
    'credentialsValid': _boolean,
    'yourIp': v._ip,
    'xForwardedFor': v._ip,
    'account': _redact,
    'scopes': _list(_literal({'read', 'dns'})),
    'domains': _list(
      (final value) => _object(value, {
        'domain': v._domain,
        'status': _literal({'ACTIVE', 'INACTIVE'}),
        ..._fields('createDate addedDate expireDate', _timestamp),
        ..._fields(
          'securityLock whoisPrivacy autoRenew apiAccess notLocal',
          _number,
        ),
        'tld': (final tld) {
          _string(tld);
          return v._domain(_map(value)['domain']).split('.').last;
        },
      }),
    ),
    'count': _number,
    'records': _list(record),
    'cloudflare': _literal({'enabled', 'disabled'}),
    'warnings': _list(_redact),
    'message': _redact,
  });
  return (
    host: 'api.porkbun.com',
    domainListKey: 'domains',
    domainNameKey: 'domain',
    request: record,
    response: (_, _) => response,
    route: (final path) => switch (path) {
      ['api', 'json', 'v3', 'ping'] => (resource: _Resource.check, path: path),
      ['api', 'json', 'v3', 'domain', 'listAll'] => (
        resource: _Resource.zones,
        path: path,
      ),
      ['api', 'json', 'v3', 'dns', final operation, final zone]
          when (operation == 'create' || operation == 'retrieve') &&
              zone.isNotEmpty =>
        (
          resource: _Resource.records,
          path: ['api', 'json', 'v3', 'dns', operation, v._domain(zone)],
        ),
      ['api', 'json', 'v3', 'dns', 'delete', final zone, final id]
          when zone.isNotEmpty && id.isNotEmpty =>
        (
          resource: _Resource.records,
          path: [
            'api',
            'json',
            'v3',
            'dns',
            'delete',
            v._domain(zone),
            v._numericId(id).toString(),
          ],
        ),
      _ => _invalid(),
    },
  );
}
