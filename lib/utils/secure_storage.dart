import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorage {
  static const FlutterSecureStorage secureStorage = FlutterSecureStorage(
    // Keep a recoverable copy during Android migrations from pre-v10 stores.
    aOptions: AndroidOptions(resetOnError: false, migrateWithBackup: true),
  );
  static String keyName = 'key';

  static Future<Uint8List?> getKey() async {
    final bool hasEncryptionKey = await secureStorage.containsKey(key: keyName);
    if (!hasEncryptionKey) {
      return null;
    }
    final String? string = await secureStorage.read(key: keyName);

    if (string != null) {
      try {
        final key = base64Url.decode(string);
        if (key.length == 32) {
          return key;
        }
      } on FormatException {
        // The decoder's error includes the input. Never display it.
      }
    }
    throw PlatformException(
      code: 'hive_key_invalid',
      message: 'Secure storage returned an invalid encryption key.',
    );
  }

  static Future<void> setKey(final List<int> key) async {
    final value = base64UrlEncode(key);
    await secureStorage.write(key: keyName, value: value);
  }
}
