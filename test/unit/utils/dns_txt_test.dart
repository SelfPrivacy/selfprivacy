import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:selfprivacy/utils/dns_txt.dart';

void main() {
  test('TXT presentation preserves quoted characters and joined strings', () {
    expect(decodeDnsTxt(r'"first " "part\"\\\032last"'), r'first part"\ last');
    expect(encodeDnsTxt(r'say "yes"\'), r'"say \"yes\"\\"');
    expect(decodeDnsTxt('legacy unquoted'), 'legacy unquoted');
  });

  test('TXT segments respect the byte limit without losing Unicode', () {
    final text = List.filled(300, 'ü').join();
    final encoded = encodeDnsTxt(text);
    expect(encoded.split('" "'), hasLength(3));
    expect(decodeDnsTxt(encoded), text);
    expect(utf8.encode(text), hasLength(600));
  });

  test('malformed quoted strings are rejected instead of stripped', () {
    for (final value in ['"missing end', '"one" unquoted', r'"bad\999"']) {
      expect(() => decodeDnsTxt(value), throwsFormatException);
    }
  });
}
