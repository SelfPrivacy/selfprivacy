import 'dart:typed_data';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/theming/app_theme_factory.dart';

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  tearDown(
    () => messenger.setMockMethodCallHandler(DynamicColorPlugin.channel, null),
  );
  test('uses the fallback when the platform color APIs fail', () async {
    messenger.setMockMethodCallHandler(
      DynamicColorPlugin.channel,
      (final call) async => throw PlatformException(code: 'unavailable'),
    );
    final theme = await AppThemeFactory.create(
      isDark: false,
      fallbackColor: Colors.blue,
    );
    expect(theme.colorScheme, ColorScheme.fromSeed(seedColor: Colors.blue));
  });

  for (final brightness in Brightness.values) {
    test('uses the full system palette for $brightness', () async {
      // Android supplies five tonal palettes of 13 colors via an IntArray.
      final colors = Int32List.fromList([
        for (final color in [
          Colors.teal,
          Colors.green,
          Colors.blue,
          Colors.grey,
          Colors.blueGrey,
        ])
          ...List.filled(13, color.toARGB32()),
      ]);
      messenger.setMockMethodCallHandler(
        DynamicColorPlugin.channel,
        (final call) async => call.method == 'getCorePalette' ? colors : null,
      );
      final theme = await AppThemeFactory.create(
        isDark: brightness == Brightness.dark,
        fallbackColor: Colors.blue,
      );
      expect(theme.colorScheme.primary, Color(Colors.teal.toARGB32()));
      expect(theme.colorScheme.surface, Color(Colors.grey.toARGB32()));
      expect(theme.colorScheme.brightness, brightness);
    });

    for (final accent in <Color?>[null, Colors.orange]) {
      test('creates $brightness theme with accent $accent', () async {
        messenger.setMockMethodCallHandler(
          DynamicColorPlugin.channel,
          (final call) async =>
              call.method == 'getAccentColor' ? accent?.toARGB32() : null,
        );
        final theme = await AppThemeFactory.create(
          isDark: brightness == Brightness.dark,
          fallbackColor: Colors.blue,
        );
        expect(theme.brightness, brightness);
        expect(
          theme.colorScheme,
          ColorScheme.fromSeed(
            seedColor: accent ?? Colors.blue,
            brightness: brightness,
          ),
        );
        expect(theme.useMaterial3, isTrue);
        expect(theme.listTileTheme.shape, isA<RoundedRectangleBorder>());
      });
    }
  }
}
