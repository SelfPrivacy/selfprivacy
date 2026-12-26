import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selfprivacy/config/licenses.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Icon licenses and attribution are available to LicensePage', () async {
    LicenseRegistry.reset();
    addTearDown(LicenseRegistry.reset);
    registerAppLicenses();

    final entries = await LicenseRegistry.licenses.toList();
    final licenses = {
      for (final entry in entries)
        entry.packages.single: entry.paragraphs
            .map((final p) => p.text)
            .join('\n'),
    };
    final text = licenses['Unicons Outline'];
    expect(text, contains('Apache License'));
    expect(text, contains('Version 2.0, January 2004'));
    expect(text, contains('IconScout'));
    expect(text, contains('server.svg'));
    expect(text, contains('flash.svg'));
    expect(text, contains('flash-outline.svg'));
    expect(licenses['Ionicons'], contains('The MIT License'));
    expect(licenses['Ionicons'], contains('2015-present Ionic'));
  });
}
