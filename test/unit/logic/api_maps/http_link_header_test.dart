import 'package:flutter_test/flutter_test.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/http_link_header.dart';

void main() {
  for (final entry in [
    (
      name: 'quoted relation',
      headers: ['<https://example.org/?cursor=two>; rel="next"'],
      target: 'https://example.org/?cursor=two',
    ),
    (
      name: 'parameters before relation',
      headers: [
        '<https://example.org/?cursor=two>; type="application/json"; rel=next',
      ],
      target: 'https://example.org/?cursor=two',
    ),
    (
      name: 'relation list and case',
      headers: ['<https://example.org/?cursor=two>; REL="prev NEXT"'],
      target: 'https://example.org/?cursor=two',
    ),
    (
      name: 'combined links',
      headers: [
        '<https://example.org/?cursor=>; rel=first, <https://example.org/?cursor=two>; rel=next',
      ],
      target: 'https://example.org/?cursor=two',
    ),
    (
      name: 'separate header values',
      headers: [
        '<https://example.org/?cursor=>; rel=first',
        '<https://example.org/?cursor=two>; rel=next',
      ],
      target: 'https://example.org/?cursor=two',
    ),
    (
      name: 'opaque cursor delimiters',
      headers: ['<https://example.org/?cursor=a,b;c%2Fd>; rel=next'],
      target: 'https://example.org/?cursor=a,b;c%2Fd',
    ),
    (
      name: 'quoted delimiters and escapes',
      headers: [
        r'<https://example.org/?cursor=two>; title="A, \"quoted\"; <title>"; rel=next',
      ],
      target: 'https://example.org/?cursor=two',
    ),
    (
      name: 'relative target',
      headers: ['<?cursor=two>; rel=next'],
      target: '?cursor=two',
    ),
    (name: 'missing header', headers: <String>[], target: null),
    (
      name: 'previous link only',
      headers: ['<https://example.org/?cursor=one>; rel=prev'],
      target: null,
    ),
    (
      name: 'relation prefix is not next',
      headers: ['<https://example.org/?cursor=two>; rel="next-page"'],
      target: null,
    ),
    (
      name: 'first relation parameter wins',
      headers: ['<https://example.org/?cursor=two>; rel=prev; rel=next'],
      target: null,
    ),
    (
      name: 'later relation cannot replace next',
      headers: ['<https://example.org/?cursor=two>; rel=next; rel=prev'],
      target: 'https://example.org/?cursor=two',
    ),
    (
      name: 'different link context',
      headers: [
        '<https://example.org/?cursor=two>; rel=next; anchor="https://other.example/"',
      ],
      target: null,
    ),
  ]) {
    test(entry.name, () {
      expect(nextPageLink(entry.headers)?.toString(), entry.target);
    });
  }

  for (final header in [
    'https://example.org/?cursor=two; rel=next',
    '<https://example.org/?cursor=two; rel=next',
    '<https://example.org/?cursor=two>; rel="next',
    '<https://example.org/?cursor=two> garbage; rel=next',
    '<https://example.org/?cursor=two>; rel',
    '<https://example.org/?cursor=two>; rel=next, invalid',
  ]) {
    test('malformed Link fails instead of ending pagination: $header', () {
      expect(() => nextPageLink([header]), throwsFormatException);
    });
  }
}
