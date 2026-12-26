import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:selfprivacy/config/hive_config.dart';
import 'package:selfprivacy/utils/secure_storage.dart';

import '../../fakes/hive/in_memory_hive.dart';

void main() {
  Matcher throwsStorageError(final String code) => throwsA(
    isA<PlatformException>().having((final e) => e.code, 'code', code),
  );

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await setUpInMemoryHive();
  });
  tearDown(tearDownInMemoryHive);

  for (final name in [
    BNames.serverInstallationBox,
    BNames.resourcesBox,
    BNames.wizardDataBox,
    BNames.wizardRunsBox,
  ]) {
    test('a missing key is never replaced while $name exists', () async {
      final cipher = await HiveConfig.getCipher();
      final box = await Hive.openBox(name, encryptionCipher: cipher);
      await box.put('test', 'preserved');
      await box.close();
      FlutterSecureStorage.setMockInitialValues({});

      await expectLater(
        HiveConfig.decryptBoxes(),
        throwsStorageError('hive_key_missing_with_data'),
      );
      expect(await SecureStorage.getKey(), isNull);
      final reopened = await Hive.openBox(name, encryptionCipher: cipher);
      expect(reopened.get('test'), 'preserved');
    });
  }

  test('a wrong key stops startup without truncating encrypted data', () async {
    await HiveConfig.decryptBoxes();
    final key = (await SecureStorage.getKey())!;
    await Hive.box(BNames.resourcesBox).put('test', 'preserved');
    await Hive.close();

    await SecureStorage.setKey(Hive.generateSecureKey());
    await expectLater(
      HiveConfig.decryptBoxes(),
      throwsStorageError('hive_box_unreadable'),
    );

    expect(Hive.isBoxOpen(BNames.serverInstallationBox), isFalse);
    await SecureStorage.setKey(key);
    await HiveConfig.decryptBoxes();
    expect(Hive.box(BNames.resourcesBox).get('test'), 'preserved');
  });

  for (final value in ['invalid!', 'AQID']) {
    test(
      'a malformed key ($value) stops startup without replacement',
      () async {
        FlutterSecureStorage.setMockInitialValues({
          SecureStorage.keyName: value,
        });
        await expectLater(
          HiveConfig.decryptBoxes(),
          throwsStorageError('hive_key_invalid'),
        );
        expect(
          await SecureStorage.secureStorage.read(key: SecureStorage.keyName),
          value,
        );
      },
    );
  }
}
