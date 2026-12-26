import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// SelfPrivacy wrapper for Platform information provider.
class PlatformAdapter() {
  /// Persistent storage directory for data files.
  static String? get storagePath {
    String? path;
    if (Platform.isLinux) {
      // https://wiki.archlinux.org/title/XDG_Base_Directory
      path = Platform.environment['XDG_DATA_HOME'];
      if (path == null) {
        final String home = Platform.environment['HOME'] ?? '.';
        path = '$home/.local/share';
      }
      path += '/selfprivacy';
    }

    return path;
  }

  /// Running operating environment.
  static Future<String> get deviceName async {
    final DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
    if (kIsWeb) {
      final info = await deviceInfo.webBrowserInfo;
      return '${info.browserName} ${info.platform}';
    }
    if (Platform.isAndroid) {
      final info = await deviceInfo.androidInfo;
      return '${info.model} ${info.version.release}';
    }
    if (Platform.isIOS) {
      final info = await deviceInfo.iosInfo;
      return '${info.utsname.machine} ${info.systemName} ${info.systemVersion}';
    }
    if (Platform.isLinux) {
      return (await deviceInfo.linuxInfo).prettyName;
    }
    if (Platform.isMacOS) {
      final info = await deviceInfo.macOsInfo;
      return '${info.hostName} ${info.computerName}';
    }
    if (Platform.isWindows) {
      return (await deviceInfo.windowsInfo).computerName;
    }

    return 'Unidentified';
  }

  static Future<void> setClipboard(String clipboardData) async {
    await Clipboard.setData(ClipboardData(text: clipboardData));
  }
}
