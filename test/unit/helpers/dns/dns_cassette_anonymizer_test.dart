import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/dns/dns_cassette_anonymizer.dart';

const _zone = 'private-zone.test';
const _canary = 'selfprivacy-dns-test-canary';

Map<String, dynamic> _interaction(
  final String uri,
  final Object? response, {
  final String method = 'GET',
  final Object? body,
  final int status = 200,
}) => {
  'duration': 23,
  'recorded_at': '2026-11-19T10:00:00.000Z',
  'request': {
    'method': method,
    'uri': uri,
    'headers': {'Authorization': 'credential-sentinel'},
    'body': body == null ? '' : jsonEncode(body),
    'bodyEncoding': 'text',
  },
  'response': {
    'status': {'code': status, 'message': 'OK'},
    'headers': {'content-type': 'application/json', 'content-length': '999'},
    'body': response == null ? '' : jsonEncode(response),
    'bodyEncoding': 'text',
  },
};

Map<String, dynamic> _cassette(final List<Map<String, dynamic>> entries) => {
  'cassetteFormatVersion': 1,
  'interactions': entries,
};

Map<String, dynamic> _element(final Object? interaction, final String name) =>
    (interaction! as Map<String, dynamic>)[name] as Map<String, dynamic>;

dynamic _body(final Object? interaction) =>
    jsonDecode(_element(interaction, 'response')['body'] as String);

void main() {
  test('only lifecycle SPF values survive inside the reserved subtree', () {
    final values = [
      for (final host in [10, 20, 99, 42])
        '"v=spf1 a mx ip4:192.0.2.$host -all"',
    ];
    final output = anonymizeDnsCassette(
      _cassette([
        _interaction('https://desec.io/api/v1/domains/$_zone/rrsets/', [
          {
            'domain': _zone,
            'subname': 'sp-vcr',
            'type': 'TXT',
            'records': values,
          },
        ]),
      ]),
      provider: 'desec',
      zone: _zone,
    );
    final rrsets = _body((output['interactions'] as List).single) as List;
    final rrset = rrsets.single as Map<String, Object?>;
    final records = (rrset['records']! as List).cast<String>();
    expect(records.take(3), values.take(3));
    expect(records.last, isNot(contains('192.0.2.42')));
  });

  for (final (provider, uri, response) in <(String, String, Object)>[
    (
      'cloudflare',
      'https://api.cloudflare.com/client/v4/zones/zone/dns_records/',
      {'success': true},
    ),
    (
      'cloudflare',
      'https://api.cloudflare.com/client/v4/zones//dns_records',
      {'success': true},
    ),
    (
      'digital_ocean',
      'https://api.digitalocean.com/v2/domains/$_zone/records/',
      {'domain_records': []},
    ),
    (
      'digital_ocean',
      'https://api.digitalocean.com/v2/domains//records',
      {'domain_records': []},
    ),
    (
      'porkbun',
      'https://api.porkbun.com/api/json/v3/dns/delete/$_zone/',
      {'status': 'SUCCESS'},
    ),
    (
      'porkbun',
      'https://api.porkbun.com/api/json/v3/dns/retrieve/',
      {'status': 'SUCCESS'},
    ),
    ('desec', 'https://desec.io/api/v1/domains//rrsets/', []),
  ]) {
    test('empty route variables are rejected: $uri', () {
      expect(
        () => anonymizeDnsCassette(
          _cassette([_interaction(uri, response)]),
          provider: provider,
          zone: _zone,
        ),
        throwsFormatException,
      );
    });
  }

  test('DigitalOcean JSON pagination resolves against the current request', () {
    final output = anonymizeDnsCassette(
      _cassette([
        _interaction(
          'https://api.digitalocean.com/v2/domains/$_zone/records?page=1&per_page=200',
          {
            'domain_records': [],
            'links': {
              'pages': {'next': '?page=2'},
            },
          },
        ),
      ]),
      provider: 'digital_ocean',
      zone: _zone,
    );
    expect((_body((output['interactions'] as List).single) as Map)['links'], {
      'pages': {'next': '?page=2'},
    });
  });

  test('equivalent IPv6 spellings reuse one address identity', () {
    final output = anonymizeDnsCassette(
      _cassette([
        _interaction('https://api.digitalocean.com/v2/domains/$_zone/records', {
          'domain_records': [
            for (final address in ['fd00::a', 'fd00:0:0:0:0:0:0:a'])
              {
                'id': address,
                'name': 'host',
                'type': 'AAAA',
                'data': address,
                'ttl': 3600,
              },
          ],
        }),
      ]),
      provider: 'digital_ocean',
      zone: _zone,
    );
    final records =
        (_body((output['interactions'] as List).single)
                as Map)['domain_records']
            as List;
    expect((records.first as Map)['data'], (records.last as Map)['data']);
  });

  test('allocated IPv6 cannot collide with a later preserved test value', () {
    final output = anonymizeDnsCassette(
      _cassette([
        _interaction('https://api.digitalocean.com/v2/domains/$_zone/records', {
          'domain_records': [
            {
              'id': 1,
              'name': 'host',
              'type': 'AAAA',
              'data': 'fd00::42',
              'ttl': 3600,
            },
            {
              'id': 2,
              'name': 'api.sp-vcr',
              'type': 'AAAA',
              'data': '2001:db8::1',
              'ttl': 3600,
            },
          ],
        }),
      ]),
      provider: 'digital_ocean',
      zone: _zone,
    );
    final records =
        (_body((output['interactions'] as List).single)
                as Map)['domain_records']
            as List;
    expect((records.last as Map)['data'], '2001:db8::1');
    expect(
      (records.first as Map)['data'],
      isNot((records.last as Map)['data']),
    );
  });

  for (final date in [
    'Sat, private-sentinel',
    'Sat, 0xface Nov 2026 08:00:00 GMT',
  ]) {
    test('malformed Retry-After fails safely: $date', () {
      final entry = _interaction('https://api.digitalocean.com/v2/account', {
        'account': {'status': 'active'},
      });
      (_element(entry, 'response')['headers'] as Map)['retry-after'] = date;
      expect(
        () => anonymizeDnsCassette(
          _cassette([entry]),
          provider: 'digital_ocean',
          zone: _zone,
        ),
        throwsA(
          isA<FormatException>().having(
            (final error) => error.toString(),
            'safe diagnostic',
            isNot(contains('private-sentinel')),
          ),
        ),
      );
    });
  }

  test('standard Retry-After dates remain usable', () {
    final entry = _interaction('https://api.digitalocean.com/v2/account', {
      'account': {'status': 'active'},
    });
    const date = 'Sat, 21 Nov 2026 08:00:00 GMT';
    (_element(entry, 'response')['headers'] as Map)['retry-after'] = date;
    final output = anonymizeDnsCassette(
      _cassette([entry]),
      provider: 'digital_ocean',
      zone: _zone,
    );
    expect(
      (_element((output['interactions'] as List).single, 'response')['headers']
          as Map)['retry-after'],
      date,
    );
  });

  test(
    'more than 250 IPv4 addresses preserve distinct mappings and repeats',
    () {
      final records = [
        for (var i = 1; i <= 300; i++)
          {
            'id': i,
            'name': 'host-$i',
            'type': 'A',
            'data': '10.0.${i >> 8}.${i & 255}',
            'ttl': 3600,
          },
        {
          'id': 301,
          'name': 'repeat',
          'type': 'A',
          'data': '10.0.0.1',
          'ttl': 3600,
        },
      ];
      final output = anonymizeDnsCassette(
        _cassette([
          _interaction(
            'https://api.digitalocean.com/v2/domains/$_zone/records',
            {'domain_records': records},
          ),
        ]),
        provider: 'digital_ocean',
        zone: _zone,
      );
      final mapped =
          ((_body((output['interactions'] as List).single)
                      as Map)['domain_records']
                  as List)
              .cast<Map>();
      expect(mapped.first['data'], '198.18.0.1');
      expect(mapped[299]['data'], '198.18.1.44');
      expect(mapped.last['data'], '198.18.0.1');
      expect(
        mapped.take(300).map((final record) => record['data']).toSet(),
        hasLength(300),
      );
    },
  );

  test(
    'IPv4 and IPv6 allocation is independent and uses valid address bytes',
    () {
      final output = anonymizeDnsCassette(
        _cassette([
          _interaction(
            'https://api.digitalocean.com/v2/domains/$_zone/records',
            {
              'domain_records': [
                for (var i = 1; i <= 11; i++)
                  {
                    'id': i,
                    'name': 'v6-$i',
                    'type': 'AAAA',
                    'data': 'fd00::${i.toRadixString(16)}',
                    'ttl': 3600,
                  },
                {
                  'id': 12,
                  'name': 'v4',
                  'type': 'A',
                  'data': '10.0.0.1',
                  'ttl': 3600,
                },
                {
                  'id': 13,
                  'name': 'v6-repeat',
                  'type': 'AAAA',
                  'data': 'fd00::1',
                  'ttl': 3600,
                },
              ],
            },
          ),
        ]),
        provider: 'digital_ocean',
        zone: _zone,
      );
      final mapped =
          ((_body((output['interactions'] as List).single)
                      as Map)['domain_records']
                  as List)
              .cast<Map>();
      expect(mapped.first['data'], '2001:2::1');
      expect(mapped[10]['data'], '2001:2::b');
      expect(mapped[11]['data'], '198.18.0.1');
      expect(mapped.last['data'], '2001:2::1');
    },
  );

  test('retains useful HTTP fields and drops unrelated names and values', () {
    final entry = _interaction('https://api.digitalocean.com/v2/account', {
      'account': {'status': 'active'},
    });
    _element(entry, 'response')['headers'] = {
      'content-type': 'application/json',
      'content-length': '999',
      'Set-Cookie': 'cookie-sentinel',
      'X-API-Key': 'key-sentinel',
      'date': 'private-date-sentinel',
      'X-Private-Company': 'private-header-sentinel',
      'server': 'private-server-sentinel',
      'x-ratelimit-limit': '20',
      'x-ratelimit-remaining': '19',
      'x-ratelimit-window': '2',
      'x-ratelimit-mode': 'observe',
      'retry-after': '12',
    };
    final output = anonymizeDnsCassette(
      _cassette([entry]),
      provider: 'digital_ocean',
      zone: _zone,
    );
    final response = _element(
      (output['interactions'] as List).single,
      'response',
    );
    expect(response['headers'], {
      'content-type': 'application/json',
      'content-length': '31',
      'Set-Cookie': '******',
      'X-API-Key': '******',
      'x-ratelimit-limit': '20',
      'x-ratelimit-remaining': '19',
      'x-ratelimit-window': '2',
      'x-ratelimit-mode': 'observe',
      'retry-after': '12',
    });
    expect(jsonEncode(output), isNot(contains('sentinel')));
  });

  test(
    'structured rate limits preserve counters without identifying labels',
    () {
      final entry = _interaction(
        'https://api.cloudflare.com/client/v4/user/tokens/verify',
        {'success': true},
      );
      (_element(entry, 'response')['headers'] as Map).addAll(<String, String>{
        'ratelimit': '"private-bucket-sentinel";r=19;t=2',
        'ratelimit-policy': '"private-bucket-sentinel";q=20;w=2',
      });
      final output = anonymizeDnsCassette(
        _cassette([entry]),
        provider: 'cloudflare',
        zone: _zone,
      );
      final headers =
          _element(
                (output['interactions'] as List).single,
                'response',
              )['headers']
              as Map;
      expect(headers['ratelimit'], '"quota-1";r=19;t=2');
      expect(headers['ratelimit-policy'], '"quota-1";q=20;w=2');
      expect(jsonEncode(output), isNot(contains('private-bucket-sentinel')));
    },
  );

  test('provider statuses do not accept unrelated DNS type literals', () {
    final input = _cassette([
      _interaction('https://api.porkbun.com/api/json/v3/ping', {
        'status': 'TXT',
      }),
    ]);
    expect(
      () => anonymizeDnsCassette(input, provider: 'porkbun', zone: _zone),
      throwsFormatException,
    );
  });

  test('record types do not accept unrelated provider status literals', () {
    final input = _cassette([
      _interaction('https://api.digitalocean.com/v2/domains/$_zone/records', {
        'domain_records': [
          {
            'id': 1,
            'type': 'active',
            'name': 'host',
            'data': 'secret-sentinel',
            'ttl': 3600,
          },
        ],
      }),
    ]);
    expect(
      () => anonymizeDnsCassette(input, provider: 'digital_ocean', zone: _zone),
      throwsFormatException,
    );
  });

  test(
    'unused descriptive currency strings are masked instead of validated as enums',
    () {
      final input = _cassette([
        _interaction('https://api.cloudflare.com/client/v4/zones', {
          'success': true,
          'result': [
            {
              'id': 'zone-id',
              'name': _zone,
              'plan': {
                'id': 'plan-id',
                'name': 'private-plan',
                'currency': 'EUR',
              },
            },
          ],
        }),
      ]);
      final output = anonymizeDnsCassette(
        input,
        provider: 'cloudflare',
        zone: _zone,
      );
      expect(jsonEncode(output), isNot(contains('EUR')));
      expect(jsonEncode(output), isNot(contains('private-plan')));
    },
  );
  group('file output', () {
    late Directory directory;
    late File input;
    late File output;
    late String original;
    setUp(() async {
      directory = await Directory.systemTemp.createTemp('dns_anonymizer_test_');
      input = File('${directory.path}/raw.json');
      output = File('${directory.path}/anonymized.json');
      original = jsonEncode(
        _cassette([
          _interaction('https://api.digitalocean.com/v2/account', {
            'account': {
              'email': 'private-sentinel@example.invalid',
              'status': 'active',
            },
          }),
        ]),
      );
      await input.writeAsString(original);
    });
    tearDown(() => directory.delete(recursive: true));

    test('writes a sanitized copy without modifying the original', () async {
      await anonymizeDnsCassetteFile(
        provider: 'digital_ocean',
        zone: _zone,
        input: input,
        output: output,
      );
      expect(await input.readAsString(), original);
      expect(await output.readAsString(), isNot(contains('private-sentinel')));
    });

    test('existing output is never overwritten', () async {
      await output.writeAsString('existing-output');
      await expectLater(
        anonymizeDnsCassetteFile(
          provider: 'digital_ocean',
          zone: _zone,
          input: input,
          output: output,
        ),
        throwsA(isA<FileSystemException>()),
      );
      expect(await output.readAsString(), 'existing-output');
      expect(await input.readAsString(), original);
    });

    test(
      'shared output directories are rejected before creating a file',
      () async {
        final chmod = await Process.run('chmod', ['0777', directory.path]);
        expect(chmod.exitCode, 0);
        await expectLater(
          anonymizeDnsCassetteFile(
            provider: 'digital_ocean',
            zone: _zone,
            input: input,
            output: output,
          ),
          throwsA(isA<FileSystemException>()),
        );
        expect(output.existsSync(), isFalse);
        expect(await input.readAsString(), original);
      },
      skip: Platform.isWindows,
    );

    test('aliases of the input file cannot overwrite it', () async {
      final alias = File('${directory.path}/./raw.json');
      await expectLater(
        anonymizeDnsCassetteFile(
          provider: 'digital_ocean',
          zone: _zone,
          input: input,
          output: alias,
        ),
        throwsA(isA<FileSystemException>()),
      );
      expect(await input.readAsString(), original);
    });

    test('symlink destinations cannot overwrite their targets', () async {
      await Link(output.path).create(input.path);
      await expectLater(
        anonymizeDnsCassetteFile(
          provider: 'digital_ocean',
          zone: _zone,
          input: input,
          output: output,
        ),
        throwsA(isA<FileSystemException>()),
      );
      expect(await input.readAsString(), original);
      expect(FileSystemEntity.isLinkSync(output.path), isTrue);
    });

    test(
      'invalid input leaves no output and does not echo its contents',
      () async {
        await input.writeAsString('secret-sentinel: not JSON');
        try {
          await anonymizeDnsCassetteFile(
            provider: 'digital_ocean',
            zone: _zone,
            input: input,
            output: output,
          );
          fail('Invalid input must fail.');
        } on FormatException catch (error) {
          expect(error.toString(), isNot(contains('secret-sentinel')));
        }
        expect(output.existsSync(), isFalse);
        expect(await input.readAsString(), 'secret-sentinel: not JSON');
      },
    );
  });

  test('credential-check URI segments are not mistaken for resource IDs', () {
    final output = anonymizeDnsCassette(
      _cassette([
        _interaction(
          'https://api.cloudflare.com/client/v4/user/tokens/verify',
          {
            'result': {'id': 'token-id-sentinel', 'status': 'active'},
            'success': true,
          },
        ),
      ]),
      provider: 'cloudflare',
      zone: _zone,
    );
    expect(
      _element((output['interactions'] as List).single, 'request')['uri'],
      'https://api.cloudflare.com/client/v4/user/tokens/verify',
    );
  });
  test(
    'Cloudflare replaces account, zone and resource references consistently',
    () {
      final input = _cassette([
        _interaction('https://api.cloudflare.com/client/v4/zones?page=1', {
          'result': [
            {
              'id': 'zone-id-sentinel',
              'name': _zone,
              'account': {
                'id': 'account-id-sentinel',
                'name': 'account-sentinel',
              },
            },
          ],
          'result_info': {'page': 1, 'total_pages': 1, 'count': 1},
          'success': true,
        }),
        _interaction(
          'https://api.cloudflare.com/client/v4/zones/zone-id-sentinel/dns_records',
          {
            'result': {
              'id': 'record-id-sentinel',
              'type': 'TXT',
              'name': 'canary.sp-vcr.$_zone',
              'content': _canary,
              'ttl': 3600,
              'comment': 'comment-sentinel',
            },
            'success': true,
          },
          method: 'POST',
          body: {
            'type': 'TXT',
            'name': 'canary.sp-vcr.$_zone',
            'content': _canary,
            'comment': 'Created by SelfPrivacy app',
          },
          status: 201,
        ),
        _interaction(
          'https://api.cloudflare.com/client/v4/zones/zone-id-sentinel/dns_records/record-id-sentinel',
          {
            'result': {'id': 'record-id-sentinel'},
            'success': true,
          },
          method: 'DELETE',
        ),
      ]);
      final before = jsonEncode(input);
      final output = anonymizeDnsCassette(
        input,
        provider: 'cloudflare',
        zone: _zone,
      );
      final encoded = jsonEncode(output);
      for (final private in [
        _zone,
        'credential-sentinel',
        'zone-id-sentinel',
        'record-id-sentinel',
        'account-id-sentinel',
        'account-sentinel',
        'comment-sentinel',
      ]) {
        expect(encoded, isNot(contains(private)));
      }
      final entries = output['interactions'] as List;
      final zones = (_body(entries[0]) as Map)['result'] as List;
      final zoneId = (zones.single as Map)['id'];
      expect((zones.single as Map)['name'], 'example.org');
      final created = (_body(entries[1]) as Map)['result'] as Map;
      expect(created['name'], 'canary.sp-vcr.example.org');
      expect(created['content'], _canary);
      final requestBody =
          jsonDecode(_element(entries[1], 'request')['body'] as String) as Map;
      expect(requestBody['comment'], 'Created by SelfPrivacy app');
      expect(created['ttl'], 3600);
      expect(
        _element(entries[1], 'request')['uri'],
        contains('/$zoneId/dns_records'),
      );
      expect(
        _element(entries[2], 'request')['uri'],
        endsWith('/${created['id']}'),
      );
      expect(
        ((_body(entries[2]) as Map)['result'] as Map)['id'],
        created['id'],
      );
      expect(jsonEncode(input), before);
      expect(
        jsonEncode(
          anonymizeDnsCassette(input, provider: 'cloudflare', zone: _zone),
        ),
        encoded,
      );
      expect(_element(entries[1], 'response')['status'], {
        'code': 201,
        'message': 'OK',
      });
      expect((entries[1] as Map)['duration'], 23);
      expect((entries[1] as Map)['recorded_at'], '2026-11-19T10:00:00.000Z');
      final response = _element(entries[1], 'response');
      expect(
        (response['headers'] as Map)['content-length'],
        utf8.encode(response['body'] as String).length.toString(),
      );
    },
  );

  test('DigitalOcean IDs do not replace equal TTLs or pagination counters', () {
    final input = _cassette([
      _interaction('https://api.digitalocean.com/v2/account', {
        'account': {
          'email': 'email-sentinel@example.invalid',
          'uuid': 'uuid-sentinel',
          'team': {'uuid': 'team-id-sentinel', 'name': 'team-sentinel'},
          'status': 'active',
        },
      }),
      _interaction('https://api.digitalocean.com/v2/domains/$_zone/records', {
        'domain_records': [
          {
            'id': 3600,
            'name': 'api.sp-vcr',
            'type': 'A',
            'data': '192.0.2.10',
            'ttl': 3600,
          },
          {
            'id': 8001,
            'name': 'owner-sentinel',
            'type': 'A',
            'data': '11.22.33.44',
            'ttl': 3600,
          },
        ],
        'meta': {'total': 3600},
        'links': {
          'pages': {
            'next':
                'https://api.digitalocean.com/v2/domains/$_zone/records?page=2&per_page=200',
          },
        },
      }),
      _interaction(
        'https://api.digitalocean.com/v2/domains/$_zone/records/3600',
        null,
        method: 'DELETE',
        status: 204,
      ),
    ]);
    final output = anonymizeDnsCassette(
      input,
      provider: 'digital_ocean',
      zone: _zone,
    );
    final encoded = jsonEncode(output);
    for (final private in [
      _zone,
      'email-sentinel',
      'uuid-sentinel',
      'team-id-sentinel',
      'team-sentinel',
      'owner-sentinel',
      '11.22.33.44',
    ]) {
      expect(encoded, isNot(contains(private)));
    }
    final entries = output['interactions'] as List;
    final listing = _body(entries[1]) as Map;
    final record = (listing['domain_records'] as List).first as Map;
    expect(record['id'], isA<int>());
    expect(record['id'], isNot(3600));
    expect(record['ttl'], 3600);
    expect(record['data'], '192.0.2.10');
    expect(listing['meta'], {'total': 3600});
    expect(
      ((listing['links'] as Map)['pages'] as Map)['next'],
      'https://api.digitalocean.com/v2/domains/example.org/records?page=2&per_page=200',
    );
    expect(
      _element(entries[2], 'request')['uri'],
      endsWith('/${record['id']}'),
    );
    expect(_element(entries[2], 'response')['body'], '');
  });

  test(
    'Porkbun creation integers and listed string IDs refer to one resource',
    () {
      final output = anonymizeDnsCassette(
        _cassette([
          _interaction('https://api.porkbun.com/api/json/v3/ping', {
            'status': 'SUCCESS',
            'credentialsValid': true,
            'account': 'account-sentinel',
            'yourIp': '11.22.33.44',
            'xForwardedFor': '11.22.33.44',
            'requestId': 'request-id-sentinel',
          }),
          _interaction(
            'https://api.porkbun.com/api/json/v3/dns/create/$_zone',
            {
              'status': 'SUCCESS',
              'id': 9211,
              'warnings': ['warning-sentinel'],
            },
            method: 'POST',
            body: {
              'type': 'MX',
              'name': 'sp-vcr',
              'content': 'sp-vcr.$_zone.',
              'ttl': '600',
              'prio': '10',
            },
          ),
          _interaction(
            'https://api.porkbun.com/api/json/v3/dns/retrieve/$_zone',
            {
              'status': 'SUCCESS',
              'records': [
                {
                  'id': '9211',
                  'type': 'MX',
                  'name': 'sp-vcr.$_zone',
                  'content': 'sp-vcr.$_zone.',
                  'ttl': '600',
                  'prio': '10',
                  'notes': 'notes-sentinel',
                },
              ],
            },
          ),
          _interaction(
            'https://api.porkbun.com/api/json/v3/dns/delete/$_zone/9211',
            {'status': 'SUCCESS'},
            method: 'POST',
          ),
        ]),
        provider: 'porkbun',
        zone: _zone,
      );
      final encoded = jsonEncode(output);
      for (final private in [
        _zone,
        '9211',
        'account-sentinel',
        'request-id-sentinel',
        'warning-sentinel',
        'notes-sentinel',
        '11.22.33.44',
      ]) {
        expect(encoded, isNot(contains(private)));
      }
      final entries = output['interactions'] as List;
      final id = (_body(entries[1]) as Map)['id'];
      final record =
          (((_body(entries[2]) as Map)['records'] as List).single) as Map;
      expect(id, isA<int>());
      expect(record['id'], id.toString());
      expect(record['content'], 'sp-vcr.example.org.');
      expect(record['ttl'], '600');
      expect(_element(entries[3], 'request')['uri'], endsWith('/$id'));
    },
  );

  test('deSEC preserves TXT chunks and opaque cursor relationships', () {
    final first = _interaction(
      'https://desec.io/api/v1/domains/$_zone/rrsets/?cursor=',
      [
        {
          'domain': _zone,
          'subname': 'canary.sp-vcr',
          'type': 'TXT',
          'ttl': 3600,
          'records': ['"selfprivacy-dns-test-canary"'],
        },
        {
          'domain': _zone,
          'subname': 'owner-sentinel',
          'type': 'TXT',
          'ttl': 3600,
          'records': ['"secret-one" "secret-two"'],
        },
      ],
    );
    (_element(first, 'response')['headers'] as Map)['link'] =
        '<?cursor=cursor-sentinel>; rel="next"';
    final output = anonymizeDnsCassette(
      _cassette([
        first,
        _interaction(
          'https://desec.io/api/v1/domains/$_zone/rrsets/?cursor=cursor-sentinel',
          [],
        ),
      ]),
      provider: 'desec',
      zone: _zone,
    );
    final encoded = jsonEncode(output);
    for (final private in [
      _zone,
      'owner-sentinel',
      'secret-one',
      'secret-two',
      'cursor-sentinel',
    ]) {
      expect(encoded, isNot(contains(private)));
    }
    final entries = output['interactions'] as List;
    final records = _body(entries[0]) as List;
    expect((records.first as Map)['records'], [
      '"selfprivacy-dns-test-canary"',
    ]);
    final redacted = ((records[1] as Map)['records'] as List).single as String;
    expect(RegExp('"[^"]*"').allMatches(redacted), hasLength(2));
    final next = Uri.parse(_element(entries[1], 'request')['uri'] as String);
    expect(
      (_element(entries[0], 'response')['headers'] as Map)['link'],
      contains('?cursor=${next.queryParameters['cursor']}'),
    );
  });

  test('similar zone suffixes cannot enter the preserved test subtree', () {
    final output = anonymizeDnsCassette(
      _cassette([
        _interaction('https://api.digitalocean.com/v2/domains/$_zone/records', {
          'domain_records': [
            {
              'id': 9211,
              'name': 'sp-vcr.$_zone.evil',
              'type': 'A',
              'data': '11.22.33.44',
              'ttl': 3600,
            },
            {
              'id': 9212,
              'name': 'sp-vcr.not$_zone',
              'type': 'TXT',
              'data': 'private-content-sentinel',
              'ttl': 3600,
            },
          ],
        }),
      ]),
      provider: 'digital_ocean',
      zone: _zone,
    );
    final encoded = jsonEncode(output);
    expect(encoded, isNot(contains(_zone)));
    expect(encoded, isNot(contains('11.22.33.44')));
    expect(encoded, isNot(contains('private-content-sentinel')));
  });

  test('invalid provider or DNS zone is rejected', () {
    final input = _cassette([]);
    for (final config in [
      (provider: 'unknown', zone: _zone),
      (provider: 'cloudflare', zone: 'bad-.example'),
      (provider: 'cloudflare', zone: 'example.org/path'),
    ]) {
      expect(
        () => anonymizeDnsCassette(
          input,
          provider: config.provider,
          zone: config.zone,
        ),
        throwsFormatException,
      );
    }
  });

  test(
    'deSEC resource suffixes outside the supported collection endpoint fail',
    () {
      final input = _cassette([
        _interaction(
          'https://desec.io/api/v1/domains/$_zone/rrsets/tenant-sentinel/',
          [],
        ),
      ]);
      expect(
        () => anonymizeDnsCassette(input, provider: 'desec', zone: _zone),
        throwsFormatException,
      );
    },
  );

  for (final record in [
    {
      'id': 3,
      'type': 'A',
      'name': 'api.sp-vcr',
      'data': '192.0.2.private-sentinel',
      'ttl': 3600,
    },
    {
      'id': 3,
      'type': 'AAAA',
      'name': 'api.sp-vcr',
      'data': '192.0.2.10',
      'ttl': 3600,
    },
  ]) {
    test(
      'reserved ${record['type']} values require a valid address of that family',
      () {
        final input = _cassette([
          _interaction(
            'https://api.digitalocean.com/v2/domains/$_zone/records',
            {
              'domain_records': [record],
            },
          ),
        ]);
        expect(
          () => anonymizeDnsCassette(
            input,
            provider: 'digital_ocean',
            zone: _zone,
          ),
          throwsFormatException,
        );
      },
    );
  }

  test(
    'invalid Retry-After dates cannot expose their contents in API errors',
    () {
      final entry = _interaction('https://api.digitalocean.com/v2/account', {
        'account': {'status': 'active'},
      });
      (_element(entry, 'response')['headers'] as Map)['retry-after'] =
          'private-date-sentinel';
      expect(
        () => anonymizeDnsCassette(
          _cassette([entry]),
          provider: 'digital_ocean',
          zone: _zone,
        ),
        throwsA(
          isA<FormatException>().having(
            (final error) => error.toString(),
            'safe message',
            isNot(contains('private-date-sentinel')),
          ),
        ),
      );
    },
  );

  test('unknown MIME charset cannot copy private data to output', () {
    final entry = _interaction('https://api.digitalocean.com/v2/account', {
      'account': {'status': 'active'},
    });
    (_element(entry, 'response')['headers'] as Map)['content-type'] =
        'application/json; charset=private-charset-sentinel';
    expect(
      () => anonymizeDnsCassette(
        _cassette([entry]),
        provider: 'digital_ocean',
        zone: _zone,
      ),
      throwsFormatException,
    );
  });

  test('private custom header names are anonymized with their values', () {
    final entry = _interaction('https://api.digitalocean.com/v2/account', {
      'account': {'status': 'active'},
    });
    (_element(entry, 'response')['headers']
            as Map)['X-Private-Company-Sentinel'] =
        'private-value-sentinel';
    final output = anonymizeDnsCassette(
      _cassette([entry]),
      provider: 'digital_ocean',
      zone: _zone,
    );
    expect(jsonEncode(output).toLowerCase(), isNot(contains('private-')));
  });

  for (final provider in ['digital_ocean', 'desec']) {
    test('$provider null MX remains a no-mail destination', () {
      final entry = provider == 'desec'
          ? _interaction('https://desec.io/api/v1/domains/$_zone/rrsets/', [
              {
                'type': 'MX',
                'subname': '',
                'domain': _zone,
                'ttl': 3600,
                'records': ['0 .'],
              },
            ])
          : _interaction(
              'https://api.digitalocean.com/v2/domains/$_zone/records',
              {
                'domain_records': [
                  {
                    'id': 3,
                    'name': '@',
                    'type': 'MX',
                    'data': '.',
                    'priority': 0,
                    'ttl': 3600,
                  },
                ],
              },
            );
      final output = anonymizeDnsCassette(
        _cassette([entry]),
        provider: provider,
        zone: _zone,
      );
      final body = _body((output['interactions'] as List).single);
      if (provider == 'desec') {
        expect(((body as List).single as Map)['records'], ['0 .']);
      } else {
        expect(
          (((body as Map)['domain_records'] as List).single as Map)['data'],
          '.',
        );
      }
    });
  }

  test('missing interaction fields cannot produce a publishable cassette', () {
    final input = _cassette([
      {
        'request': {'uri': 'https://api.digitalocean.com/v2/account'},
      },
    ]);
    expect(
      () => anonymizeDnsCassette(input, provider: 'digital_ocean', zone: _zone),
      throwsFormatException,
    );
  });

  test('unexpected nested tld content cannot bypass validation', () {
    final input = _cassette([
      _interaction('https://api.porkbun.com/api/json/v3/domain/listAll', {
        'status': 'SUCCESS',
        'domains': [
          {
            'domain': _zone,
            'tld': {'private': 'sentinel'},
          },
        ],
      }),
    ]);
    expect(
      () => anonymizeDnsCassette(input, provider: 'porkbun', zone: _zone),
      throwsFormatException,
    );
  });

  test('unexpected nested content-length cannot bypass validation', () {
    final entry = _interaction('https://api.digitalocean.com/v2/account', {
      'account': {'status': 'active'},
    });
    final headers = Map<String, dynamic>.from(
      _element(entry, 'response')['headers'] as Map,
    );
    headers['content-length'] = {'private': 'sentinel'};
    _element(entry, 'response')['headers'] = headers;
    expect(
      () => anonymizeDnsCassette(
        _cassette([entry]),
        provider: 'digital_ocean',
        zone: _zone,
      ),
      throwsFormatException,
    );
  });

  for (final modification in <void Function(Map<String, dynamic>)>[
    (final cassette) => cassette['cassetteFormatVersion'] = 1.0,
    (final cassette) => cassette['cassetteFormatVersion'] = 2,
    (final cassette) => cassette['private-field-sentinel'] = 'secret-sentinel',
    (final cassette) =>
        _element((cassette['interactions'] as List).first, 'request')['uri'] =
            'https://api.digitalocean.com/v2/unsupported/secret-sentinel',
    (final cassette) =>
        _element((cassette['interactions'] as List).first, 'response')['body'] =
            '<html>secret-sentinel</html>',
    (final cassette) => _element(
      (cassette['interactions'] as List).first,
      'response',
    )['bodyEncoding'] = 'base64',
    (final cassette) =>
        _element((cassette['interactions'] as List).first, 'response')['body'] =
            '{"account":{"unknown":{"token":"secret-sentinel"}}}',
  ].indexed) {
    test(
      'unsupported structure ${modification.$1} fails without echoing contents',
      () {
        final input = _cassette([
          _interaction('https://api.digitalocean.com/v2/account', {
            'account': {'status': 'active'},
          }),
        ]);
        modification.$2(input);
        try {
          anonymizeDnsCassette(input, provider: 'digital_ocean', zone: _zone);
          fail('Unsupported input must fail.');
        } on FormatException catch (error) {
          expect(error.toString(), isNot(contains('secret-sentinel')));
          expect(error.toString(), isNot(contains('private-field-sentinel')));
        }
      },
    );
  }
}
